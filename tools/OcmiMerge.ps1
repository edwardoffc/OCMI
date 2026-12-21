#Requires -Version 7.0
# Inputs are validated snapshots. The caller establishes ancestry and verifies
# the materialized candidate (including forgotten fact IDs) before switching.
# File names are owner data, not new rules or executable instructions.
# Compare path identities without locale-dependent sorting. A directory
# competes with its whole subtree on removal or replacement by a file.
function Get-MergeKey([string]$Path) {
    $Path.Normalize().ToUpperInvariant()
}

function Get-MergeContent($Record) {
    $groups=@{loose=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)}
    $roots=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($item in $Record.items) {
        $roots.Add($item.path,$item.id)
        $groups[$item.id]=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        foreach ($file in $item.files) { $groups[$item.id].Add((Get-MergeKey $file.path),$file) }
    }
    foreach ($file in $Record.loose) { $groups.loose.Add((Get-MergeKey $file.path),$file) }
    # Store managed subdirectories relative to their item, so moving the
    # entire item on one device can carry edits made on the other device.
    foreach ($folder in $Record.folders) {
        $prefix=$folder
        while ($prefix -and !$roots.ContainsKey($prefix)) {
            $i=$prefix.LastIndexOf('/')
            $prefix=if ($i -ge 0) { $prefix.Substring(0,$i) }
        }
        if (!$prefix) { $groups.loose.Add((Get-MergeKey $folder),[ordered]@{path=$folder}) }
        elseif ($folder.Length -gt $prefix.Length) {
            $path=$folder.Substring($prefix.Length+1)
            $groups[$roots[$prefix]].Add((Get-MergeKey $path),[ordered]@{path=$path})
        }
    }
    $groups
}

function Get-MergeBranch($Entries,$Name) {
    if (!$Entries -or !$Entries.ContainsKey($Name)) { return }
    $entry=$Entries[$Name]
    $entry
    if (!$entry.sha256) {
        # Only a removed, renamed or replaced directory needs a subtree comparison.
        foreach ($key in $Entries.psbase.Keys) {
            if ($key.StartsWith("$Name/",'Ordinal')) { $Entries[$key] }
        }
    }
}

