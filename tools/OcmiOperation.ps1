#Requires -Version 7.0
# Loaded only by the managed modes of Invoke-OcmiBase after delivery verification.
function Get-OpDigest([string]$Text) { Get-ByteHash $encoding.GetBytes($Text) }

function ConvertTo-OpCanonical($Value) {
    if ($Value -is [Collections.IDictionary]) {
        [string[]]$keys = @($Value.psbase.Keys)
        [array]::Sort($keys, [StringComparer]::Ordinal)
        $map = [ordered]@{}
        foreach ($key in $keys) { $map[$key] = ConvertTo-OpCanonical $Value[$key] }
        return $map
    }
    if ($Value -is [array]) {
        $items = foreach ($item in $Value) { ConvertTo-OpCanonical $item }
        return ,@($items)
    }
    return $Value
}

function Get-OpPlanHash($Plan) {
    Get-OpDigest (ConvertTo-Json (ConvertTo-OpCanonical $Plan) -Depth 20 -Compress)
}

function Get-OpId($Role) {
    # Stable across preview/apply, seeded only by the random operation UUID.
    $hex = (Get-OpDigest "$OperationId/$Role").Substring(0,32)
    return [guid]::ParseExact($hex,'N').ToString()
}

function Get-OpAcl($Path) {
    $acl = [IO.FileSystemAclExtensions]::GetAccessControl([IO.FileInfo]::new($Path))
    $acl.GetSecurityDescriptorSddlForm('Access,Owner,Group')
}

function Get-OpFile($Path, [switch]$Writing) {
    $path = Assert-OcmiPath $Path
    if (![IO.File]::Exists($path)) {
        if ([IO.Directory]::Exists($path)) { throw "Expected a file at $path." }
        return [ordered]@{present=$false}
    }
    $null = [Ocmi.WindowsPathInspection]::InspectTarget($path,$false,$Writing)
    $info = [IO.FileInfo]::new($path)
    return [ordered]@{
        present=$true; type='file'; bytes=$info.Length; sha256=(Get-FileDigest $path).ToLowerInvariant()
        rights=Get-OpAcl $path; ticks=$info.LastWriteTimeUtc.Ticks; attributes=[int]$info.Attributes
    }
}

function Test-OpState($Actual, $Expected) {
    if ($Actual.present -ne $Expected.present) { return $false }
    if (!$Expected.present) { return $true }
    return $Actual.sha256 -ceq $Expected.sha256 -and $Actual.bytes -eq $Expected.bytes -and
        $Actual.ticks -eq $Expected.ticks -and $Actual.attributes -eq $Expected.attributes -and
        ($Expected.rights -eq 'inherit' -or $Actual.rights -ceq $Expected.rights)
}

function Assert-OpBlob($Path, $Digest) {
    $file = Assert-OcmiPath $Path
    if (![IO.File]::Exists($file) -or (Get-FileDigest $file) -ne $Digest) {
        throw "Missing or damaged recovery material at $file."
    }
}

function Write-OpFile($Path, [byte[]]$Bytes) {
    $file = Assert-OcmiPath $Path
    $stream = [IO.File]::Open($file,'CreateNew','Write','None')
    try { $stream.Write($Bytes,0,$Bytes.Length); $stream.Flush($true) }
    finally { $stream.Dispose() }
}

function Save-OpJournal {
    # Authenticate the mutable cursor as well as the immutable, independently
    # pinned plan. A changed local hash alone cannot authorize recovery.
    $record.Remove('seal')
    $digest = Get-OpDigest (ConvertTo-Json $record -Compress -Depth 20)
    $record.seal = [Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect(
        $encoding.GetBytes($digest), $null, 'CurrentUser'))
    $bytes = $encoding.GetBytes((ConvertTo-Json $record -Compress -Depth 20))
    $file = Assert-OcmiPath $journal
    $pending = "$file.new"
    Write-OpFile $pending $bytes
    Assert-OpBlob $pending (Get-ByteHash $bytes)
    [IO.File]::Move($pending,$file,$true)
}

