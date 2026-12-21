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

function Assert-OcmiWriter($Binding,[string]$Refreshing,[switch]$ReviewFolder) {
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
    if ($ReviewFolder) { return }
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

. "$PSScriptRoot/OcmiFolder.ps1"

function Assert-OcmiStore($Store,[switch]$Original) {
    $keys='kind schemaVersion storeId language revision parents sections items deletions wishes references'
    if (!$Original) { $keys+=' loose folders' }
    Assert-OcmiFields $Store $keys
    Assert-OcmiId $Store.storeId
    Assert-OcmiId $Store.revision
    if ($Store.kind -isnot [string] -or $Store.kind -cne 'store' -or $Store.schemaVersion -isnot [int] -and $Store.schemaVersion -isnot [long] -or
        $Store.schemaVersion -ne $(if ($Original) {1} else {2}) -or $Store.language -isnot [string]) {
        throw 'Invalid personal format.'
    }
    $sections=Get-OcmiSections $Store.language -Original:$Original
    Assert-OcmiFields $Store.sections ($sections.Keys -join ' ')
    if (!$Original) {
        Assert-OcmiUserFiles $Store.loose
        if ($Store.folders -isnot [array]) { throw 'Missing folder inventory.' }
        $unique=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($name in $Store.folders) {
            Assert-OcmiRelativeName $name
            if ($name -match '^\.ocmi(/|$)' -or !$unique.Add($name.Normalize())) { throw 'Ambiguous directory.' }
        }
        foreach ($row in $Store.loose) {
            if ($row.path -match '^(\.ocmi(/|$)|AGENTS\.md$|README\.md$)' -or !$unique.Add($row.path.Normalize())) {
                throw 'Ambiguous ordinary file.'
            }
        }
    }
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
        Assert-OcmiRelativeName $item.path
        $parts=$item.path.Split('/')
        if ($item.kind -ceq 'profile' -and $item.path -cnotin "$($sections.profile)/personal","$($sections.profile)/common") {
            throw 'Restore the registered profile path before continuing.'
        }
        if ($parts[0] -ieq '.ocmi' -or $item.path -in $sections.Values -or
            ($Original -and (($parts.Count -ne 2 -and !($parts.Count -eq 3 -and $parts[0] -ceq $sections.archive)) -or
              $parts[-2] -cne $folders[$item.kind] -or $parts[-1].StartsWith('.')))) {
            throw 'Invalid item location.'
        }
        $ids[$item.id]=$true
        $paths[$item.path.Normalize()]=$true
        Assert-OcmiUserFiles $item.files
    }
    $null=Get-OcmiOwners $Store
    foreach ($delete in $Store.deletions) {
        Assert-OcmiFields $delete 'id revision'
        Assert-OcmiId $delete.id
        Assert-OcmiId $delete.revision
        if ($ids[$delete.id]) { throw 'Ambiguous deletion.' }
        $ids[$delete.id]=$true
    }
}

function Read-OcmiStore($Root,$ExpectedId,[switch]$Original,[switch]$Rebuild,[ref]$Missing) {
    $path=Assert-OcmiPath "$Root\.ocmi\store.json"
    $record=Read-OcmiJson ([IO.File]::ReadAllBytes($path))
    if ($record.schemaVersion -eq 1 -and !$Original) { throw 'Original store. Use Invoke-OcmiConvertStore to review and convert a separate copy.' }
    if ($Rebuild) {
        foreach ($key in 'folders','loose') {
            if (!$record.Contains($key)) { $record[$key]=@(); $Missing.Value=$true }
        }
        foreach ($item in $record.items) { if (!$item.Contains('files')) { $item.files=@(); $Missing.Value=$true } }
    }
    Assert-OcmiStore $record -Original:$Original
    if ($ExpectedId -and $record.storeId -cne $ExpectedId) { throw 'Wrong personal store.' }
    return $record
}

function Get-OcmiItemFiles($Directory) {
    foreach ($file in (Get-OcmiFolderTree $Directory -Item).files.psbase.Values) { $file }
}

function Save-OcmiStore($Root,$Store,[string[]]$ChangedId) {
    $path=Assert-OcmiPath "$Root\.ocmi\store.json"
    $prior=Read-OcmiStore $Root $Store.storeId
    if ($prior.revision -cne $Store.revision) { throw 'Concurrent personal revision. Reconcile changes.' }
    $newRevision=[guid]::NewGuid().ToString()
    $tree=Get-OcmiFolderTree $Root -MetadataOnly
    $Store.folders=$tree.folders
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
