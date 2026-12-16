# Loaded by Test-OcmiHome only after comparison with the selected archive.
function Get-HomeHash([byte[]] $bytes) {
    $stream = [IO.MemoryStream]::new($bytes, $false)
    try { return Get-StreamHash $stream } finally { $stream.Dispose() }
}

function Get-HomeDigest([string] $path) {
    switch (Get-PathKind $path) {
        file { return Get-FileDigest $path }
        missing { return $null }
        default { throw "Expected a direct file or an absent target at $path." }
    }
}

function Read-HomeSource($archive, [string] $name) {
    $entry = $archive.entries[$name]
    if (-not $entry -or $entry.FullName -cne $name) { throw "Missing release source $name." }
    $stream = $entry.Open()
    $buffer = [IO.MemoryStream]::new()
    try {
        $stream.CopyTo($buffer)
        return ,$buffer.ToArray()
    } finally { $stream.Dispose(); $buffer.Dispose() }
}

function Get-PreviousRows($archive) {
    # Resolve historical sources by their old target and language, never by guesswork.
    $entries = $archive.entries
    $oldManifest = Read-Text ((Get-ArchiveEntry 'home-components.json').Open()) | ConvertFrom-Json
    if ($oldManifest.schemaVersion -ne 1) { throw 'Unsupported previous home manifest.' }
    $rows = @{}
    foreach ($row in @($oldManifest.components) + @(Read-QualityComponents)) {
        if (-not (Test-ComponentPath $row.target) -or $rows.ContainsKey($row.target)) {
            throw 'Invalid previous target or duplicate.'
        }
        Assert-ComponentSources $row 'Invalid previous source path.'
        $rows[$row.target] = $row
    }
    return $rows
}

function Get-HomeIdentityStatus($text, $baseline) {
    $components = [Collections.Generic.List[object]]::new()
    Test-HomeRelease ($text.Replace("`r`n","`n").Replace("`r","`n").TrimStart([char]0xfeff)) 'LOCAL.md' $baseline
    return $components[0].status
}

function Get-LocalUpdate([byte[]] $original) {
    $text = $encoding.GetString($original)
    $status = Get-HomeIdentityStatus $text $release
    if ($status -eq 'verified') { return ,$original }
    if ($status -ne 'migrationPending' -and
        (-not $previous -or (Get-HomeIdentityStatus $text $previous.release) -notin @('verified','migrationPending'))) {
        throw 'The home record must identify the selected or verified previous delivery.'
    }
    $record = [ordered]@{schemaVersion=1; version=$release.version; tag='v'+$release.version
        sourceCommit=$release.sourceCommit; sha256=$release.sha256}
    $newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $block = @('<!-- ocmi-home-release -->','```json',($record | ConvertTo-Json -Compress),
        '```','<!-- /ocmi-home-release -->') -join $newline
    $pattern = '(?ms)^<!-- ocmi-home-release -->[ \t]*\r?\n.*?^<!-- /ocmi-home-release -->[ \t]*(?=\r?$)'
    if (-not $text.Contains('<!-- ocmi-home-release -->')) {
        $pattern = '(?m)^- (?:Active release|Действующий релиз): [^\r\n]+'
    }
    $matchesFound = [regex]::Matches($text, $pattern)
    if ($matchesFound.Count -ne 1) { throw 'Ambiguous active release text. Preserve it for review.' }
    $match = $matchesFound[0]
    return ,$encoding.GetBytes($text.Remove($match.Index, $match.Length).Insert($match.Index, $block))
}

function Get-HomePrefix([byte[]] $source, [string] $reference) {
    $body = $encoding.GetString($source).TrimStart([char]0xfeff).Replace("`r`n","`n").TrimEnd("`n")
    if ($reference) {
        $match = [regex]::Match($body, $referencePatternHome)
        if (-not $match.Success -or $match.Value.Split(':')[0] -cne $reference.Split(':')[0]) {
            throw 'Cannot reconcile the installed README reference.'
        }
        $body = $body.Remove($match.Index, $match.Length).Insert($match.Index, $reference)
    }
    return $body
}