function Read-OpJournal($Path) {
    $item = Read-OcmiRecord $Path operation 'operationId planHash owner roots before after originals steps holds plan status directories retiring seal'
    $seal = [Convert]::FromBase64String($item.seal)
    $item.Remove('seal')
    $digest = Get-OpDigest (ConvertTo-Json $item -Compress -Depth 20)
    if ($encoding.GetString([Security.Cryptography.ProtectedData]::Unprotect($seal,$null,'CurrentUser')) -cne $digest -or
        $item.planHash -cne (Get-OpPlanHash $item.plan) -or $item.operationId -cne $item.plan.operationId -or
        $item.roots.home -cne $layout.Home -or $item.roots.recovery -cne $vault -or
        $item.owner -cne $owner) { throw 'Untrusted operation journal.' }
    return $item
}

function Get-OpHistory {
    if (![IO.Directory]::Exists($vault)) { return }
    foreach ($file in [IO.Directory]::EnumerateFileSystemEntries($vault)) {
        $name = [IO.Path]::GetFileName($file)
        if ($name -cmatch '^[0-9a-f-]{36}\.json$') {
            $entry = Read-OpJournal $file
            if ($name -cne "$($entry.operationId).json") { throw 'Wrong operation file.' }
            $entry
        } elseif ($name -cnotmatch '^(?:[0-9a-f]{64}\.bin|[0-9a-f-]{36}-[0-9a-f]{64}\.late)$') {
            throw "Unexpected recovery entry $name. Inspect before continuing."
        }
    }
}

function Assert-OpOriginals($Item) {
    foreach ($hash in $Item.originals) {
        if ($Item.status -eq 'reversed' -and $hash -in $Item.retiring -and
            ![IO.File]::Exists("$vault\$hash.bin")) { continue }
        Assert-OpBlob "$vault\$hash.bin" $hash
    }
}

function Assert-OpHome($Language, $homeFiles, $baseHash) {
    Assert-InstalledRecords
    Assert-Files $layout.Home $homeFiles -Installed
    Assert-BaseTree $layout.Base
    if ($Personal) { Assert-Files $layout.Store $storeFiles -Installed }
}

function Get-OpOldBase($Language) {
    $homeFiles = [ordered]@{}
    Get-BaseFiles
    $baseHash = Get-BaseHash
    Assert-OpHome $Language $homeFiles $baseHash
    $binding = Get-OcmiBinding $layout.Home
    if ($binding.Machine.projects.Count -or $binding.Settings.personal -cne 'unset' -or
        $binding.Settings.toolData -ceq 'disabled') { throw 'Language changes require a fresh, unconnected home.' }
    return $binding.Settings.homeId
}

