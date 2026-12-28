
# Version 1 records. Never let the JSON reader silently collapse duplicate fields.
function Convert-OcmiElement($Node) {
    switch ($Node.ValueKind.ToString()) {
        Object {
            $map = [ordered]@{}
            foreach ($property in $Node.EnumerateObject()) {
                if ($map.Contains($property.Name)) { throw 'Duplicate JSON field.' }
                $map[$property.Name] = Convert-OcmiElement $property.Value
            }
            return $map
        }
        Array {
            $items = foreach ($element in $Node.EnumerateArray()) { Convert-OcmiElement $element }
            return ,@($items)
        }
        Number { return $Node.GetInt64() }
        String { return $Node.GetString() }
        True { return $true }
        False { return $false }
        Null { return $null }
        default { throw 'Unsupported JSON value.' }
    }
}

function Read-OcmiJson([byte[]]$Bytes) {
    $json = [Text.UTF8Encoding]::new($false, $true).GetString($Bytes)
    $doc = [Text.Json.JsonDocument]::Parse($json)
    try { return Convert-OcmiElement $doc.RootElement } finally { $doc.Dispose() }
}

function Assert-OcmiFields($Record, [string]$Fields) {
    $names = $Fields.Split(' ')
    if ($Record -isnot [Collections.IDictionary] -or $Record.psbase.Count -ne $names.Count) {
        throw "Expected fields $Fields."
    }
    foreach ($name in $names) {
        if ($name -cnotin $Record.psbase.Keys) { throw "Missing field $name." }
    }
}

function Read-OcmiRecord($Path, $Kind, $Fields) {
    $file = Assert-OcmiPath -Path $Path
    $record = Read-OcmiJson ([IO.File]::ReadAllBytes($file))
    Assert-OcmiFields $record "kind schemaVersion $Fields"
    if ($record.kind -isnot [string] -or $record.kind -cne $Kind -or
        $record.schemaVersion -isnot [long] -or $record.schemaVersion -ne 1) {
        throw "Incompatible $Kind record."
    }
    return $record
}

function Assert-OcmiId($Value) {
    if ($Value -isnot [string] -or $Value -eq [guid]::Empty.ToString() -or
        $Value -notmatch '\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z') { throw 'Invalid UUID.' }
}

function Assert-OcmiIdentity($Release, $Expected) {
    Assert-OcmiFields $Release 'version tag sourceCommit sha256'
    foreach ($key in $Release.Keys) {
        if ($Release[$key] -isnot [string] -or $Release[$key] -cne $Expected[$key]) {
            throw "Release mismatch in $key."
        }
    }
}