function Get-HomeUpdate($row, $original) {
    if ($row.mode -eq 'local') { return ,(Get-LocalUpdate $original) }
    if ($row.mode -eq 'state') {
        if ($null -eq $original) { throw 'Restore the actual coordinator continuation before updating.' }
        return ,$original
    }
    $source = Read-HomeSource $package $row.sources.$language
    $prior = $previousRows[$row.target]
    if ($row.mode -eq 'exact') {
        if ($null -eq $original -or (Get-HomeHash $original) -eq (Get-HomeHash $source)) { return ,$source }
        if ($prior.mode -eq 'exact' -and
            (Get-HomeHash $original) -eq (Get-HomeHash (Read-HomeSource $previous $prior.sources.$language))) {
            return ,$source
        }
        throw 'File differs from the target and has no matching previous original. Reconcile local edits.'
    }
    $text = if ($null -eq $original) { '' } else { $encoding.GetString($original) }
    $reference = ''
    $referencePatternHome = '(?m)^(?:Agent reference|Справка для агента):[^\r\n]*'
    if ($row.mode -eq 'readme') {
        if ($null -eq $original) {
            $label = [regex]::Match($encoding.GetString($source), $referencePatternHome).Value.Split(':')[0]
            $guides = if ($language -eq 'ru') { @('координатор','память') } else { @('coordinator','memory') }
            $reference = $label + ": [Bootstrap](instructions/BOOTSTRAP.md), [$($guides[0])](instructions/COORDINATOR.md), [$($guides[1])](instructions/agent-memory.md)."
        } else {
            $lines = [regex]::Matches($text, $referencePatternHome)
            if ($lines.Count -ne 1) { throw 'Reconcile ambiguous README references first.' }
            $reference = $lines[0].Value
        }
    }
    $desired = Get-HomePrefix $source $reference
    if ($null -eq $original) { return ,$encoding.GetBytes($desired + "`n") }
    # Match a complete prefix. Preserve BOM, newline style and the untouched suffix verbatim.
    $body = $text.TrimStart([char]0xfeff)
    $normalized = $body.Replace("`r`n","`n")
    if ($normalized -ceq $desired -or $normalized.StartsWith($desired + "`n", 'Ordinal')) { return ,$original }
    if ($prior.mode -ne $row.mode) { throw 'No previous managed prefix is available.' }
    $old = Get-HomePrefix (Read-HomeSource $previous $prior.sources.$language) $reference
    if ($normalized -cne $old -and -not $normalized.StartsWith($old + "`n", 'Ordinal')) {
        throw 'The previous managed prefix was edited. Preserve local text for review.'
    }
    $newline = if ($body.Contains("`r`n")) { "`r`n" } else { "`n" }
    $prefix = $old.Replace("`n",$newline)
    if (-not $body.StartsWith($prefix, 'Ordinal')) { throw 'Mixed line endings in the managed prefix need review.' }
    return ,$encoding.GetBytes($text.Substring(0,$text.Length-$body.Length) + $desired.Replace("`n",$newline) + $body.Substring($prefix.Length))
}


function Get-HomeSelections {
    foreach ($id in 'personal-memory','tooldata') {
        Get-HomeDigest (Join-Path $HomePath "skills/addons/$id/selection.json")
    }
}

function New-HomePlan {
    $files = foreach ($row in $selected) {
        $path = Join-Path $HomePath $row.target
        try {
            $digest = Get-HomeDigest $path
            $original = $null
            if ($digest) {
                $original = [IO.File]::ReadAllBytes($path)
                if ((Get-HomeHash $original) -ne $digest) { throw "Concurrent edit at $path." }
            }
            $desired = Get-HomeUpdate $row $original
            $after = Get-HomeHash $desired
            if ($after -ne $digest) { $projection[$path] = $desired }
            [ordered]@{target=$row.target; beforeHash=$digest; afterHash=$after}
        } catch {
            Add-Component $row.id $path 'conflict' $_.Exception.Message
        }
    }
    return [ordered]@{
        schemaVersion=1; home=$HomePath; backup=$backup; language=$language
        archiveSHA256=$release.sha256; sourceCommit=$release.sourceCommit; version=$release.version
        selections=@(Get-HomeSelections); files=@($files)
    }
}

function Write-HomeBytes([string] $path, [byte[]] $bytes) {
    $stream = [IO.File]::Open($path, 'CreateNew', 'Write', 'None')
    try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) } finally { $stream.Dispose() }
}

function Save-HomePlan {
    $parent = [IO.Path]::GetDirectoryName($backup)
    if ((Get-PathKind $parent) -eq 'missing') { $null = [IO.Directory]::CreateDirectory($parent) }
    if ((Get-PathKind $parent) -ne 'directory') { throw 'Invalid backup parent.' }
    # Reserve a new name without adopting an existing directory created by a concurrent writer.
    $pending = Join-Path $parent ('.ocmi-home-' + [guid]::NewGuid().ToString('N'))
    $null = [IO.Directory]::CreateDirectory($pending)
    try {
        foreach ($item in $operation.changes) {
            if (-not $item.beforeHash) { continue }
            $source = Join-Path $HomePath $item.target
            if ((Get-HomeDigest $source) -ne $item.beforeHash) { throw "Concurrent edit at $source." }
            $path = Join-Path $pending "originals/$($item.target)"
            $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            Write-HomeBytes $path ([IO.File]::ReadAllBytes($source))
            if ((Get-HomeDigest $path) -ne $item.beforeHash) { throw "Original readback failed at $path." }
        }
        Write-HomeBytes (Join-Path $pending 'recovery.json') $journalBytes
        [IO.Directory]::Move($pending, $backup)
    } catch { throw "Cannot publish the backup. Inspect $pending. $($_.Exception.Message)" }
}

