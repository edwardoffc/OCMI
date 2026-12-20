#Requires -Version 7.0
# Validated local paths only. Callers select and lock the device before writing.
function Write-OcmiRecord($Path,$Record,[switch]$Create) {
    $dest=Assert-OcmiPath $Path
    $stage=Assert-OcmiPath "$dest.$([guid]::NewGuid()).new"
    $json=ConvertTo-Json -InputObject $Record -Depth 32
    $stream=[IO.File]::Open($stage,'CreateNew','Write','None')
    try { $stream.Write([Text.Encoding]::UTF8.GetBytes($json)); $stream.Flush($true) } finally { $stream.Dispose() }
    [IO.File]::Move($stage,$dest,!$Create)
}

function Assert-OcmiWriter($Binding,[string]$Refreshing) {
    $state=Assert-OcmiPath "$($Binding.Layout.Config)\sync.json"
    if (![IO.File]::Exists($state)) { return }
    $permit=Read-OcmiRecord $state sync 'homeId storeId revision hash writer'
    if ($permit.homeId -cne $Binding.Settings.homeId -or $permit.storeId -cne $Binding.Machine.store.storeId -or
        $permit.writer -isnot [bool] -or !$permit.writer) { throw 'Wait for an explicit external handoff.' }
    foreach ($lib in 'OcmiAvailability','OcmiPortable','OcmiHandoff','OcmiFactPolicy') { . "$PSScriptRoot/$lib.ps1" }
    $path=$Binding.Machine.store.path
    Assert-OcmiLocalContent $path
    $check=Read-OcmiStore $path $permit.storeId
    if ($check.revision -cne $permit.revision) { throw 'Review the next external revision before continuing.' }
    if ($Refreshing) {
        Assert-OcmiId $Refreshing
        $entry=$check.items | Where-Object id -CEQ $Refreshing
        if (!$entry) { throw 'Missing selected item.' }
        $entry.files=@(Get-OcmiItemFiles "$path\$($entry.path)")
        $first=@(Get-OcmiPortableInventory $path $check)
        $second=@(Get-OcmiPortableInventory $path $check)
        if ((Get-OcmiTransferHash $first) -cne (Get-OcmiTransferHash $second)) { throw 'Content is still moving.' }
    } elseif ((Get-OcmiSnapshot $path $Binding $permit.storeId).hash -cne $permit.hash) {
        throw 'External data changed. Review again.'
    }
}

function Get-OcmiSections($Language) {
    if ($Language -ceq 'ru') {
        return [ordered]@{profile='Профиль'; topics='Темы'; projects='Проекты'; materials='Материалы'; tasks='Задачи'; archive='Архив'}
    }
    if ($Language -cne 'en') { throw 'Unsupported personal language.' }
    return [ordered]@{profile='Profile'; topics='Topics'; projects='Projects'; materials='Materials'; tasks='Tasks'; archive='Archive'}
}

