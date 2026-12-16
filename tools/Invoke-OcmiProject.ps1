[CmdletBinding()]
param(
    [string] $ProjectPath,
    [string] $Delivery,
    [ValidateSet('Verify', 'Update')] [string] $Mode = 'Verify',
    [ValidateSet('en', 'ru')] [string] $Language,
    [string] $BackupPath,
    [string] $SharedContinuation,
    [string] $HomePath,
    [string] $OperationId
)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false, $true)
$openMarker = '<!-- ocmi-project -->'
$closeMarker = '<!-- /ocmi-project -->'
$receiptTarget = '.ocmi/system/project-install.json'
$report = [Collections.Generic.List[object]]::new()
$continuation = $null
$changes = [Collections.Generic.List[object]]::new()
$hashes = [ordered]@{}
$changed = 0
$recovery = $null
$resume = $null
$placement = $null
$projectLock = $null
$locked = $false

function Add-Result($id, $path, $status, $detail) {
    $report.Add([ordered]@{ id = $id; path = $path; status = $status; detail = $detail })
}

function Get-Digest([byte[]] $bytes) {
    $stream = [IO.MemoryStream]::new($bytes, $false)
    try { return Get-StreamHash $stream } finally { $stream.Dispose() }
}

function Read-EntryBytes([string] $name) {
    $stream = (Get-ArchiveEntry $name).Open()
    $buffer = [IO.MemoryStream]::new()
    try {
        $stream.CopyTo($buffer)
        return ,$buffer.ToArray()
    } finally { $buffer.Dispose(); $stream.Dispose() }
}

function Read-ProjectFile([string] $path) {
    switch (Get-PathKind $path) {
        'missing' { return $null }
        'file' { return ,([IO.File]::ReadAllBytes($path)) }
        default { throw "Expected a direct file or an available path at $path." }
    }
}

function Read-ProjectManifest {
    $manifest = Read-Text ((Get-ArchiveEntry 'project-components.json').Open()) | ConvertFrom-Json
    if ($manifest.schemaVersion -ne 1 -or $manifest.components -isnot [array]) {
        throw 'Unsupported project component manifest.'
    }
    $quality = @(Read-QualityComponents)
    foreach ($row in $quality) { $row.target = '.ocmi/system/' + $row.target }
    $rows = @($manifest.components) + $quality
    $ids = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $targets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($row in $rows) {
        if (-not (Register-Component $row $ids $targets '^[a-z][a-z0-9_-]*$') -or
            $row.id -in @('project-version-label','project-entry-links','continuation-route') -or
            $row.target -eq $receiptTarget -or $row.target -like "$receiptTarget/*" -or
            ($row.target -ceq 'AGENTS.md' -and $row.mode -cne 'managed') -or
            ($row.target -cne 'AGENTS.md' -and ($row.mode -cne 'exact' -or $row.target -cnotlike '.ocmi/system/*'))) {
            throw 'Invalid, duplicate or out-of-scope project component.'
        }
        Assert-ComponentSources $row 'Invalid project component source.'
    }
    Assert-ComponentTargets $targets 'Project component file/directory collision.'
    $versionRow = @($rows | Where-Object { $_.target -ceq '.ocmi/system/VERSION.md' })
    if (-not $targets.Contains('AGENTS.md') -or $versionRow.Count -ne 1 -or
        $versionRow[0].sources.en -cne 'VERSION.md' -or $versionRow[0].sources.ru -cne 'VERSION.md') {
        throw 'Missing project entry or release version binding.'
    }
    return $rows
}