function Read-HomePlan {
    $path = Join-Path $backup 'recovery.json'
    if (-not $PlanHash -or (Get-PathKind $path) -ne 'file') { throw 'Supply the original preview hash and direct journal.' }
    $bytes = [IO.File]::ReadAllBytes($path)
    if ((Get-HomeHash $bytes) -ne $PlanHash) { throw 'Journal differs from the approved preview.' }
    $plan = $encoding.GetString($bytes) | ConvertFrom-Json
    if ($plan.schemaVersion -ne 1 -or $plan.home -ine $HomePath -or $plan.backup -ine $backup -or
        $plan.language -cne $language -or $plan.archiveSHA256 -ine $release.sha256 -or
        $plan.sourceCommit -ine $release.sourceCommit -or $plan.version -cne $release.version -or
        $plan.files.Count -ne $selected.Count -or
        ($plan.selections -join ':') -cne (@(Get-HomeSelections) -join ':')) {
        throw 'Journal scope, choices or delivery mismatch.'
    }
    for ($i = 0; $i -lt $selected.Count; $i++) {
        $item = $plan.files[$i]
        if ($item.target -cne $selected[$i].target -or $item.afterHash -notmatch '^[a-f0-9]{64}$' -or
            ($null -ne $item.beforeHash -and $item.beforeHash -notmatch '^[a-f0-9]{64}$') -or
            ($selected[$i].mode -eq 'state' -and $item.beforeHash -ne $item.afterHash)) {
            throw 'Unexpected recovery target or digest.'
        }
        if ($item.beforeHash -and $item.beforeHash -ne $item.afterHash) {
            $original = Join-Path $backup "originals/$($item.target)"
            if ((Get-HomeDigest $original) -ne $item.beforeHash) { throw "Damaged original at $original." }
        }
    }
    return $plan
}

function Assert-HomeSnapshot($plan, [string] $phase) {
    if (($plan.selections -join ':') -cne (@(Get-HomeSelections) -join ':')) {
        throw 'The selected home choices changed during the operation.'
    }
    foreach ($item in $plan.files) {
        $path = Join-Path $HomePath $item.target
        $digest = Get-HomeDigest $path
        if (($phase -ne 'after' -and $digest -eq $item.beforeHash) -or
            ($phase -ne 'before' -and $digest -eq $item.afterHash)) { continue }
        throw "Unexpected bytes at $path. Preserve the journal and reconcile this file."
    }
}

function Set-HomeTarget($item) {
    try { Write-HomeTarget $item }
    catch {
        Add-Component 'write' (Join-Path $HomePath $item.target) 'unverified' $_.Exception.Message
        throw
    }
}

function Write-HomeTarget($item) {
    $path = Join-Path $HomePath $item.target
    $before = $item.beforeHash
    $after = $item.afterHash
    if ($Mode -eq 'Recover') { $before, $after = $after, $before }
    $actual = Get-HomeDigest $path
    if ($actual -eq $after) { return }
    if ($actual -ne $before) { throw "Concurrent edit at $path." }
    if ($null -eq $after) {
        # Only a file introduced by this exact plan can be absent before recovery.
        [IO.File]::Delete($path)
    } else {
        $bytes = $projection[$path]
        if ($Mode -eq 'Recover') {
            $original = Join-Path $backup "originals/$($item.target)"
            if ((Get-PathKind $original) -ne 'file') { throw "Missing original at $original." }
            $bytes = [IO.File]::ReadAllBytes($original)
        }
        $parent = [IO.Path]::GetDirectoryName($path)
        if ((Get-PathKind $parent) -eq 'missing') { $null = [IO.Directory]::CreateDirectory($parent) }
        if ((Get-PathKind $parent) -ne 'directory') { throw "Invalid target directory at $parent." }
        $temp = Join-Path $parent ('.ocmi-update-' + [guid]::NewGuid().ToString('N') + '.tmp')
        Write-HomeBytes $temp $bytes
        try {
            if ((Get-HomeDigest $temp) -ne $after) { throw "Staging readback failed at $path." }
            if ((Get-HomeDigest $path) -ne $before) { throw "Concurrent edit at $path." }
            if ($null -eq $before) { [IO.File]::Move($temp, $path) }
            else { [IO.File]::Replace($temp, $path, [Management.Automation.Language.NullString]::Value) }
        } finally {
            if ((Get-PathKind $temp) -eq 'file') { [IO.File]::Delete($temp) }
        }
    }
    $operation.changed++
    if ((Get-HomeDigest $path) -ne $after) { throw "Write readback failed at $path." }
}


