#Requires -Version 7.0
# Inputs are validated snapshots. The caller establishes ancestry and verifies
# the materialized candidate (including forgotten fact IDs) before switching.
function Merge-OcmiStore($Ancestor,$Local,$Incoming,[string]$Choice) {
    if ($Choice -cnotin '','local','incoming') { throw 'Unknown conflict choice.' }
    $conflicts=[Collections.Generic.List[string]]::new()
    $copies=[Collections.Generic.List[object]]::new()

    function Select-MergeSide($Base,$Left,$Right,$Label) {
        $a=Get-OcmiTransferHash $Base
        $l=Get-OcmiTransferHash $Left
        $r=Get-OcmiTransferHash $Right
        if ($l -ceq $r -or $r -ceq $a) { return 'local' }
        if ($l -ceq $a) { return 'incoming' }
        $conflicts.Add($Label)
        # Continue comparing to report every conflict in a single review.
        return ($Choice ? $Choice : 'local')
    }

    function New-MergeRevision($Value) {
        $hash=Get-OcmiTransferHash $Value
        return [guid]::ParseExact($hash.Substring(0,32),'N').ToString()
    }

    function Get-FileIndex($Item) {
        $index=@{}
        if ($Item) {
            foreach ($f in $Item.files) { $index[$f.path.Normalize()]=$f }
        }
        return $index
    }

    function Add-ItemCopies($Item,$Side) {
        foreach ($f in $Item.files) {
            $path="$($Item.path)/$($f.path)"
            $copies.Add([ordered]@{source=$Side;path=$path;target=$path})
        }
    }

    $hashes=@{}
    $items=@{}
    $deleted=@{}
    foreach ($side in 'ancestor','local','incoming') {
        $record=@{ancestor=$Ancestor;local=$Local;incoming=$Incoming}[$side]
        if (!$record -or $record.storeId -cne $Ancestor.storeId -or $record.language -cne $Ancestor.language) {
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
        foreach ($item in $store.items) { Add-ItemCopies $item $side }
        return [ordered]@{store=$store;conflicts=@();copies=$copies.ToArray()}
    }

    $parents=@($Local.revision,$Incoming.revision | Sort-Object)
    $store=[ordered]@{kind='store';schemaVersion=1;storeId=$Ancestor.storeId;language=$Ancestor.language
        revision='';parents=$parents;sections=$Ancestor.sections;items=@();deletions=@();wishes=@();references=@()}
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
                $winner=Select-MergeSide $base $left $right "$id $($item.path) (deletion)"
                if ($winner -ne $side) { continue }
                $markers.Remove($id)
            }
            $result.Add($item)
            Add-ItemCopies $item $side
            continue
        }
        if ($left.kind -cne $right.kind) { throw "Incompatible item kinds for $id." }
        $priorPath=($base ? $base.path : $null)
        $side=Select-MergeSide $priorPath $left.path $right.path "$id $($left.path) / $($right.path)"
        $path=$items[$side][$id].path
        $files=@{ancestor=Get-FileIndex $base;local=Get-FileIndex $left;incoming=Get-FileIndex $right}
        $mergedFiles=foreach ($name in @($files.local.Keys)+@($files.incoming.Keys) | Sort-Object -Unique) {
            $source=Select-MergeSide $files.ancestor[$name] $files.local[$name] $files.incoming[$name] "$id $path/$name"
            $file=$files[$source][$name]
            if (!$file) { continue }
            $copies.Add([ordered]@{source=$source;path="$($items[$source][$id].path)/$($file.path)";target="$path/$($file.path)"})
            $file
        }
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
    $store.deletions=@($markers.Values | Sort-Object id)
    $store.revision=New-MergeRevision $store
    Assert-OcmiStore $store
    return [ordered]@{store=$store;conflicts=$conflicts.ToArray();copies=$copies.ToArray()}
}