function Get-RelativeLink([string] $path) {
    $rootUri = [Uri]::new($ProjectPath.TrimEnd('\') + '\')
    $link = $rootUri.MakeRelativeUri([Uri]::new($path)).ToString()
    if ($link -match '^file:') { throw 'Shared continuation must be reachable by a relative link.' }
    return $link.Replace('(', '%28').Replace(')', '%29')
}

function Get-ManagedBlockEnd([string] $body) {
    $openCount = [regex]::Matches($body, [regex]::Escape($openMarker)).Count
    $closeCount = [regex]::Matches($body, [regex]::Escape($closeMarker)).Count
    if ($openCount -eq 0 -and $closeCount -eq 0) { return 0 }
    if ($openCount -ne 1 -or $closeCount -ne 1 -or
        (-not $body.StartsWith("$openMarker`n", 'Ordinal') -and -not $body.StartsWith("$openMarker`r`n", 'Ordinal'))) {
        throw 'The root entry has damaged, duplicate or displaced managed markers.'
    }
    $end = $body.IndexOf($closeMarker, [StringComparison]::Ordinal) + $closeMarker.Length
    if ($body.Length -gt $end -and $body[$end] -notin @("`r", "`n")) { throw 'The closing marker must end its line.' }
    return $end
}

function Get-ManagedEntry([byte[]] $template, [byte[]] $original, [string] $previousHash) {
    # Round-tripping strict UTF-8 preserves every original byte, including CRLF and the BOM.
    $common = $encoding.GetString($template).TrimStart([char]0xfeff).Replace("`r`n", "`n").TrimEnd("`r", "`n")
    if ($SharedContinuation) {
        foreach ($name in @('STATE.md', 'PLAN.md')) {
            $canonical = '.ocmi/memory/' + $name
            $destination = Join-Path ([IO.Path]::GetDirectoryName($SharedContinuation)) $name
            $common = $common.Replace($canonical, (Get-RelativeLink $destination))
        }
    }
    if ($common.Contains($openMarker) -or $common.Contains($closeMarker)) { throw 'Template contains reserved project markers.' }
    $block = "$openMarker`n$common`n$closeMarker"
    $body = ''
    if ($null -ne $original) { $body = $encoding.GetString($original) }
    $bom = ''
    if ($body.StartsWith([string][char]0xfeff, 'Ordinal')) {
        $bom = $body.Substring(0, 1)
        $body = $body.Substring(1)
    }
    $end = Get-ManagedBlockEnd $body
    if ($end -eq 0) {
        if ($previousHash) { throw 'The installed managed block is missing. Recover or reconcile the root entry.' }
        $body = $block + "`n`n" + $body
    } else {
        $existing = $body.Substring(0, $end)
        $normalized = $existing.Replace("`r`n", "`n")
        if ($normalized -cne $block) {
            if (-not $previousHash -or (Get-Digest $encoding.GetBytes($normalized)) -ne $previousHash) {
                throw 'The managed block has local edits. Reconcile it against its saved original.'
            }
            $replacement = $block
            if ($body.StartsWith("$openMarker`r`n", 'Ordinal')) { $replacement = $block.Replace("`n", "`r`n") }
            $body = $replacement + $body.Substring($end)
        }
    }
    return [pscustomobject]@{ bytes = $encoding.GetBytes($bom + $body); digest = Get-Digest $encoding.GetBytes($block) }
}

function Test-ProjectVersionLabel([string] $path, [string] $releaseVersion) {
    $bytes = Read-ProjectFile $path
    if ($null -eq $bytes) { return }
    $body = $encoding.GetString($bytes).TrimStart([char]0xfeff)
    $end = Get-ManagedBlockEnd $body
    if ($end -eq 0) { return }

    $label = '(?:Installed OCMI version|OCMI version|Версия установленной ОКПИ|Версия ОКПИ)'
    $version = '(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)'
    $lineStart = '^ {0,3}(?:(?:[-+*]|[0-9]+[.)])[ \t]+)?'
    $legacy = '(?:' + $lineStart + '|(?<=[.!?;])[ \t]+)' +
        '(?:Файловый профиль — ОКПИ[ \t]+(?<version>' + $version + ')(?: по AGENTS PRIMARY)?\.' +
        '|Номер файловой ОКПИ[ \t]+(?<version>' + $version + ');)(?=[ \t]|$)'
    $versions = [Collections.Generic.List[string]]::new()
    $ambiguous = $false
    $fence = ''
    foreach ($line in ($body.Substring($end) -split '\r\n|\n|\r')) {
        if ($line -match '^ {0,3}(?<fence>`{3,}|~{3,})(?<rest>.*)$') {
            $run = $Matches.fence
            if (-not $fence) { $fence = $run }
            elseif ($run.StartsWith($fence, 'Ordinal') -and [string]::IsNullOrWhiteSpace($Matches.rest)) { $fence = '' }
            continue
        }
        if ($fence -or $line -match '^(?: {0,3}>| {4}|\t)') { continue }

        if ($line -match ($lineStart + '(?<bold>\*\*|__)?' + $label +
            '[ \t]*(?:\k<bold>:[ \t]*|:[ \t]*\k<bold>|:[ \t]*)(?<value>.*)$')) {
            if ($Matches.value -match ('^[ \t]*(?<wrap>\*\*|__|`|)v?(?<version>' + $version + ')\k<wrap>\.?[ \t]*$')) {
                $versions.Add($Matches.version)
            } else { $ambiguous = $true }
            continue
        }
        foreach ($match in [regex]::Matches($line, $legacy, 'IgnoreCase, CultureInvariant')) {
            $versions.Add($match.Groups['version'].Value)
        }
    }

    if ($ambiguous -or $versions.Count -gt 1) {
        Add-Result 'project-version-label' $path 'conflict' 'The local installed OCMI version label is ambiguous.'
    } elseif ($versions.Count -eq 0) {
        Add-Result 'project-version-label' $path 'verified' 'No recognized local installed OCMI version label.'
    } elseif ($versions[0] -ceq $releaseVersion) {
        Add-Result 'project-version-label' $path 'verified' 'The local installed OCMI version label matches the selected release.'
    } else {
        Add-Result 'project-version-label' $path 'stale' "The local installed OCMI version label is $($versions[0]). Expected $releaseVersion."
    }
}

function Get-ExpectedFile($id, [string] $target, $before, [byte[]] $after) {
    $beforeHash = $null
    if ($null -ne $before) { $beforeHash = Get-Digest $before }
    return [pscustomobject]@{
        id = $id; path = Join-Path $ProjectPath $target; target = $target; before = $before; beforeHash = $beforeHash
        after = $after; afterHash = Get-Digest $after
    }
}

function Add-Expected($item) {
    if ($item.beforeHash -eq $item.afterHash) {
        Add-Result $item.id $item.path 'verified' 'Matches the selected release or recorded continuation.'
        return
    }
    $status = 'stale'
    if ($null -eq $item.before) { $status = 'missing' }
    Add-Result $item.id $item.path $status 'Update required.'
    $changes.Add($item)
}

function Read-Receipt([byte[]] $bytes) {
    $record = $encoding.GetString($bytes) | ConvertFrom-Json
    if ($record.schemaVersion -ne 1 -or $record.language -cnotin @('en','ru') -or
        $record.hashes -isnot [pscustomobject] -or $record.hashes.'AGENTS.md' -notmatch '^[a-fA-F0-9]{64}$' -or
        ($null -ne $record.sharedContinuation -and $record.sharedContinuation -isnot [string])) {
        throw 'Invalid project installation record.'
    }
    foreach ($field in $record.hashes.PSObject.Properties) {
        if ($field.Value -isnot [string] -or $field.Value -notmatch '^[a-fA-F0-9]{64}$') {
            throw 'Invalid previous component digest.'
        }
        if ($field.Name -cnotin $manifest.target) {
            throw "A previously installed component needs explicit retirement: $($field.Name)."
        }
    }
    return $record
}

function Test-Continuation {
    $memory = Join-Path $ProjectPath '.ocmi/memory'
    $plan = Join-Path $memory 'PLAN.md'
    $state = Join-Path $memory 'STATE.md'
    if ($SharedContinuation) {
        if ((Get-PathKind $plan) -ne 'missing' -or (Get-PathKind $state) -ne 'missing') {
            throw 'A local continuation already exists or its path is obstructed.'
        }
        $plan = Get-AbsolutePath $SharedContinuation
        if ([IO.Path]::GetFileName($plan) -ine 'PLAN.md' -or (Test-WithinPath $plan $ProjectPath)) {
            throw 'Specify one authoritative PLAN.md outside the selected project.'
        }
        $state = Join-Path ([IO.Path]::GetDirectoryName($plan)) 'STATE.md'
    }
    $planKind = Get-PathKind $plan
    $stateKind = Get-PathKind $state
    $check = & $checker -ProjectPath $ProjectPath -SharedContinuation $SharedContinuation -AsObject
    $route = $check.route
    if ($route.status -notin @('verified','conflict','unverified') -or
        $check.entry.status -notin @('verified','conflict','unverified')) {
        throw 'The continuation checker did not return both results.'
    }
    $script:continuation = $route
    Add-Result 'project-entry-links' (Join-Path $ProjectPath 'AGENTS.md') $check.entry.status $check.entry.detail
    if ($route.status -eq 'unverified' -or $SharedContinuation -or $receipt -or
        ($planKind -eq 'file' -and $stateKind -eq 'file')) {
        Add-Result 'continuation-route' $state $route.status $route.detail
        if ($route.status -eq 'verified') {
            foreach ($file in @($state,$plan)) {
                Add-Result ([IO.Path]::GetFileNameWithoutExtension($file)) $file 'verified' 'Existing continuation is readable.'
            }
        }
        return
    }
    foreach ($legacy in @('docs/memory/STATE.md', 'docs/memory/PLAN.md', 'STATE.md', 'PLAN.md')) {
        $legacyPath = Join-Path $ProjectPath $legacy
        if ((Get-PathKind $legacyPath) -ne 'missing') { throw "Reconcile the existing continuation at $legacyPath before seeding." }
    }
    $entryBytes = Read-ProjectFile (Join-Path $ProjectPath 'AGENTS.md')
    $priorRoute = $null -ne $entryBytes -and
        $encoding.GetString($entryBytes) -match '(?i)\bocmi\b|\.ocmi[/\\]|(?:PLAN|STATE)\.md'
    $resumeSeeds = $null -ne $resume -and $resume.ContainsKey('.ocmi/memory/STATE.md') -and
        $resume.ContainsKey('.ocmi/memory/PLAN.md')
    if (-not $resumeSeeds -and ($planKind -ne 'missing' -or $stateKind -ne 'missing' -or
        (Get-PathKind (Join-Path $ProjectPath '.ocmi')) -ne 'missing' -or $priorRoute)) {
        throw "The continuation needs review: $state ($stateKind), $plan ($planKind)."
    }
    $script:continuation = $null
    $prefix = ''
    if ($Language -ceq 'ru') { $prefix = 'locales/ru/' }
    foreach ($name in @('STATE.md','PLAN.md')) {
        $bytes = Read-EntryBytes ($prefix + 'templates/project/' + $name)
        $target = '.ocmi/memory/' + $name
        $before = Read-ProjectFile (Join-Path $ProjectPath $target)
        $item = Get-ExpectedFile $name $target $before $bytes
        if ($null -ne $before -and $item.beforeHash -ne $item.afterHash) {
            throw "An interrupted initial continuation changed at $target."
        }
        Add-Expected $item
    }
}

$recordedRelease = $null
function Inspect-Project {
    $script:recordedRelease = $null
    $report.Clear()
    $script:continuation = $null
    $changes.Clear()
    $hashes.Clear()
    $receiptPath = Join-Path $ProjectPath $receiptTarget
    $receipt = $null
    $receiptBytes = Read-ProjectFile $receiptPath
    if ($null -ne $receiptBytes) {
        $receipt = Read-Receipt $receiptBytes
        if ($receipt.version -is [string] -and $receipt.version -cmatch '\A[0-9]+\.[0-9]+\.[0-9]+\z' -and
            $receipt.sourceCommit -is [string] -and $receipt.sourceCommit -match '\A[0-9a-f]{40}\z' -and
            $receipt.archiveSHA256 -is [string] -and $receipt.archiveSHA256 -match '\A[0-9a-f]{64}\z') {
            $script:recordedRelease = [ordered]@{
                version = $receipt.version; sourceCommit = $receipt.sourceCommit; sha256 = $receipt.archiveSHA256
            }
        }
        if ($Language -and $Language -cne $receipt.language) { throw 'Language differs from the installation record.' }
        if ($SharedContinuation -and $SharedContinuation -ine $receipt.sharedContinuation) {
            throw 'Shared continuation differs from the installation record.'
        }
        $Language = $receipt.language
        $SharedContinuation = $receipt.sharedContinuation
    }
    if (-not $Language) { throw 'Initial project adoption requires an explicit Language (en or ru).' }
    if ($SharedContinuation) { $SharedContinuation = Get-AbsolutePath $SharedContinuation }
    try { Test-Continuation } catch { Add-Result 'continuation' $ProjectPath 'conflict' $_.Exception.Message }
    foreach ($row in $manifest) {
        $target = $row.target
        $path = Join-Path $ProjectPath $target
        try {
            $before = Read-ProjectFile $path
            $after = Read-EntryBytes $row.sources.$Language
            $previousHash = $null
            if ($receipt) { $previousHash = $receipt.hashes.$target }
            $managed = $row.mode -ceq 'managed'
            if ($managed) {
                $entry = Get-ManagedEntry $after $before $previousHash
                $hashes[$target] = $entry.digest
                $after = $entry.bytes
            }
            $item = Get-ExpectedFile $row.id $target $before $after
            if (-not $managed) {
                $hashes[$target] = $item.afterHash
                if ($null -ne $before -and $item.beforeHash -ne $item.afterHash -and $item.beforeHash -ne $previousHash) {
                    throw 'File differs from both installed and target release. Reconcile the local bytes.'
                }
            }
            Add-Expected $item
        } catch { Add-Result $row.id $path 'conflict' $_.Exception.Message }
    }
    if ($report.status -contains 'conflict' -or $report.status -contains 'unverified') { return }
    $record = [ordered]@{
        schemaVersion = 1; language = $Language; sharedContinuation = $SharedContinuation
        version = $package.release.version; sourceCommit = $package.release.sourceCommit
        archiveSHA256 = $package.release.sha256; hashes = $hashes
    }
    $bytes = $encoding.GetBytes((ConvertTo-Json $record -Depth 5) + "`n")
    Add-Expected (Get-ExpectedFile 'installation' $receiptTarget $receiptBytes $bytes)
}

function Get-CurrentDigest([string] $path) {
    $kind = Get-PathKind $path
    if ($kind -eq 'missing') { return $null }
    if ($kind -ne 'file') { throw "Cannot verify the current target at $path ($kind)." }
    return Get-FileDigest $path
}

function Write-NewFile([string] $path, [byte[]] $bytes) {
    $stream = [IO.File]::Open($path, 'CreateNew', 'Write', 'None')
    try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) } finally { $stream.Dispose() }
}