function Set-OpPayload($HomeId) {
    New-BaseRecords $HomeId (Get-OpId 'store') (Get-OpId 'revision')
    if ($FromLanguage) {
        # Never regenerate local registries or coordinator work on a language switch.
        foreach ($name in 'config/coordinator/STATE.md','config/machine.json','addons/index.json') {
            $homeFiles.Remove($name)
        }
    }
    foreach ($page in 'AGENTS.md','README.md','base/COORDINATOR.md','base/skills/README.md') {
        $dir = [IO.Path]::GetDirectoryName("$($layout.Home)\$page")
        foreach ($link in [regex]::Matches($encoding.GetString($homeFiles[$page]),'\]\((?!https?://|#)([^)#]+)(?:#[^)]*)?\)')) {
            $path = [IO.Path]::GetFullPath([IO.Path]::Combine($dir,$link.Groups[1].Value))
            $relative = [IO.Path]::GetRelativePath($layout.Home,$path).Replace('\','/')
            if (!(Test-WithinPath $path $layout.Home) -or
                (!$homeFiles.Contains($relative) -and !($FromLanguage -and [IO.File]::Exists((Assert-OcmiPath $path))))) {
                throw "Broken link in $page."
            }
        }
    }
}

function Get-OpDirectory($Path) {
    $dir = Assert-OcmiPath $Path
    $info = [IO.DirectoryInfo]::new($dir)
    if (!$info.Exists) { throw "Missing directory $dir." }
    return [ordered]@{ path=$dir; identity=[Ocmi.WindowsPathInspection]::InspectTarget($dir,$true,$true)
        rights=[IO.FileSystemAclExtensions]::GetAccessControl($info).GetSecurityDescriptorSddlForm('Access,Owner,Group') }
}

function New-OpPlan {
    if ($previous) {
        if ($previous.status -notin 'verified','reversed' -or $previous.holds.Count -or $previous.retiring.Count) {
            throw 'Resolve the previous operation or its holds first.'
        }
        Assert-OpOriginals $previous
    }
    if ($FromLanguage) {
        $homeId = Get-OpOldBase $FromLanguage
    } else {
        Assert-Vacant $layout.Home
        if ($Personal) { Assert-Vacant $layout.Store }
        $homeId = Get-OpId 'home'
    }
    Set-OpPayload $homeId
    $parents = [ordered]@{}
    $missing = [ordered]@{}
    $guards = [ordered]@{}
    if ($FromLanguage) {
        foreach ($name in 'config/machine.json','config/coordinator/STATE.md','addons/index.json') {
            $guards[$name] = Get-OpFile "$($layout.Home)\$name"
        }
    }
    $rows = foreach ($area in 'store','home') {
        $files = $payload[$area]
        [string[]]$names = @($files.Keys)
        [array]::Sort($names,[StringComparer]::Ordinal)
        foreach ($name in @($names.Where({$_ -cne 'AGENTS.md'})) + @($names.Where({$_ -ceq 'AGENTS.md'}))) {
            $path = Assert-OcmiPath "$($roots[$area])\$name"
            $parent = [IO.Path]::GetDirectoryName($path)
            while (![IO.Directory]::Exists($parent)) {
                $missing[$parent] = $true
                $parent = [IO.Path]::GetDirectoryName($parent)
            }
            if (!$parents.Contains($parent)) { $parents[$parent] = Get-OpDirectory $parent }
            $before = Get-OpFile $path -Writing
            if ($before.present -ne [bool]$FromLanguage) { throw "Unexpected original at $path." }
            $bytes = $files[$name]
            $hash = Get-ByteHash $bytes
            if ($hash -ceq $before.sha256) { $guards[$name]=$before; continue }
            $after = [ordered]@{present=$true; type='file'; bytes=$bytes.Length; sha256=$hash
                rights=if ($before.present) { $before.rights } else { 'inherit' }
                ticks=$stamp; attributes=32 }
            $source = if ($before.present) { "$($before.sha256).bin" } else { 'absent' }
            if ($before.present -and [IO.File]::Exists("$vault\$source")) {
                Assert-OpBlob "$vault\$source" $before.sha256
            }
            [ordered]@{area=$area; path=$name; owner=$area; before=$before; after=$after; restore=$source}
        }
    }
    if ($Personal -and !$FromLanguage) {
        foreach ($name in $sections.Values) {
            $missing[(Assert-OcmiPath "$($layout.Store)\$name")] = $true
        }
    }
    $parent = $vault
    while (![IO.Directory]::Exists($parent)) { $parent = [IO.Path]::GetDirectoryName($parent) }
    $parents[$parent] = Get-OpDirectory $parent
    $prior = if ($previous) { $previous.operationId }
    return [ordered]@{ operationId=$OperationId; owner=$owner; roots=$roots; release=$identity
        homeId=$homeId; language=$Language; from=$FromLanguage; previous=$prior; rows=@($rows)
        guards=$guards; parents=@($parents.Values); create=@($missing.Keys); check='SHA256 + Verify'
        downtime='exclusive through verification'; inheritance='unchanged'; exceptions=@() }
}

function New-OpJournal {
    $originals = @($plan.rows | Where-Object { $_.before.present } |
        ForEach-Object { $_.before.sha256 } | Sort-Object -Unique)
    $steps = for ($i=0; $i -lt $plan.rows.Count; $i++) {
        $row = $plan.rows[$i]
        [ordered]@{number=$i; component=$row.area; path=$row.path; intent='apply'
            old=$row.before.sha256; new=$row.after.sha256; read=$null; status='pending'}
    }
    return [ordered]@{kind='operation'; schemaVersion=1; operationId=$OperationId; planHash=$PlanHash
        owner=$owner; roots=$roots; before='plan.rows[].before'; after='plan.rows[].after'
        originals=$originals; steps=@($steps); holds=@(); plan=$plan; status='preparing'
        directories=@(); retiring=@()}
}

function Get-OpSpace {
    $size = $encoding.GetByteCount((ConvertTo-Json $record -Compress -Depth 20))
    $journalBudget = 2 * $size + 16384
    $seen = @{}
    $costs = @(
        foreach ($dir in @($vault,$layout.Home,$layout.Store) | Where-Object { $_ }) {
            @{path=$dir; category='reserve'; phase='all'; bytes=65536}
        }
        foreach ($dir in $plan.create) { @{path=$dir; category='directory'; phase='all'; bytes=4096} }
        foreach ($copy in 1,2) { @{path=$vault; category='journal'; phase='all'; bytes=$journalBudget} }
        foreach ($row in $plan.rows) {
            $root = $roots[$row.area]
            @{path=$root; category='stage'; phase='apply'; bytes=$row.after.bytes}
            @{path=$vault; category='late'; phase='undo'; bytes=$row.after.bytes}
            if ($row.before.present) {
                @{path=$root; category='restore'; phase='undo'; bytes=$row.before.bytes}
                if (!$seen[$row.restore] -and ![IO.File]::Exists("$vault\$($row.restore)")) {
                    @{path=$vault; category='original'; phase='all'; bytes=$row.before.bytes}
                    $seen[$row.restore]=$true
                }
            }
        }
        foreach ($edit in $late) {
            @{path=$vault; category='edit'; phase='undo'; bytes=$edit.state.bytes}
        }
    )
    Get-OcmiSpace -Costs $costs
}

function Get-OpPath($Row) {
    if ($Row.area -cnotin 'home','store' -or !(Test-RelativePath $Row.path) -or
        !$payload[$Row.area].Contains($Row.path)) { throw 'Unknown operation target.' }
    Assert-OcmiPath "$($roots[$Row.area])\$($Row.path)"
}

function Assert-OpGuards {
    foreach ($dir in @($plan.parents) + @($record.directories)) {
        if ($record.status -eq 'reversed' -and $dir.path -cin $plan.create -and ![IO.Directory]::Exists($dir.path)) {
            continue
        }
        $now = Get-OpDirectory $dir.path
        if ($now.identity -cne $dir.identity -or $now.rights -cne $dir.rights) { throw "Changed directory $($dir.path)." }
    }
    foreach ($name in $plan.guards.Keys) {
        if (!(Test-OpState (Get-OpFile "$($layout.Home)\$name") $plan.guards[$name])) {
            throw "Changed input $name."
        }
    }
}

function Assert-OpInventory {
    if (![IO.Directory]::Exists($layout.Base)) { return }
    $allowed=[ordered]@{}
    foreach ($name in $homeFiles.Keys) { $allowed[$name]=$null }
    foreach ($step in $record.steps) {
        if ($step.status -eq 'intent' -and $step.path.StartsWith('base/')) {
            $allowed["$($step.path).$OperationId.$($step.intent)"]=$null
        }
    }
    $homeFiles=$allowed
    Assert-BaseTree $layout.Base
}

function Get-OpLate {
    Assert-OpGuards
    Assert-OpInventory
    foreach ($step in $record.steps) {
        $row = $plan.rows[$step.number]
        $path = Get-OpPath $row
        $now = Get-OpFile $path -Writing
        if ($step.status -eq 'verified' -and $step.intent -eq 'apply' -and !$now.present) {
            throw "Later deletion at $path. Keep it deleted pending review."
        }
        if ($step.status -eq 'verified' -and $step.intent -eq 'apply' -and $row.after.rights -eq 'inherit' -and
            $step.read.rights -cne $now.rights) { throw "Permissions changed at $path." }
        if ($step.status -eq 'verified' -and $step.intent -eq 'rollback' -and !(Test-OpState $now $row.before)) {
            throw "New work after reversal at $path."
        }
        if ((Test-OpState $now $row.before) -or (Test-OpState $now $row.after)) { continue }
        if (!$now.present) { throw "Later deletion at $path. Keep it deleted pending review." }
        if ($Mode -ne 'Rollback' -or $record.status -notin 'verified','reversing') {
            throw "Unrecognized state at $path. Preserve both versions."
        }
        [ordered]@{path=$path; state=$now; copy="$OperationId-$($now.sha256).late"; owner=$owner
            reason='later edit'; review='owner reconciliation'; release='explicit owner decision'}
    }
}

function Save-OpLate {
    foreach ($edit in $late) {
        $file = Assert-OcmiPath "$vault\$($edit.copy)"
        if (![IO.File]::Exists($file)) {
            Write-OpFile $file ([IO.File]::ReadAllBytes((Assert-OcmiPath $edit.path)))
        }
        Assert-OpBlob $file $edit.state.sha256
    }
    if ($record.holds.Count) {
        foreach ($edit in $late) {
            $saved = $record.holds.Where({$_.path -ceq $edit.path})
            if ($saved.Count -ne 1 -or !(Test-OpState $edit.state $saved[0].state)) {
                throw 'Late edits changed again. Reconcile the saved copies before rollback.'
            }
        }
    }
    if (!$record.holds.Count) { $record.holds = $late; Save-OpJournal }
    $approval = Get-OpPlanHash $record.holds
    if ($ApproveLateHash -cne $approval) {
        throw "Later edits saved under $vault. Check $($late.copy -join ', ') before -ApproveLateHash $approval"
    }
}

function Save-OpCheckpoint {
    $null = [IO.Directory]::CreateDirectory((Assert-OcmiPath $vault))
    if (![IO.File]::Exists($journal)) { Save-OpJournal }
    foreach ($row in $plan.rows) {
        if (!$row.before.present) { continue }
        $copy = Assert-OcmiPath "$vault\$($row.restore)"
        if (![IO.File]::Exists($copy)) {
            $path = Get-OpPath $row
            if (!(Test-OpState (Get-OpFile $path -Writing) $row.before)) { throw "Original changed at $path." }
            Write-OpFile $copy ([IO.File]::ReadAllBytes($path))
        }
    }
    Assert-OpOriginals $record
    $record.status = 'ready'
    Save-OpJournal
}

function Set-OpStage($Row,$Expected,$Path,$Undo) {
    if ($Undo) {
        $copy = Assert-OcmiPath "$vault\$($Row.restore)"
        Assert-OpBlob $copy $Expected.sha256
        $bytes = [IO.File]::ReadAllBytes($copy)
    } else { $bytes = $payload[$Row.area][$Row.path] }
    if (![IO.File]::Exists($Path)) { Write-OpFile $Path $bytes }
    Assert-OpBlob $Path $Expected.sha256
    [IO.File]::SetLastWriteTimeUtc($Path,[datetime]::new($Expected.ticks,[DateTimeKind]::Utc))
    [IO.File]::SetAttributes($Path,$Expected.attributes)
    if (!(Test-OpState (Get-OpFile $Path) $Expected)) {
        throw "Staged metadata differs. Preserve the target and inspect $Path."
    }
}

function Invoke-OpSwitch($Index,$Undo) {
    $row = $plan.rows[$Index]
    $step = $record.steps[$Index]
    $path = Get-OpPath $row
    $target = if ($Undo) { $row.before } else { $row.after }
    $source = if ($Undo) { $row.after } else { $row.before }
    $action = if ($Undo) { 'rollback' } else { 'apply' }
    $current = Get-OpFile $path -Writing
    $stage = Assert-OcmiPath "$path.$OperationId.$action"
    if (!(Test-OpState $current $target)) {
        $approved = $Undo -and $record.holds.Where({ $_.path -ceq $path -and (Test-OpState $current $_.state) }).Count
        if (!$approved -and !(Test-OpState $current $source)) { throw "Concurrent change at $path." }
        $step.intent=$action
        $step.status='intent'
        Save-OpJournal
        if ($target.present) {
            $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            Set-OpStage $row $target $stage $Undo
        }
        if (!(Test-OpState (Get-OpFile $path -Writing) $current)) { throw "Changed before switch at $path." }
        if (!$target.present) { [IO.File]::Delete($path) }
        # Same-directory rename retains the verified descriptor. ReplaceFile
        # can rewrite DACL control flags even for otherwise identical files.
        else { [IO.File]::Move($stage,$path,[bool]$current.present) }
        $current = Get-OpFile $path
        if (!(Test-OpState $current $target)) { throw "Readback failed at $path." }
    }
    if ($Undo) {
        $unused = Assert-OcmiPath "$path.$OperationId.apply"
        if ([IO.File]::Exists($unused)) {
            Assert-OpBlob $unused $row.after.sha256
            [IO.File]::Delete($unused)
        }
    }
    if ($step.intent -ne $action -or $step.status -ne 'verified') {
        $step.intent=$action
        $step.status='verified'
        $step.read=$current
        Save-OpJournal
    }
}

function Assert-OpResult($Undo) {
    Assert-OpGuards
    foreach ($row in $plan.rows) {
        $expected = if ($Undo) { $row.before } else { $row.after }
        if (!(Test-OpState (Get-OpFile (Get-OpPath $row)) $expected)) { throw "Result mismatch at $($row.path)." }
    }
    if (!$Undo) { Assert-OpHome $Language $homeFiles $baseHash }
    elseif ($FromLanguage) {
        if ((Get-OpOldBase $FromLanguage) -cne $plan.homeId) { throw 'Restored home ID differs.' }
    }
}

function Invoke-OpChanges($Undo) {
    $done = if ($Undo) { 'reversed' } else { 'verified' }
    if ($record.status -ne $done) {
        $record.status = if ($Undo) { 'reversing' } else { 'applying' }
        Save-OpJournal
        if (!$Undo) {
            foreach ($dir in ($plan.create | Sort-Object Length)) {
                if ($dir -cin $record.directories.path) { continue }
                if ((Get-PathKind $dir) -ne 'missing') { throw "Unowned directory $dir." }
                $null = [IO.Directory]::CreateDirectory((Assert-OcmiPath $dir))
                $record.directories += Get-OpDirectory $dir
            }
            if ($record.directories.Count) { Save-OpJournal }
        }
        if ($Undo -and ![IO.Directory]::Exists($layout.Home)) {
            Assert-OpResult $true
            $record.status='reversed'
            Save-OpJournal
            return
        }
        if (![IO.File]::Exists($marker)) { Write-OpFile $marker $encoding.GetBytes($OperationId) }
        Assert-OpBlob $marker (Get-OpDigest $OperationId)
        $order = 0..($plan.rows.Count-1)
        if ($Undo) {
            # Return dependencies first and publish each restored entry last.
            $order = foreach ($area in 'home','store') {
                foreach ($entry in $false,$true) {
                    foreach ($i in ($plan.rows.Count-1)..0) {
                        $row = $plan.rows[$i]
                        if ($row.area -eq $area -and ($row.path -ceq 'AGENTS.md') -eq $entry) { $i }
                    }
                }
            }
        }
        foreach ($index in $order) { Invoke-OpSwitch $index $Undo }
    }
    Assert-OpResult $Undo
    if ($record.status -ne $done) { $record.status=$done; Save-OpJournal }
    if ([IO.File]::Exists($marker)) {
        Assert-OpBlob $marker (Get-OpDigest $OperationId)
        [IO.File]::Delete($marker)
    }
    if ($Undo) {
        foreach ($dir in ($record.directories | Sort-Object { $_.path.Length } -Descending)) {
            $path = Assert-OcmiPath $dir.path
            if ([IO.Directory]::Exists($path) -and (Get-OpDirectory $path).identity -ceq $dir.identity -and
                ![IO.Directory]::GetFileSystemEntries($path).Length) {
                [IO.Directory]::Delete($path,$false)
            }
        }
    }
}

function Remove-OpPrevious {
    $cancelled = $record.status -eq 'reversed'
    if (!$cancelled -and $record.status -ne 'verified') { throw 'The replacement is not verified.' }
    if ($record.holds.Count -or [IO.File]::Exists($marker)) { throw 'Resolve holds or finish recovery first.' }
    Assert-OpResult $cancelled
    if ($cancelled -and !$previous) { throw 'Keep the only remaining point.' }
    if ($previous) {
        if ($previous.operationId -cne $plan.previous -or $previous.holds.Count) { throw 'Unresolved previous point.' }
        Assert-OpOriginals $previous
        if ($cancelled) {
            # A reversed candidate never takes the previous point's place.
            $record.retiring = @($record.originals.Where({$_ -notin $previous.originals}))
        } else {
            $record.retiring = @($previous.originals.Where({$_ -notin $record.originals}))
        }
        Save-OpJournal
        if (!$cancelled) { [IO.File]::Delete((Assert-OcmiPath "$vault\$($previous.operationId).json")) }
    }
    if (!$cancelled -and !$record.retiring.Count) { return }
    foreach ($hash in $record.retiring) {
        $path = Assert-OcmiPath "$vault\$hash.bin"
        if (![IO.File]::Exists($path)) { continue }
        Assert-OpBlob $path $hash
        [IO.File]::Delete($path)
    }
    if ($cancelled) {
        [IO.File]::Delete((Assert-OcmiPath $journal))
        return
    }
    $record.retiring=@()
    Save-OpJournal
}

function Invoke-OpLocked {
    $history = @(Get-OpHistory)
    $active = @($history.Where({$_.operationId -ceq $OperationId}))
    $other = @($history.Where({$_.operationId -cne $OperationId}))
    if ($other.Count -gt 1) { throw 'Retire the previous recovery point before a third operation.' }
    $previous = $other[0]
    $late = @()
    if ($Mode -in 'Preview','Apply') {
        if ($active.Count) { throw 'Operation ID in use. Resume with the approved plan.' }
        if ((Get-PathKind $marker) -ne 'missing') { throw 'Pending managed operation.' }
        $plan = New-OpPlan
        $digest = Get-OpPlanHash $plan
        if ($Mode -eq 'Preview') { $PlanHash=$digest }
        if ($PlanHash -cne $digest) { throw 'Approved plan differs. Preview again.' }
        $record = New-OpJournal
    } else {
        if (!$active.Count) { throw 'Missing operation journal.' }
        $record=$active[0]
        if ($record.retiring.Count -and $Mode -ne 'Retire') { throw 'Finish retirement first.' }
        $plan=$record.plan
        if ($record.planHash -cne $PlanHash -or $plan.language -cne $Language -or
            $plan.from -cne $FromLanguage -or (Get-OpPlanHash $plan.roots) -cne (Get-OpPlanHash $roots) -or
            ($previous -and $plan.previous -cne $previous.operationId)) { throw 'Operation selection or approval differs.' }
        Assert-OcmiIdentity $plan.release $identity
        Set-OpPayload $plan.homeId
        if ($Mode -eq 'Resume' -and $record.status -in 'reversed','reversing') { throw 'Continue rollback instead.' }
        if ($record.status -ne 'preparing') { Assert-OpOriginals $record }
        if ([IO.File]::Exists($marker)) { Assert-OpBlob $marker (Get-OpDigest $OperationId) }
    }
    $late = @(Get-OpLate)
    $space = @(Get-OpSpace)
    if ($Mode -eq 'Preview') {
        $reused = @($record.originals.Where({[IO.File]::Exists("$vault\$_.bin")}))
        return [ordered]@{status='preview'; operationId=$OperationId; planHash=$PlanHash; plan=$plan
            reused=$reused; space=$space; journal=$journal}
    }
    foreach ($hold in $record.holds) { Assert-OpBlob "$vault\$($hold.copy)" $hold.state.sha256 }
    if ($late.Count) { Save-OpLate }
    if ($Mode -eq 'Retire') {
        Remove-OpPrevious
        if ($record.status -eq 'reversed') {
            return [ordered]@{status='retired'; operationId=$OperationId; retained=$previous.operationId}
        }
    }
    else {
        if ($record.status -eq 'preparing') { Save-OpCheckpoint }
        Invoke-OpChanges ($Mode -eq 'Rollback')
    }
    return [ordered]@{status=$record.status; operationId=$OperationId; planHash=$PlanHash
        journal=$journal; holds=$record.holds; previous=if ($previous -and $Mode -ne 'Retire') {$previous.operationId}}
}

function Invoke-OcmiOperation {
    if ($FromLanguage) {
        $FromLanguage=$FromLanguage.ToLowerInvariant()
        if ($FromLanguage -eq $Language -or $Personal) { throw 'Select a different language on a home without a store.' }
    }
    if (!$RecoveryPath) { $RecoveryPath=$layout.Backup }
    if (!$RecoveryPath) { throw 'Select a separate recovery path.' }
    $selection = Resolve-OcmiLayout -HomePath $layout.Home -SourcePath $Delivery -Personal:$Personal -StorePath $layout.Store `
        -ToolDataPath $layout.ToolData -BackupRoot $RecoveryPath
    $key = Get-OpDigest (Get-OcmiPathInfo $layout.Home).Identity.ToUpperInvariant()
    $vault = Assert-OcmiPath "$($selection.Backup)\home-$key"
    $roots = [ordered]@{home=$layout.Home; store=$layout.Store; recovery=$vault; backup=$layout.Backup; tool=$layout.ToolData}
    $payload = @{home=$homeFiles; store=$storeFiles}
    $stamp = (Get-ArchiveEntry 'VERSION.md').LastWriteTime.UtcTicks
    $owner = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    if ($Mode -eq 'Preview') { $OperationId=[guid]::NewGuid().ToString() }
    else {
        Assert-OcmiId $OperationId
        if ($PlanHash -cnotmatch '\A[0-9a-f]{64}\z') { throw 'Supply the independently approved plan hash.' }
    }
    $journal = Assert-OcmiPath "$vault\$OperationId.json"
    $marker = Assert-OcmiPath "$($layout.Home)\.ocmi-operation"
    if ($Mode -eq 'Preview') { return Invoke-OpLocked }
    $locks = [Collections.Generic.List[Threading.Mutex]]::new()
    try {
        foreach ($root in @($layout.Home,$layout.Store) | Where-Object { $_ } | Sort-Object) {
            $id = Get-OpDigest (Get-OcmiPathInfo $root).Identity.ToUpperInvariant()
            $mutex = [Threading.Mutex]::new($false,"Global\OCMI-$id")
            try { $acquired=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired=$true }
            if (!$acquired) { $mutex.Dispose(); throw 'Another operation owns the destination.' }
            $locks.Add($mutex)
        }
        Invoke-OpLocked
    } finally {
        foreach ($mutex in $locks) { $mutex.ReleaseMutex(); $mutex.Dispose() }
    }
}