function Invoke-HomeOperation {
    $previous = $lock = $null
    $locked = $false
    try {
        if ($Mode -ne 'Preview') {
            $key = Get-HomeHash $encoding.GetBytes($HomePath.ToUpperInvariant())
            $lock = [Threading.Mutex]::new($false, "Global\OCMI-Home-$key")
            try { $locked = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
            if (-not $locked) { throw 'Another OCMI write is active for this home.' }
        }
        $placement = Resolve-OcmiBackupPlacement $HomePath '' $Delivery $BackupPath $OperationId -AllowHomeRetry:($Mode -ne 'Preview')
        $language = $placement.language
        $backup = $placement.backupPath
        $operation.backup = $backup
        if ($placement.migrationPending) { throw 'Use the preserving first import procedure for legacy choices.' }
        $selected = @($manifest | Where-Object {
            $_.mode -ne 'local' -and ($_.when -eq 'base' -or $placement.personal -eq 'enabled')
        }) + @($manifest | Where-Object mode -EQ 'local')
        $resume = $backup -and (Get-PathKind $backup) -eq 'directory'
        if ($resume) {
            $journal = Read-HomePlan
            $operation.planHash = $PlanHash
            Assert-HomeSnapshot $journal 'either'
        }
        if ($Mode -eq 'Recover') {
            if (-not $resume) { throw 'Recovery requires the original operation directory.' }
            $operation.changes = @($journal.files | Where-Object { $_.beforeHash -ne $_.afterHash })
            foreach ($item in $operation.changes) { Set-HomeTarget $item }
            Assert-HomeSnapshot $journal 'before'
            Add-Component 'recovery' $backup 'verified' 'Original bytes and prior absences match the saved plan.'
            return
        }
        $previousRows = @{}
        if ($PreviousDelivery) {
            $priorRoot = Get-AbsolutePath $PreviousDelivery
            if ((Get-OcmiPlacementDirectoryKind $priorRoot @($HomePath, $backup)) -ne 'directory') {
                throw 'Select a direct previous delivery outside the home and backup.'
            }
            $previous = Open-OcmiDelivery $priorRoot -ArchiveOnly
            if (($previous.zip.Comment -match '\A[0-9a-f]{40}\z' -and $previous.zip.Comment -ine $previous.release.sourceCommit) -or
                ($previous.release.tag -and $previous.release.tag -cne ('v' + $previous.release.version))) {
                throw 'Previous release identity mismatch.'
            }
            $previousRows = Get-PreviousRows $previous
            if ((Get-HomeIdentityStatus (Read-HomeText (Join-Path $HomePath 'LOCAL.md')) $previous.release) -notin @('verified','migrationPending')) {
                if (-not $resume) { throw 'The previous delivery does not match the home record.' }
                # An already completed operation may have recorded the new identity.
                $previousRows = @{}
            }
        }
        $plan = New-HomePlan
        $operation.changes = @($plan.files | Where-Object { $_.beforeHash -ne $_.afterHash })
        if ($components.status -contains 'conflict') { return }
        if ($resume) {
            for ($i = 0; $i -lt $selected.Count; $i++) {
                if ($plan.files[$i].afterHash -ne $journal.files[$i].afterHash) {
                    throw "Retry differs from the saved plan at $($plan.files[$i].target)."
                }
            }
        } else {
            $journalBytes = $encoding.GetBytes(($plan | ConvertTo-Json -Depth 5 -Compress) + "`n")
            $operation.planHash = Get-HomeHash $journalBytes
        }
        Invoke-HomeInspection
        if ($components.status | Where-Object { $_ -notin 'verified','notConfigured','disabled','declined' }) { return }
        if ($operation.changes.Count -and -not $backup) {
            throw 'Select a backup path or supply an operation ID with a configured location.'
        }
        if ($Mode -eq 'Preview') { return }
        if (-not $resume -and ($PlanHash -or $operation.changes.Count) -and $PlanHash -ne $operation.planHash) {
            throw 'Missing or changed preview hash. Review a fresh preview before writing.'
        }
        if (-not $operation.changes.Count) { return }
        # Projected checks describe the proposed result only. Never report them as actual on interruption.
        $components.RemoveRange(1, $components.Count - 1)
        if (-not $resume) { Save-HomePlan }
        $journal = Read-HomePlan
        Assert-HomeSnapshot $plan 'before'
        foreach ($item in $operation.changes) { Set-HomeTarget $item }
        Assert-HomeSnapshot $journal 'after'
        $projection.Clear()
        Invoke-HomeInspection
    } finally {
        if ($previous) { $previous.zip.Dispose() }
        if ($locked) { $lock.ReleaseMutex() }
        if ($lock) { $lock.Dispose() }
    }
}