function Get-OcmiBinding([string]$HomePath, [string]$ProjectPath, [switch]$ResumingMerge, $Origin) {
    $root = Assert-OcmiPath -Path $HomePath
    if (!$ResumingMerge -and [IO.File]::Exists((Assert-OcmiPath "$root\config\reconcile.json"))) {
        throw 'Resume the pending personal reconciliation.'
    }
    $settings = Read-OcmiRecord "$root\config\home.json" home 'homeId language release baseHash personal toolData'
    $machine = Read-OcmiRecord "$root\config\machine.json" machine 'homeId homePath store toolDataPath backupRoot projects queues'
    Assert-OcmiId $settings.homeId
    Assert-OcmiId $machine.homeId
    $release = $settings.release
    Assert-OcmiIdentity $release $release
    if ($Origin) { Assert-OcmiIdentity $release $Origin }
    if ($settings.homeId -cne $machine.homeId -or $machine.homePath -isnot [string] -or
        !$machine.homePath.Equals($root, 'OrdinalIgnoreCase') -or $settings.language -isnot [string] -or
        $settings.language -cnotin 'en','ru' -or $settings.baseHash -isnot [string] -or
        $settings.baseHash -cnotmatch '\A[0-9a-f]{64}\z' -or
        (!$Origin -and ($release.version -cne '0.2.3' -or $release.tag -cne 'v0.2.3')) -or
        $release.sha256 -cnotmatch '\A[0-9a-f]{64}\z' -or $release.sourceCommit -cnotmatch '\A[0-9a-f]{40}\z') {
        throw 'Wrong home, language or release.'
    }
    # A machine record is not authority to probe a store, tool or backup volume.
    $layout = Resolve-OcmiLayout -HomePath $root -ProjectPath $ProjectPath
    foreach ($choice in 'personal','toolData') {
        if ($settings[$choice] -isnot [string] -or $settings[$choice] -cnotin 'enabled','disabled','unset') {
            throw 'Unknown feature choice.'
        }
    }
    if ($settings.personal -ceq 'enabled' -or ($settings.personal -ceq 'disabled' -and $null -ne $machine.store)) {
        Assert-OcmiFields $machine.store 'storeId path'
        Assert-OcmiId $machine.store.storeId
        if ($machine.store.path -isnot [string] -or !$machine.store.path) { throw 'Missing store path.' }
        $boundStore = ConvertTo-OcmiLocalPath $machine.store.path
        if ($settings.personal -ceq 'enabled') { $layout.Store = $boundStore }
    } elseif ($null -ne $machine.store) { throw 'Unexpected store binding.' }
    if ($settings.toolData -ceq 'enabled') {
        if ($machine.toolDataPath -isnot [string] -or !$machine.toolDataPath) { throw 'Missing ToolData path.' }
        $layout.ToolData = ConvertTo-OcmiLocalPath $machine.toolDataPath
    } elseif ($null -ne $machine.toolDataPath) { throw 'Unexpected ToolData binding.' }
    if ($null -ne $machine.backupRoot) {
        if ($machine.backupRoot -isnot [string] -or !$machine.backupRoot) { throw 'Invalid backup root.' }
        $layout.Backup = ConvertTo-OcmiLocalPath $machine.backupRoot
    }
    Assert-OcmiRegistry $machine $layout
    $project = $null
    $shared = $null
    if ($ProjectPath) {
        foreach ($location in $layout.Home, $layout.Project) {
            $marker = Assert-OcmiPath "$location\.ocmi-operation"
            if ([IO.File]::Exists($marker) -or [IO.Directory]::Exists($marker)) { throw 'Pending managed operation.' }
        }
        $row = $machine.projects | Where-Object { $_.path.Equals($layout.Project, 'OrdinalIgnoreCase') }
        if (!$row) { throw 'Project is not bound to this home.' }
        $project = Read-OcmiConnectedProject $layout.Project $row.projectId $settings
        if ($project.plan -isnot [string]) {
            $queue = $machine.queues | Where-Object { $_.queueId -ceq $project.plan.queueId }
            if (!$queue) { throw 'Shared queue is not bound to this home.' }
            $shared = $queue.path
            if ($shared.Normalize().StartsWith($layout.Project.Normalize() + '\','OrdinalIgnoreCase')) {
                throw 'Shared queue must be outside the project.'
            }
        }
    }
    foreach ($item in 'AGENTS.md','base\VERSION.md') {
        $file = Assert-OcmiPath -Path "$root\$item"
        if (![IO.File]::Exists($file)) { throw "Missing $item." }
    }
    return [pscustomobject]@{
        Layout = $layout; Settings = $settings; Machine = $machine
        Project = $project; SharedContinuation = $shared
    }
}

function Assert-OcmiRegistry($Machine, $Layout) {
    if ($machine.projects -isnot [array] -or $machine.queues -isnot [array]) {
        throw 'Unsupported registry format.'
    }
    $ids = @{}
    $locations = @{}
    $reserved = @($layout.Home, $machine.store.path, $layout.ToolData, $layout.Backup) | Where-Object { $_ }
    foreach ($row in $machine.projects) {
        Assert-OcmiFields $row 'projectId path overview'
        Assert-OcmiId $row.projectId
        if ($row.overview -isnot [bool] -or $row.path -isnot [string] -or
            (ConvertTo-OcmiLocalPath $row.path) -cne $row.path -or $ids.Contains($row.projectId) -or
            $locations.Contains($row.path.Normalize())) {
            throw 'Invalid or ambiguous project binding.'
        }
        foreach ($other in $reserved) {
            $candidate = $row.path.Normalize() + '\'
            $boundary = $other.Normalize() + '\'
            if ($candidate.StartsWith($boundary, 'OrdinalIgnoreCase') -or
                $boundary.StartsWith($candidate, 'OrdinalIgnoreCase')) { throw 'Project overlaps a reserved root.' }
        }
        $ids[$row.projectId] = $row.path
        $locations[$row.path.Normalize()] = $row.projectId
    }
    foreach ($row in $machine.queues) {
        Assert-OcmiFields $row 'queueId path'
        Assert-OcmiId $row.queueId
        if ($row.path -isnot [string] -or (ConvertTo-OcmiLocalPath $row.path) -cne $row.path -or
            [IO.Path]::GetFileName($row.path) -cne 'PLAN.md' -or $ids.Contains($row.queueId) -or
            $locations.Contains($row.path.Normalize())) { throw 'Invalid or ambiguous queue binding.' }
        $ids[$row.queueId] = $row.path
        $locations[$row.path.Normalize()] = $row.queueId
    }
}

function Read-OcmiConnectedProject($Path, $Id, $Settings, [switch]$AllowOriginal) {
    $entry = Assert-OcmiPath "$Path\AGENTS.md"
    if (![IO.File]::Exists($entry)) { throw 'Missing project entry.' }
    $project = Read-OcmiRecord "$Path\.ocmi\project.json" project 'projectId language mode release plan exceptions'
    Assert-OcmiId $project.projectId
    # Only a portable project may carry a verified receipt from a supported older build.
    # Working projects and home files continue to require the exact selected build.
    if ($AllowOriginal -and $project.release.tag -ceq 'v0.2.0' -and $Settings.release.tag -cin '0.2.0','v0.2.1','v0.2.2','v0.2.3','v0.2.0-r2') {
        Assert-OcmiIdentity $project.release @{
            version='0.2.0'; tag='v0.2.0'
            sourceCommit='ec8a7e2a33bf3a25b172de03b9234152afe37803'
            sha256='b5f29e16af729bc339ede4371fe49acde0be80a1440171e77d0bb284012e3c44'
        }
    } elseif ($AllowOriginal -and $project.release.tag -ceq 'v0.2.0-r2' -and $Settings.release.tag -cin '0.2.0','v0.2.1','v0.2.2','v0.2.3','v0.2.0-r2') {
        Assert-OcmiIdentity $project.release @{
            version='0.2.0'; tag='v0.2.0-r2'
            sourceCommit='8bed337ac0f33fe8db4e30389be12a88890646fb'
            sha256='c1658c0041e703caf0642f8071ebeea785312d225ff36f2fca7c06bfd996f096'
        }
    } elseif ($AllowOriginal -and $project.release.tag -ceq '0.2.0' -and $Settings.release.tag -cin 'v0.2.1','v0.2.2','v0.2.3') {
        Assert-OcmiIdentity $project.release @{
            version='0.2.0'; tag='0.2.0'
            sourceCommit='15e4c5a4248a11e6c7ec1d4230cf9680dd39dcd8'
            sha256='bf0fa79efa38e5e3aee658e9a765580005619facbb6478b4c794023fdd446890'
        }
    } elseif ($AllowOriginal -and $project.release.tag -ceq 'v0.2.1' -and $Settings.release.tag -cin 'v0.2.2','v0.2.3') {
        Assert-OcmiIdentity $project.release @{
            version='0.2.1'; tag='v0.2.1'
            sourceCommit='7a9efd0fc32793d677125533132d9af888e874b7'
            sha256='c14d4b427f6fb6f32351ff5ef2ba12593b6ab3a851017ccafd493324d1f07fdb'
        }
    } elseif ($AllowOriginal -and $project.release.tag -ceq 'v0.2.2' -and $Settings.release.tag -ceq 'v0.2.3') {
        # Only the exact published origin can travel with a portable item.
        Assert-OcmiIdentity $project.release @{
            version='0.2.2'; tag='v0.2.2'
            sourceCommit='674456952f8ab8d54ff9d9e8a107e4071f59d5bf'
            sha256='ba87358e5bbbfe4ee6bc8f227c791fedf29b829584940d307ba3962299a49fe1'
        }
    } else { Assert-OcmiIdentity $project.release $Settings.release }
    if ($project.projectId -cne $Id -or $project.mode -isnot [string] -or $project.mode -cne 'connected' -or
        $project.language -isnot [string] -or $project.language -cne $Settings.language -or
        $project.exceptions -isnot [array]) { throw 'Unsupported project binding.' }
    Assert-OcmiExceptions $project.exceptions
    if ($project.plan -is [string]) {
        if ($project.plan -cne '.ocmi/memory/PLAN.md') { throw 'Unsupported local plan.' }
    } else {
        Assert-OcmiFields $project.plan 'queueId'
        Assert-OcmiId $project.plan.queueId
    }
    return $project
}

function Assert-OcmiExceptions($Exceptions) {
    if ($Exceptions -isnot [array]) { throw 'Invalid exceptions.' }
    $seen = @{}
    foreach ($item in $Exceptions) {
        Assert-OcmiFields $item 'id mode generation'
        if ($item.id -isnot [string] -or $item.id -cnotmatch '\A[a-z][a-z0-9]*(?:-[a-z0-9]+)*\z' -or
            $seen.ContainsKey($item.id) -or $item.mode -isnot [string] -or
            $item.mode -cnotin 'declined','disabled','pinned') { throw 'Invalid project exception.' }
        if ($item.mode -eq 'pinned') {
            if ($item.generation -isnot [string] -or $item.generation -cnotmatch '\A[0-9a-f]{64}\z') { throw 'Invalid pin.' }
        } elseif ($null -ne $item.generation) { throw 'Unexpected pin.' }
        $seen[$item.id] = $true
    }
}

function Assert-OcmiLibraryIndex($Index,$HomeId) {
    if ($Index.homeId -cne $HomeId -or $Index.entries -isnot [array]) { throw 'Invalid library owner or entries.' }
    $ids = @{}
    foreach ($item in $Index.entries) {
        Assert-OcmiFields $item 'id disabled defaults generations'
        if ($item.id -isnot [string] -or $item.id -cnotmatch '\A[a-z][a-z0-9]*(?:-[a-z0-9]+)*\z' -or
            $ids.ContainsKey($item.id) -or $item.disabled -isnot [bool] -or
            $item.generations -isnot [array] -or !$item.generations.Count) { throw 'Invalid library entry.' }
        $ids[$item.id] = $true
        Assert-OcmiFields $item.defaults 'en ru'
        $versions = @{}
        $keys = @{}
        foreach ($g in $item.generations) {
            Assert-OcmiFields $g 'generation version language summary recordHash'
            if ($g.recordHash -isnot [string] -or $g.recordHash -cnotmatch '\A[0-9a-f]{64}\z' -or
                $g.generation -isnot [string] -or $g.generation -cnotmatch '\A[0-9a-f]{64}\z' -or
                $g.version -isnot [string] -or $g.version -cnotmatch '\A[0-9]+\.[0-9]+\.[0-9]+\z' -or
                $g.language -isnot [string] -or $g.language -cnotin 'en','ru' -or $g.summary -isnot [string] -or
                $keys.ContainsKey($g.generation) -or $versions.ContainsKey("$($g.language)/$($g.version)")) {
                throw 'Invalid or duplicate generation.'
            }
            $keys[$g.generation] = $g.language
            $versions["$($g.language)/$($g.version)"] = $true
        }
        foreach ($lang in 'en','ru') {
            $key = $item.defaults[$lang]
            if ($null -ne $key -and ($key -isnot [string] -or $key -cnotmatch '\A[0-9a-f]{64}\z' -or
                $keys[$key] -cne $lang)) { throw 'Invalid default generation.' }
        }
    }
}