function Get-BackupDestination {
    if (-not $placement -or $placement.status -eq 'needsBackupLocation') {
        throw 'Select a backup location in the home placement record or provide an explicit BackupPath.'
    }
    if (-not $placement.backupPath) {
        throw 'Supply an OperationId for the configured backup location or provide an explicit BackupPath.'
    }
    $destination = $placement.backupPath
    $protected = @($ProjectPath, $Delivery, $placement.home)
    if ((Get-OcmiPlacementDirectoryKind $destination $protected) -notin @('missing', 'directory')) {
        throw 'The backup path is redirected, blocked or overlaps an installation or delivery.'
    }
    return $destination
}

function Test-RecoveryFields($record, [string[]] $fields) {
    if ($record -isnot [pscustomobject]) { return $false }
    $names = @($record.PSObject.Properties.Name)
    return $names.Count -eq $fields.Count -and @($names | Where-Object { $_ -cnotin $fields }).Count -eq 0
}

function Read-Recovery([string] $destination) {
    $journalPath = Join-Path $destination 'recovery.json'
    if ((Get-PathKind $journalPath) -ne 'file') { throw 'Existing BackupPath needs its original direct recovery.json.' }
    $json = Read-Text ([IO.File]::OpenRead($journalPath))
    $journal = ConvertFrom-Json -InputObject $json -NoEnumerate
    if (-not (Test-RecoveryFields $journal @('project','archiveSHA256','version','files')) -or
        $journal.project -isnot [string] -or $journal.project -ine $ProjectPath -or
        $journal.archiveSHA256 -isnot [string] -or $journal.archiveSHA256 -ine $package.release.sha256 -or
        $journal.version -isnot [string] -or $journal.version -cne $package.release.version -or
        $journal.files -isnot [array] -or $journal.files.Count -eq 0) {
        throw 'The recovery journal does not identify this project and delivery.'
    }
    # ConvertFrom-Json silently keeps only the last occurrence of a repeated key.
    if ([regex]::Matches($json, '"(?:[^"\\]|\\.)*"\s*:').Count -ne 4 + 4 * $journal.files.Count) {
        throw 'The recovery journal needs unique fields.'
    }
    $files = @{}
    $originals = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $allowed = @($manifest.target) + @($receiptTarget, '.ocmi/memory/STATE.md', '.ocmi/memory/PLAN.md')
    foreach ($entry in $journal.files) {
        if (-not (Test-RecoveryFields $entry @('target','original','beforeSHA256','afterSHA256')) -or
            $entry.target -isnot [string] -or $entry.target -cnotin $allowed -or $files.ContainsKey($entry.target) -or
            $entry.afterSHA256 -isnot [string] -or $entry.afterSHA256 -notmatch '\A[a-f0-9]{64}\z') {
            throw 'Invalid or duplicated target in the recovery journal.'
        }
        if ($null -ne $entry.beforeSHA256) {
            if ($entry.beforeSHA256 -isnot [string] -or $entry.beforeSHA256 -notmatch '\A[a-f0-9]{64}\z' -or
                $entry.beforeSHA256 -eq $entry.afterSHA256 -or $entry.original -isnot [string] -or
                $entry.original -notmatch '\Abefore-[a-f0-9]{32}\.bin\z' -or -not $originals.Add($entry.original) -or
                $entry.target -in @('.ocmi/memory/STATE.md', '.ocmi/memory/PLAN.md')) { throw 'Invalid original file binding.' }
            if ((Get-CurrentDigest (Join-Path $destination $entry.original)) -ne $entry.beforeSHA256) {
                throw "Backup readback failed for $($entry.target)."
            }
        } elseif ($null -ne $entry.original) { throw 'An absent original cannot have a recovery copy.' }
        $path = Join-Path $ProjectPath $entry.target
        $actual = Get-CurrentDigest $path
        if ($actual -ne $entry.beforeSHA256 -and $actual -ne $entry.afterSHA256) {
            throw "The current file matches neither recorded recovery state at $path."
        }
        $files.Add($entry.target, $entry)
    }
    return $files
}