function Merge-OcmiStore($Ancestor,$Local,$Incoming,[string]$Choice) {
    if ($Choice -cnotin '','local','incoming') { throw 'Unknown conflict choice.' }
    $conflicts=[Collections.Generic.List[string]]::new()
    $folders=[Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
    $copies=[Collections.Generic.List[object]]::new()

    function Select-MergeSide($Base,$Left,$Right,$Label) {
        $a=Get-OcmiTransferHash $Base
        $l=Get-OcmiTransferHash $Left
        $r=Get-OcmiTransferHash $Right
        if ($l -ceq $r -or $r -ceq $a) { return 'local' }
        if ($l -ceq $a) { return 'incoming' }
        # Use a stable identifier rather than echoing untrusted file names.
        $conflicts.Add((Get-OcmiTransferHash $Label))
        # Continue comparing to report every conflict in a single review.
        return ($Choice ? $Choice : 'local')
    }

    function New-MergeRevision($Value) {
        $hash=Get-OcmiTransferHash $Value
        return [guid]::ParseExact($hash.Substring(0,32),'N').ToString()
    }

    function Add-MergeRoot($Path) {
        # A peer may have made an ordinary directory at the new registered
        # location, or removed its parent. Never silently claim its files.
        $i=$Path.LastIndexOf('/')
        if (($i -ge 0 -and !$folders.Contains($Path.Substring(0,$i))) -or !$folders.Add($Path)) {
            throw 'Registered and ordinary folder changes overlap. Review both copies before merging.'
        }
    }

    function Add-MergeContent($Id,$Target,$OnlySide) {
        $trees=@{}
        $names=[Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
        foreach ($s in 'ancestor','local','incoming') {
            $tree=$content[$s][$Id]
            if ($null -eq $tree) { $tree=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal) }
            $trees[$s]=$tree
            if ($s -ne 'ancestor') { $names.UnionWith($tree.psbase.Keys) }
        }
        $chosen=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
        $files=[Collections.Generic.SortedDictionary[string,object]]::new([StringComparer]::Ordinal)
        foreach ($name in $names) {
            $a=$trees.ancestor[$name]
            $l=$trees.local[$name]
            $r=$trees.incoming[$name]
            $i=$name.LastIndexOf('/')
            $side=if ($OnlySide) { $OnlySide } elseif ($i -ge 0) { $chosen[$name.Substring(0,$i)] }
            $directory=($l -and !$l.sha256) -or ($r -and !$r.sha256)
            if (!$side) {
                if ($directory -and $l -and $r -and !$l.sha256 -and !$r.sha256 -and $l.path.Equals($r.path,'Ordinal')) {
                    # Both kept this directory. Merge its children separately.
                    $side='local'
                } elseif ($directory -or ($a -and !$a.sha256)) {
                    if (!$a -and (!$l -or !$r)) {
                        $side=$l ? 'local' : 'incoming'
                    } else {
                        $side=Select-MergeSide @(Get-MergeBranch $trees.ancestor $name) @(Get-MergeBranch $trees.local $name) @(Get-MergeBranch $trees.incoming $name) "$Id/$name"
                    }
                    $chosen.Add($name,$side)
                } else {
                    $side=Select-MergeSide $a $l $r "$Id/$name"
                }
            } elseif ($directory) { $chosen.Add($name,$side) }
            $entry=$trees[$side][$name]
            if (!$entry) { continue }
            $destination=$Target+$entry.path
            if (!$entry.sha256) {
                $null=$folders.Add($destination)
                continue
            }
            $origin=if ($Id -eq 'loose') { $entry.path } else { "$($items[$side][$Id].path)/$($entry.path)" }
            $copies.Add([ordered]@{source=$side;path=$origin;target=$destination})
            $files.Add($entry.path,$entry)
        }
        return $files.psbase.Values
    }

    $hashes=@{}
    $items=@{}
    $deleted=@{}
    foreach ($side in 'ancestor','local','incoming') {
        $record=@{ancestor=$Ancestor;local=$Local;incoming=$Incoming}[$side]
        if (!$record -or $record.schemaVersion -ne 2 -or $record.storeId -cne $Ancestor.storeId -or $record.language -cne $Ancestor.language) {
            throw 'Missing or incompatible common store.'
        }
        $hash=Get-OcmiTransferHash $record
        if ($hashes[$record.revision] -and $hashes[$record.revision] -cne $hash) {
            throw 'Inconsistent snapshots for one revision.'
        }
        $hashes[$record.revision]=$hash
        $items[$side]=@{}
        $deleted[$side]=@{}
        foreach ($item in $record.items) { $items[$side][$item.id]=$item }
        foreach ($marker in $record.deletions) { $deleted[$side][$marker.id]=$marker }
        foreach ($id in $items.ancestor.Keys) {
            if (!$items[$side][$id] -and !$deleted[$side][$id]) { throw "Missing deletion for $id." }
            if ($items[$side][$id] -and $items[$side][$id].kind -cne $items.ancestor[$id].kind) {
                throw "Changed item kind for $id."
            }
        }
        foreach ($id in $deleted.ancestor.Keys) {
            if (!$deleted[$side][$id]) { throw "Lost deletion for $id." }
        }
    }

    if ($Local.revision -eq $Incoming.revision -or $Ancestor.revision -in $Local.revision,$Incoming.revision -or
        $Local.revision -in $Incoming.parents -or $Incoming.revision -in $Local.parents) {
        $side=($Local.revision -eq $Ancestor.revision -or $Local.revision -in $Incoming.parents ? 'incoming' : 'local')
        $store=($side -eq 'local' ? $Local : $Incoming)
        foreach ($marker in $Local.deletions+$Incoming.deletions) {
            if (!($store.deletions | Where-Object id -CEQ $marker.id)) { throw 'Cannot lose a deletion on fast-forward.' }
        }
        foreach ($item in $store.items) {
            foreach ($file in $item.files) {
                $path="$($item.path)/$($file.path)"
                $copies.Add([ordered]@{source=$side;path=$path;target=$path})
            }
        }
        foreach ($file in $store.loose) {
            $copies.Add([ordered]@{source=$side;path=$file.path;target=$file.path})
        }
        return [ordered]@{store=$store;conflicts=@();copies=$copies.ToArray()}
    }

    $content=@{
        ancestor=Get-MergeContent $Ancestor
        local=Get-MergeContent $Local
        incoming=Get-MergeContent $Incoming
    }
    $parents=@($Local.revision,$Incoming.revision | Sort-Object)
    $store=[ordered]@{kind='store';schemaVersion=2;storeId=$Ancestor.storeId;language=$Ancestor.language
        revision='';parents=$parents;sections=$Ancestor.sections;items=@();deletions=@();wishes=@();references=@()
        loose=@(Add-MergeContent loose '' '');folders=@()}
    foreach ($key in 'wishes','references') {
        $store[$key]=@(($Local[$key]+$Incoming[$key]) | Sort-Object -Unique | Where-Object {
            $_ -notin $Ancestor[$key] -or ($_ -in $Local[$key] -and $_ -in $Incoming[$key])
        })
    }

    # Tombstones include facts, which have no corresponding store item.
    $markers=@{}
    foreach ($marker in $Local.deletions+$Incoming.deletions) {
        if (!$markers[$marker.id] -or $marker.revision -clt $markers[$marker.id].revision) {
            $markers[$marker.id]=$marker
        }
    }
    $result=[Collections.Generic.List[object]]::new()
    foreach ($id in @($items.local.Keys)+@($items.incoming.Keys) | Sort-Object -Unique) {
        $base=$items.ancestor[$id]
        $left=$items.local[$id]
        $right=$items.incoming[$id]
        if (!$left -or !$right) {
            $side=($left ? 'local' : 'incoming')
            $item=$items[$side][$id]
            if ($markers[$id]) {
                if (!$base) { throw "New item collides with deletion for $id." }
                $ancestorRecord=@($base,$content.ancestor[$id].psbase.Values)
                $presentRecord=@($item,$content[$side][$id].psbase.Values)
                $winner=Select-MergeSide $ancestorRecord $(if ($left) { $presentRecord }) $(if ($right) { $presentRecord }) "$id deletion"
                if ($winner -ne $side) { continue }
                $markers.Remove($id)
            }
            $result.Add($item)
            Add-MergeRoot $item.path
            $null=Add-MergeContent $id "$($item.path)/" $side
            continue
        }
        if ($left.kind -cne $right.kind) { throw "Incompatible item kinds for $id." }
        $priorPath=($base ? $base.path : $null)
        $side=Select-MergeSide $priorPath $left.path $right.path "$id $($left.path) / $($right.path)"
        $path=$items[$side][$id].path
        Add-MergeRoot $path
        $mergedFiles=@(Add-MergeContent $id "$path/" '')
        $item=[ordered]@{id=$id;kind=$left.kind;path=$path;revision='';files=@($mergedFiles)}
        if ($base -and $base.revision -eq $left.revision) { $item.revision=$right.revision }
        elseif ($left.revision -eq $right.revision -or ($base -and $base.revision -eq $right.revision)) {
            $item.revision=$left.revision
        } else { $item.revision=New-MergeRevision @($parents,$item) }
        $result.Add($item)
    }
    if ($conflicts.Count -and !$Choice) {
        return [ordered]@{store=$null;conflicts=$conflicts.ToArray();copies=@()}
    }
    $store.items=$result.ToArray()
    $store.folders=@($folders)
    $store.deletions=@($markers.Values | Sort-Object id)
    $store.revision=New-MergeRevision $store
    Assert-OcmiStore $store
    return [ordered]@{store=$store;conflicts=$conflicts.ToArray();copies=$copies.ToArray()}
}