function Assert-OcmiStore($Store) {
    Assert-OcmiFields $Store 'kind schemaVersion storeId language revision parents sections items deletions wishes references'
    Assert-OcmiId $Store.storeId
    Assert-OcmiId $Store.revision
    if ($Store.kind -cne 'store' -or $Store.schemaVersion -ne 1 -or $Store.language -isnot [string]) { throw 'Invalid personal format.' }
    $sections=Get-OcmiSections $Store.language
    Assert-OcmiFields $Store.sections 'profile topics projects materials tasks archive'
    foreach ($key in $sections.Keys) {
        if ($Store.sections[$key] -isnot [string] -or $Store.sections[$key] -cne $sections[$key]) { throw "Invalid store section $key." }
    }
    foreach ($key in 'parents','items','deletions','wishes','references') {
        if ($Store[$key] -isnot [array]) { throw "Expected array $key." }
    }
    $seen=@{}
    foreach ($parentId in $Store.parents) {
        Assert-OcmiId $parentId
        if ($parentId -eq $Store.revision -or $seen[$parentId]) { throw 'Invalid ancestry.' }
        $seen[$parentId]=$true
    }
    $seen=@{}
    foreach ($wish in $Store.wishes) {
        if ($wish -isnot [string] -or $wish -cnotmatch '\A[a-z][a-z0-9]*(?:-[a-z0-9]+)*\z' -or $seen[$wish]) {
            throw 'Invalid preferred package.'
        }
        $seen[$wish]=$true
    }
    foreach ($refId in $Store.references) {
        Assert-OcmiId $refId
        if ($seen[$refId]) { throw 'Duplicate project reference.' }
        $seen[$refId]=$true
    }
    $ids=@{}
    $paths=@{}
    $folders=@{topic=$sections.topics;project=$sections.projects;material=$sections.materials;task=$sections.tasks;profile=$sections.profile}
    foreach ($item in $Store.items) {
        Assert-OcmiFields $item 'id kind path revision files'
        Assert-OcmiId $item.id
        Assert-OcmiId $item.revision
        if ($item.kind -isnot [string] -or $item.kind -cnotin $folders.Keys -or
            $item.path -isnot [string] -or $item.path.Contains('\') -or $item.files -isnot [array] -or
            $ids[$item.id] -or $paths[$item.path.Normalize()]) { throw 'Duplicate or invalid item.' }
        $parts=$item.path.Split('/')
        if (($parts.Count -ne 2 -and !($parts.Count -eq 3 -and $parts[0] -ceq $sections.archive)) -or
            $parts[-2] -cne $folders[$item.kind] -or !$parts[-1] -or $parts[-1].StartsWith('.')) {
            throw 'Invalid item location.'
        }
        $null=ConvertTo-OcmiLocalPath "X:\$($item.path)"
        $ids[$item.id]=$true
        $paths[$item.path.Normalize()]=$true
        $files=@{}
        foreach ($f in $item.files) {
            Assert-OcmiFields $f 'path bytes sha256'
            if ($f.path -isnot [string] -or !$f.path -or $f.path.Contains('\') -or $f.path.EndsWith('/') -or
                $files[$f.path.Normalize()] -or $f.bytes -isnot [long] -or $f.bytes -lt 0 -or
                $f.sha256 -isnot [string] -or $f.sha256 -cnotmatch '\A[a-f0-9]{64}\z') { throw 'Invalid file inventory.' }
            $null=ConvertTo-OcmiLocalPath "X:\$($f.path)"
            $files[$f.path.Normalize()]=$true
        }
    }
    foreach ($delete in $Store.deletions) {
        Assert-OcmiFields $delete 'id revision'
        Assert-OcmiId $delete.id
        Assert-OcmiId $delete.revision
        if ($ids[$delete.id]) { throw 'Ambiguous deletion.' }
        $ids[$delete.id]=$true
    }
}

function Read-OcmiStore($Root,$ExpectedId) {
    $record=Read-OcmiRecord "$Root\.ocmi\store.json" store 'storeId language revision parents sections items deletions wishes references'
    Assert-OcmiStore $record
    if ($ExpectedId -and $record.storeId -cne $ExpectedId) { throw 'Wrong personal store.' }
    return $record
}

function Get-OcmiItemFiles($Directory) {
    $top=Assert-OcmiPath $Directory
    $todo=[Collections.Generic.Stack[string]]::new()
    $todo.Push($top)
    $files=[Collections.Generic.List[string]]::new()
    while ($todo.Count) {
        foreach ($name in [IO.Directory]::EnumerateFileSystemEntries($todo.Pop())) {
            $path=Assert-OcmiPath $name
            if ([IO.Directory]::Exists($path)) { $todo.Push($path) } else { $files.Add($path) }
        }
    }
    $files.Sort([StringComparer]::Ordinal)
    foreach ($path in $files) {
        $stream=[IO.File]::OpenRead($path)
        try {
            [ordered]@{path=$path.Substring($top.Length+1).Replace('\','/');bytes=$stream.Length
                sha256=(Get-FileHash -InputStream $stream).Hash.ToLowerInvariant()}
        } finally { $stream.Dispose() }
    }
}

function Save-OcmiStore($Root,$Store,[string[]]$ChangedId) {
    $path=Assert-OcmiPath "$Root\.ocmi\store.json"
    $prior=Read-OcmiStore $Root $Store.storeId
    if ($prior.revision -cne $Store.revision) { throw 'Concurrent personal revision. Reconcile changes.' }
    $newRevision=[guid]::NewGuid().ToString()
    foreach ($id in $ChangedId) {
        $item=$Store.items | Where-Object id -CEQ $id
        if (!$item) { throw 'Unknown changed item.' }
        $item.files=@(Get-OcmiItemFiles "$Root\$($item.path)")
        $item.revision=$newRevision
    }
    $Store.parents=@($Store.revision)
    $Store.revision=$newRevision
    Assert-OcmiStore $Store
    Write-OcmiRecord $path $Store
}