function Save-Recovery {
    $destination = Get-BackupDestination
    if ($null -ne $resume) {
        foreach ($item in $changes) {
            $entry = $resume[$item.target]
            if (-not $entry -or $item.beforeHash -ne $entry.beforeSHA256 -or $item.afterHash -ne $entry.afterSHA256) {
                throw "The pending change differs from the recovery journal at $($item.path)."
            }
        }
        return $destination
    }
    $parent = [IO.Path]::GetDirectoryName($destination)
    if ($placement.backupSource -ne 'explicit') {
        $anchor = $placement.backupRoot
        if ($placement.backupSource -eq 'tooldata') { $anchor = $placement.toolDataPath }
        if ((Get-PathKind $anchor) -ne 'directory') { throw 'The configured backup directory binding is unavailable.' }
        if ((Get-PathKind $parent) -eq 'missing') { $null = [IO.Directory]::CreateDirectory($parent) }
    }
    if ((Get-PathKind $parent) -ne 'directory' -or (Get-PathKind $destination) -ne 'missing') {
        throw 'BackupPath must name a new directory in an existing direct parent.'
    }
    $null = New-Item -ItemType Directory -Path $destination -ErrorAction Stop
    $records = foreach ($item in $changes) {
        if ((Get-CurrentDigest $item.path) -ne $item.beforeHash) { throw "Target changed during preflight at $($item.path)." }
        $copy = $null
        if ($null -ne $item.before) {
            $copy = 'before-' + [guid]::NewGuid().ToString('N') + '.bin'
            $saved = Join-Path $destination $copy
            Write-NewFile $saved $item.before
            if ((Get-FileDigest $saved) -ne $item.beforeHash) { throw "Backup readback failed at $saved." }
        }
        [ordered]@{ target = $item.target; original = $copy; beforeSHA256 = $item.beforeHash; afterSHA256 = $item.afterHash }
    }
    $journal = [ordered]@{
        project = $ProjectPath; version = $package.release.version; archiveSHA256 = $package.release.sha256
        files = @($records)
    }
    $manifestPath = Join-Path $destination 'recovery.json'
    $data = $encoding.GetBytes(($journal | ConvertTo-Json -Depth 5) + "`n")
    Write-NewFile $manifestPath $data
    if ((Get-FileDigest $manifestPath) -ne (Get-Digest $data)) { throw 'Recovery manifest readback failed.' }
    return $destination
}

