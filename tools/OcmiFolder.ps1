#Requires -Version 7.0
# Inventory treats ordinary files as bytes. Only explicitly registered records
# have meaning. Paths in the on-disk format are ordinal, slash separated.
function Get-OcmiSections($Language,[switch]$Original) {
    if ($Language -cnotin 'en','ru') { throw 'Unsupported personal language.' }
    if (!$Original) {
        return [ordered]@{inbox='00_Inbox';profile='01_Profile';projects='10_Projects'
            topics='20_Topics';materials='30_Materials';tasks='40_Tasks';archive='90_Archive'}
    }
    if ($Language -ceq 'ru') {
        return [ordered]@{profile='Профиль';topics='Темы';projects='Проекты';materials='Материалы';tasks='Задачи';archive='Архив'}
    }
    return [ordered]@{profile='Profile';topics='Topics';projects='Projects';materials='Materials';tasks='Tasks';archive='Archive'}
}

function Assert-OcmiRelativeName($Path) {
    if ($Path -isnot [string] -or !$Path -or $Path.Contains('\') -or $Path.EndsWith('/')) { throw 'Invalid stored path.' }
    $null=ConvertTo-OcmiLocalPath "X:\$Path"
}

function Assert-OcmiUserFiles($Files) {
    if ($Files -isnot [array]) { throw 'Expected an inventory array.' }
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($f in $Files) {
        Assert-OcmiFields $f 'path bytes sha256'
        Assert-OcmiRelativeName $f.path
        if (!$seen.Add($f.path.Normalize()) -or $f.bytes -isnot [long] -or $f.bytes -lt 0 -or
            $f.sha256 -isnot [string] -or $f.sha256 -cnotmatch '\A[a-f0-9]{64}\z') {
            throw 'Invalid file inventory.'
        }
    }
}

function Get-OcmiFolderTree($Root,[switch]$MetadataOnly,[switch]$Item) {
    $top=Assert-OcmiPath $Root
    $paths=[Collections.Generic.SortedDictionary[string,object]]::new([StringComparer]::Ordinal)
    $dirs=[Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $pending=[Collections.Generic.Stack[string]]::new()
    $pending.Push($top)
    while ($pending.Count) {
        foreach ($entry in [IO.DirectoryInfo]::new($pending.Pop()).EnumerateFileSystemInfos()) {
            # Inspect each child before descending, opening or hydrating it.
            if ([int]$entry.Attributes -band 0x541540) { throw 'Offline, virtual, device or redirected entry. Review locally.' }
            $file=Assert-OcmiPath $entry.FullName
            $rel=$file.Substring($top.Length+1).Replace('\','/')
            if (!$seen.Add($rel.Normalize())) { throw 'Case or Unicode collision. Keep both originals.' }
            if (!$Item -and $rel -match '^\.ocmi(/|$)' -and $rel -cnotin '.ocmi','.ocmi/store.json') {
                throw 'Unexpected root control entry. Preserve and review it separately.'
            }
            if ($entry.Attributes -band [IO.FileAttributes]::Directory) {
                if ($Item -or $rel -cne '.ocmi') { $null=$dirs.Add($rel) }
                $pending.Push($file)
                continue
            }
            $length=$entry.Length
            $stamp=$entry.LastWriteTimeUtc.Ticks
            $hash=$null
            if (!$MetadataOnly) {
                $stream=[IO.File]::Open($file,'Open','Read','Read')
                try {
                    if ($length -ne $stream.Length) { throw 'File changed during inventory.' }
                    $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)).ToLowerInvariant()
                } finally { $stream.Dispose() }
                $entry.Refresh()
                if (!$entry.Exists -or $stamp -ne $entry.LastWriteTimeUtc.Ticks -or $length -ne $entry.Length) {
                    throw 'File changed during inventory.'
                }
            }
            $paths.Add($rel,[ordered]@{path=$rel;bytes=$length;sha256=$hash})
        }
    }
    if (!$Item) {
        foreach ($name in 'AGENTS.md','README.md','.ocmi/store.json') {
            if (!$paths.ContainsKey($name)) { throw 'Missing root control record.' }
        }
    }
    [ordered]@{files=$paths;folders=@($dirs)}
}

function Get-OcmiOwners($Store) {
    $owners=@{}
    foreach ($item in $Store.items) {
        $key=$item.path.Normalize()
        if ($owners.ContainsKey($key)) { throw 'Ambiguous item paths.' }
        $owners[$key]=$item
    }
    foreach ($key in $owners.psbase.Keys) {
        while ($key.Contains('/')) {
            $key=$key.Substring(0,$key.LastIndexOf('/'))
            if ($owners.ContainsKey($key)) { throw 'Overlapping registered items.' }
        }
    }
    return $owners
}

function Split-OcmiFolderTree($Store,$Tree) {
    $owners=Get-OcmiOwners $Store
    $loose=[Collections.Generic.List[object]]::new()
    $byId=@{}
    foreach ($item in $Store.items) { $byId[$item.id]=[Collections.Generic.List[object]]::new() }
    foreach ($name in $Tree.files.psbase.Keys) {
        if ($name -cin 'AGENTS.md','README.md','.ocmi/store.json') { continue }
        $owner=$null
        $key=$name
        while ($key.Contains('/')) {
            $key=$key.Substring(0,$key.LastIndexOf('/'))
            $owner=$owners[$key.Normalize()]
            if ($owner) { break }
        }
        $file=$Tree.files[$name]
        if (!$owner) { $loose.Add($file); continue }
        if ($key -cne $owner.path) { throw 'Item spelling changed. Review its path.' }
        $byId[$owner.id].Add([ordered]@{path=$name.Substring($key.Length+1);bytes=$file.bytes;sha256=$file.sha256})
    }
    [ordered]@{loose=$loose.ToArray();items=$byId;folders=$Tree.folders}
}

function Test-OcmiFileRows($Expected,$Actual,[switch]$MetadataOnly) {
    if ($Expected.Count -ne $Actual.Count) { return $false }
    for ($i=0;$i -lt $Actual.Count;$i++) {
        $a=$Expected[$i]; $b=$Actual[$i]
        if (!$a.path.Equals($b.path,'Ordinal') -or $a.bytes -ne $b.bytes -or
            (!$MetadataOnly -and $a.sha256 -cne $b.sha256)) { return $false }
    }
    return $true
}

function Test-OcmiDirectoryList($Left,$Right) {
    if ($Left.Count -ne $Right.Count) { return $false }
    for ($i=0;$i -lt $Left.Count;$i++) {
        if (!$Left[$i].Equals($Right[$i],'Ordinal')) { return $false }
    }
    return $true
}

# A scan never follows or executes user content. For moved registered items
# require a unique previous identity record or matching contents. Explicit
# mappings and managed deletions need a separate reviewed scan.
function Get-OcmiFolderPlan($Root,$Store,$Tree,[hashtable]$Moves,[string[]]$Forget) {
    $moved=@()
    $unresolved=@()
    $changed=@()
    $removed=@()
    $prior=@{}
    foreach ($dir in $Store.folders) { $prior[$dir]=$true }
    $paths=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($dir in $Tree.folders) { $null=$paths.Add($dir) }
    $taken=@{}
    foreach ($item in $Store.items) { $taken[$item.path.Normalize()]=$item.id }
    foreach ($id in @($Moves.Keys)+@($Forget)) {
        if ($id -and $id -cnotin $Store.items.id) { throw 'Unknown item in review.' }
    }
    foreach ($item in $Store.items) {
        $old=$item.path
        $id=$item.id
        if ($paths.Contains($old)) {
            if ($Moves[$id] -or $id -in $Forget) { throw 'Cannot reassign an existing item.' }
            continue
        }
        if ($id -cin $Forget) {
            if ($Moves[$id]) { throw 'Two decisions for one item.' }
            $removed+=$id
            continue
        }
        $choices=@()
        if ($Moves[$id]) {
            if (!$paths.Contains($Moves[$id])) { throw 'Missing reviewed destination.' }
            $choices+=@($Moves[$id])
        } elseif ($item.files.Count -and $item.kind -ne 'profile') {
            $identity=@($item.files | Where-Object {
                ($item.kind -ceq 'project' -and $_.path -ceq '.ocmi/project.json') -or $_.path -ceq '.ocmi/facts.json'
            })
            $evidence=if ($identity.Count) { $identity } else { $item.files }
            foreach ($dir in $Tree.folders) {
                if ($dir -in $Store.sections.Values -or ($prior[$dir] -and $dir -ine $old)) { continue }
                $same=$true
                foreach ($f in $evidence) {
                    $row=$Tree.files["$dir/$($f.path)"]
                    if (!$row -or $row.sha256 -cne $f.sha256) { $same=$false; break }
                }
                if ($same) { $choices+=$dir }
            }
        }
        if ($choices.Count -ne 1 -or ($taken[$choices[0].Normalize()] -and $taken[$choices[0].Normalize()] -ne $id)) {
            $unresolved+=[ordered]@{id=$id;matches=$choices.Count}
            continue
        }
        $item.path=$choices[0]
        $taken[$item.path.Normalize()]=$id
        $moved+=[ordered]@{id=$id;from=$old;to=$item.path}
        $changed+=$id
    }
    if ($removed.Count) { $Store.items=@($Store.items | Where-Object id -CNotIn $removed) }
    $split=Split-OcmiFolderTree $Store $Tree
    $looseChange=!(Test-OcmiFileRows $Store.loose $split.loose)
    $dirChange=!(Test-OcmiDirectoryList $Store.folders $Tree.folders)
    foreach ($item in $Store.items) {
        $rows=$split.items[$item.id].ToArray()
        if ($item.id -notin $unresolved.id -and '.ocmi/facts.json' -cin $item.files.path -and '.ocmi/facts.json' -cnotin $rows.path) {
            throw 'Missing facts. Recover verified decisions before changing the index.'
        }
        if (!(Test-OcmiFileRows $item.files $rows)) {
            if ($item.id -notin $changed) { $changed+=$item.id }
            $item.files=$rows
        }
    }
    $Store.loose=$split.loose
    $Store.folders=$Tree.folders
    [ordered]@{changed=($looseChange -or $dirChange -or $changed.Count -or $removed.Count)
        items=$changed;moves=$moved;unresolved=$unresolved;removed=$removed
        inventory=(Get-OcmiTransferHash @($Tree.folders,@($Tree.files.psbase.Values)))}
}

function Get-OcmiIndexStatus($Root,$Store) {
    # A cheap shape check, never an integrity verdict on same-size edits.
    try {
        $tree=Get-OcmiFolderTree $Root -MetadataOnly
        if (!(Test-OcmiDirectoryList $Store.folders $tree.folders)) { return 'changed' }
        $split=Split-OcmiFolderTree $Store $tree
        if (!(Test-OcmiFileRows $Store.loose $split.loose -MetadataOnly)) { return 'changed' }
        foreach ($item in $Store.items) {
            if (!(Test-OcmiFileRows $item.files $split.items[$item.id] -MetadataOnly)) { return 'changed' }
        }
        return 'metadataOnly'
    } catch { return 'review' }
}

# Check only an explicitly selected note. Compare paths in memory. Never
# follow a link, echo its text, open its target or rewrite the document.
function Get-OcmiLinkReview($Root,$Tree,$Note,$Store) {
    Assert-OcmiRelativeName $Note
    if ($Note -in 'AGENTS.md','README.md' -or $Note -notmatch '\.md$' -or
        !$Tree.files.ContainsKey($Note) -or $Tree.files[$Note].bytes -gt 2MB) {
        throw 'Choose a local Markdown note up to 2 MiB.'
    }
    $source=Assert-OcmiPath "$Root\$Note"
    $n=0
    foreach ($line in [IO.File]::ReadLines($source)) {
        $n++
        foreach ($m in [regex]::Matches($line,'\]\(([^)]+)\)|OCMI Sync ID ([a-f0-9-]{36})')) {
            if ($m.Groups[2].Success) {
                if ($m.Groups[2].Value -cnotin $Store.items.id) { [ordered]@{line=$n;reason='missingId'} }
                continue
            }
            $link=[Uri]::UnescapeDataString($m.Groups[1].Value.Split('#')[0].Trim('<','>'))
            if (!$link -or $link -match '^[a-z][a-z0-9+.-]*://' ) { continue }
            $valid=$false
            if ($link -notmatch '[:\\]' -and !$link.StartsWith('/')) {
                try {
                    $path=[IO.Path]::GetFullPath($link,[IO.Path]::GetDirectoryName($source))
                    if ($path.StartsWith("$Root\",'Ordinal')) {
                        $rel=$path.Substring($Root.Length+1).Replace('\','/').TrimEnd('/')
                        $valid=$Tree.files.ContainsKey($rel) -or $rel -cin $Tree.folders
                    }
                } catch { $valid=$false }
            }
            if (!$valid) { [ordered]@{line=$n;reason='reviewPath'} }
        }
    }
}

function Invoke-OcmiIndexReview($Root,$Binding,$Store,$Mode,$Moves,$Forget,$ApprovedHash,$Rebuild,$Baseline,$LinkFile) {
    $file=Assert-OcmiPath "$Root\.ocmi\store.json"
    $tree=Get-OcmiFolderTree $Root
    if ($tree.files['.ocmi/store.json'].sha256 -ine $Baseline) { throw 'Control record changed during scan.' }
    $plan=Get-OcmiFolderPlan $Root $Store $tree $Moves $Forget
    $plan.rebuild=[bool]$Rebuild
    $approval=Get-OcmiTransferHash @($Binding.Settings.homeId,$Root,$plan)
    $links=@(if ($LinkFile) { Get-OcmiLinkReview $Root $tree $LinkFile $Store })
    if ($ApprovedHash -and $ApprovedHash -cne $approval) { throw 'Folder changed since review.' }
    if (!$plan.unresolved.Count) {
        Assert-OcmiStore $Store
        Assert-OcmiRoles $Root $Binding $Store @($tree.files.psbase.Values)
    }
    if ($Mode -eq 'Scan' -or $plan.unresolved.Count) {
        return [ordered]@{status=($plan.unresolved.Count ? 'conflict' : 'preview')
            hash=$approval;plan=$plan;linkReview=$links;folders=$tree.folders.Count;files=$tree.files.psbase.Count}
    }
    if (($Moves.Count -or $Forget.Count -or $Rebuild) -and !$ApprovedHash) { throw 'Review Scan with these choices and supply ApprovedHash.' }
    if ($plan.changed -or $Rebuild) {
        $next=[guid]::NewGuid().ToString()
        foreach ($item in $Store.items) {
            if ($item.id -cin $plan.items) { $item.revision=$next }
        }
        foreach ($id in $plan.removed) {
            $Store.deletions+=[ordered]@{id=$id;revision=$next}
        }
        $Store.parents=@($Store.revision)
        $Store.revision=$next
        Assert-OcmiStore $Store
        $again=Get-OcmiFolderTree $Root
        if ((Get-OcmiTransferHash @($again.folders,@($again.files.psbase.Values))) -cne $plan.inventory) {
            throw 'Late change during refresh. No index written.'
        }
        Write-OcmiRecord $file $Store
    }
    [ordered]@{status='verified';revision=$Store.revision;changed=[bool]($plan.changed -or $Rebuild);moves=$plan.moves}
}