function Set-ProjectFile($item) {
    $parent = [IO.Path]::GetDirectoryName($item.path)
    $kind = Get-PathKind $parent
    if ($kind -eq 'missing') { $null = [IO.Directory]::CreateDirectory($parent) }
    if ((Get-PathKind $parent) -ne 'directory') { throw "Expected a direct directory at $parent." }
    $temp = Join-Path $parent ('.ocmi-update-' + [guid]::NewGuid().ToString('N') + '.tmp')
    $created = $false
    try {
        Write-NewFile $temp $item.after
        $created = $true
        if ((Get-FileDigest $temp) -ne $item.afterHash) { throw "Staging readback failed at $temp." }
        if ((Get-CurrentDigest $item.path) -ne $item.beforeHash) { throw "Concurrent edit at $($item.path)." }
        if ($null -eq $item.beforeHash) {
            [IO.File]::Move($temp, $item.path)
        } else {
            # Preserve Windows ACLs while replacing the file atomically.
            [IO.File]::Replace($temp, $item.path, [System.Management.Automation.Language.NullString]::Value)
        }
        $created = $false
        if ((Get-CurrentDigest $item.path) -ne $item.afterHash) { throw "Updated file readback failed at $($item.path)." }
    } finally {
        if ($created -and (Get-PathKind $temp) -eq 'file') { [IO.File]::Delete($temp) }
    }
}

$stage = 'delivery'
$target = $Delivery
try {
    $helperPath = Join-Path $PSScriptRoot 'OcmiDelivery.ps1'
    $libraryStream = [IO.File]::OpenRead($helperPath)
    try {
        if ((Get-FileHash -InputStream $libraryStream -Algorithm SHA256).Hash -ne '42FF426F96595AC7499CE1FBF494E30071B2CA287913C4355902958E8B036BA7') {
            throw 'The release delivery helper differs from the expected implementation.'
        }
        . $helperPath
    } finally { $libraryStream.Dispose() }
    $Delivery = Get-AbsolutePath $Delivery
    $package = Open-OcmiDelivery $Delivery $PSCommandPath
    $entries = $package.entries
    $manifest = @(Read-ProjectManifest)
    $checker = Join-Path $PSScriptRoot 'Test-OcmiMemoryLink.ps1'
    if ((Get-PathKind $checker) -ne 'file') { throw 'Missing direct continuation checker.' }
    $checkerStream = [IO.File]::OpenRead($checker)
    if ((Get-StreamHash $checkerStream) -ne (Get-Digest (Read-EntryBytes 'tools/Test-OcmiMemoryLink.ps1'))) {
        throw 'The continuation checker differs from the verified archive.'
    }
    $stage = 'project'
    $target = $ProjectPath
    $ProjectPath = Get-AbsolutePath $ProjectPath
    if ($SharedContinuation) { $SharedContinuation = Get-AbsolutePath $SharedContinuation }
    if ((Get-PathKind $ProjectPath) -ne 'directory' -or $ProjectPath.Length -le 3 -or
        (Test-WithinPath $ProjectPath $Delivery) -or (Test-WithinPath $Delivery $ProjectPath)) {
        throw 'Select an existing project directory separate from the delivery.'
    }
    if ($Mode -eq 'Update') {
        $lockId = Get-Digest $encoding.GetBytes($ProjectPath.ToUpperInvariant())
        $projectLock = [Threading.Mutex]::new($false, "Global\OCMI-Project-$lockId")
        try { $locked = $projectLock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
        if (-not $locked) { throw 'Another OCMI update is active for this project.' }
        $stage = 'backup'
        $target = if ($BackupPath) { $BackupPath } else { $HomePath }
        $placement = Resolve-OcmiBackupPlacement $HomePath $ProjectPath $Delivery $BackupPath $OperationId -AllowProjectRetry
        if ($placement.backupPath) {
            $destination = Get-BackupDestination
            if ((Get-PathKind $destination) -eq 'directory') { $resume = Read-Recovery $destination }
        }
    } else {
        $stage = 'scope'
        $target = $HomePath
        $null = Resolve-OcmiBackupPlacement $HomePath $ProjectPath $Delivery -ScopeOnly
    }
    $stage = 'installation'
    $target = Join-Path $ProjectPath $receiptTarget
    Inspect-Project
    if ($Mode -eq 'Update' -and $changes.Count -and $report.status -notcontains 'conflict' -and $report.status -notcontains 'unverified') {
        $stage = 'backup'
        $target = $placement.backupPath
        $recovery = Save-Recovery
        $stage = 'update'
        foreach ($item in $changes) {
            $target = $item.path
            Set-ProjectFile $item
            $changed++
        }
        $target = $ProjectPath
        Inspect-Project
    }
    $stage = 'project-version-label'
    $target = Join-Path $ProjectPath 'AGENTS.md'
    if (-not ($report | Where-Object { $_.id -eq 'project-entry' -and $_.status -eq 'conflict' })) {
        Test-ProjectVersionLabel $target $package.release.version
    }
} catch {
    Add-Result $stage $target 'unverified' $_.Exception.Message
} finally {
    if ($checkerStream) { $checkerStream.Dispose() }
    if ($locked) { $projectLock.ReleaseMutex() }
    if ($projectLock) { $projectLock.Dispose() }
    if ($package) { $package.zip.Dispose() }
}

$status = 'verified'
$exitCode = 0
if ($report.status -contains 'unverified') { $status = 'unverified'; $exitCode = 2 }
elseif (@($report | Where-Object { $_.status -ne 'verified' }).Count -gt 0) { $status = 'incomplete'; $exitCode = 1 }
$result = [ordered]@{
    status = $status; scope = 'project'; project = $ProjectPath; mode = $Mode
    version = $package.release.version; sourceCommit = $package.release.sourceCommit; changed = $changed
    recordedRelease = $recordedRelease; archiveSHA256 = $package.release.sha256
    backup = $recovery; components = $report.ToArray(); continuation = $continuation
}
$json = $result | ConvertTo-Json -Depth 6
[regex]::Replace($json, '[^\x00-\x7f]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
exit $exitCode
