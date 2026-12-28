#Requires -Version 7.0
# Rebuild syntax only for changed files. Content fingerprints, not timestamps or
# an old list of callers, decide reuse. No watcher, background queue or git command.
function Get-OcmiIndexBranch($Context) {
    $path="$($Context.project)\.git"
    if (![IO.Directory]::Exists($path)) {
        if ([IO.File]::Exists($path)) { return 'external-worktree' }
        return ''
    }
    try {
        $head=Assert-OcmiPath "$path\HEAD"
        if ([IO.FileInfo]::new($head).Length -gt 4096) { return 'unavailable' }
        return Get-OcmiIndexDigest ([IO.File]::ReadAllBytes($head))
    } catch { return 'unavailable' }
}

function Get-OcmiIndexDependents($Records,[string[]]$Paths) {
    if (!$Paths.Count -or !$Records.Count) { return }
    $graph=Get-OcmiIndexGraph $Records
    $affected=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($path in $Paths) { $null=$affected.Add($path) }
    # A new exception can reuse an explicit decision ID without linking back.
    $ids=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $Records) {
        if ($affected.Contains($entry.path) -and $entry.role -ne 'historical-or-example') {
            foreach ($key in $entry.ids) { $null=$ids.Add($key.id) }
        }
    }
    if ($ids.Count) {
        foreach ($entry in $Records) {
            if ($entry.role -eq 'historical-or-example') { continue }
            foreach ($key in $entry.ids) {
                if ($ids.Contains($key.id)) { $null=$affected.Add($entry.path);break }
            }
        }
    }
    do {
        $expanded=$false
        foreach ($edge in $graph.edges) {
            if ($affected.Contains($edge.target) -and $affected.Add($edge.source)) { $expanded=$true }
        }
    } while ($expanded)
    foreach ($name in $affected) { if ($name -notin $Paths) { $name } }
}

function Open-OcmiIndexScope {
    param([hashtable]$Selection,[hashtable]$DomainSources=@{})
    $context=New-OcmiIndexContext @Selection
    $domains=Get-OcmiIndexDomains $context $DomainSources
    if ($domains.key) { $context=New-OcmiIndexContext @Selection -DomainKey $domains.key }
    [ordered]@{context=$context;domains=$domains;requested=$DomainSources}
}

function Update-OcmiIndex {
    param($Session,[ValidateSet('Structure','Dependencies','Selective','Full')][string]$Depth='Dependencies',
        [string[]]$Focus=@(),[switch]$Initial,[switch]$Rebuild,[ValidateRange(0,20000)][int]$BatchSize=0,
        [switch]$WithText,[switch]$JustVerified)
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $ctx=$Session.context
    $domain=$Session.domains
    $focusPaths=@($Focus | ForEach-Object {
        $area=ConvertTo-OcmiIndexRelative $ctx.project $_
        if (!(Test-OcmiIndexAllowed $ctx $area)) { throw 'Area is outside the selected scope.' }
        $area
    })
    $cache=Read-OcmiIndexSlot $ctx -JustVerified:$JustVerified
    $previous=@{}
    if (!$Rebuild -and $cache.state -eq 'valid' -and $cache.value.files -is [array]) {
        foreach ($old in $cache.value.files) {
            if ($old.path -isnot [string] -or !$old.path -or $previous.ContainsKey($old.path) -or
                $old.hash -cnotmatch '^[0-9a-f]{64}$' -or $old.extractor -isnot [string]) {
                $previous=@{};$cache.state='invalid';break
            }
            $previous[$old.path]=$old
        }
    }
    $branch=Get-OcmiIndexBranch $ctx
    $inv=Get-OcmiIndexInventory $ctx -DomainFiles $domain.files
    $records=[Collections.Generic.List[object]]::new()
    $gaps=[Collections.Generic.List[object]]::new()
    $pending=[Collections.Generic.List[string]]::new()
    $texts=@{}
    $new=[Collections.Generic.List[string]]::new()
    $changed=[Collections.Generic.List[string]]::new()
    $upgraded=[Collections.Generic.List[string]]::new()
    $removed=[Collections.Generic.List[string]]::new()
    $present=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $fresh=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $seed=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $metrics=[ordered]@{inventoried=$inv.items.Count;ignored=$inv.ignored;read=0;bytes=0L;ignoreBytes=$inv.ruleBytes
        parsed=0;parsedBytes=0L;reused=0;deferred=0;unavailable=0;ms=0}
    foreach ($gap in @($inv.gaps)+@($domain.gaps)) { $gaps.Add($gap) }
    if ($branch -in 'unavailable','external-worktree') { $gaps.Add(@{path='.';state='git-context-unverified'}) }
    $candidates=[Collections.Generic.List[object]]::new()
    foreach ($item in $inv.items) {
        $null=$present.Add($item.path)
        if ($item.state -ne 'available') { continue }
        $item['focus']=$false
        foreach ($area in $focusPaths) {
            if (Test-OcmiIndexWithin $item.path $area) { $item.focus=$true;break }
        }
        $item['primary']=$item.focus -or $item.path -match '^(?:AGENTS\.md|README(?:\.[a-z]{2})?\.md|\.ocmi/memory/(?:STATE|PLAN|DECISIONS|CODEMAP)\.md|(?:src/)?(?:main|index|app)\.\w+)$'
        if ($item.type -eq 'domain') { $item['revision']=$domain.sources[$item.path].revision }
        $candidates.Add($item)
    }
    # First pass opens key sources first, then one hop of their explicit references.
    $work=if ($Initial -or $focusPaths.Count) {
        @($candidates | Where-Object {$_.primary}) + @($candidates | Where-Object {!$_.primary})
    } else { $candidates }
    foreach ($item in $work) {
        $path=$item.path
        $old=$previous[$path]
        if ($Initial -and !$item.primary -and !$seed.Contains($path) -and !$old) {
            $pending.Add($path); continue
        }
        if ($metrics.bytes + $item.bytes -gt 64MB) {
            $gaps.Add(@{path=$path;state='read-budget'});continue
        }
        try {
            $data=Read-OcmiIndexContent $ctx $item
            $metrics.read++;$metrics.bytes+=$item.bytes
        } catch {
            $gaps.Add(@{path=$path;state='unavailable-or-invalid-text'}); continue
        }
        $level=if ($Depth -eq 'Selective' -and !$item.focus) {'Structure'}else{$Depth}
        $extractor=Get-OcmiIndexExtractor $item.type $level
        # Gradual work keeps verified richer records. The response may still opt for a lighter view.
        if ($old -and $level -eq 'Structure' -and $old.extractor -ceq 'ps-ast-1' -and $item.type -eq 'powershell') {
            $extractor='ps-ast-1'
        }
        if ($old -and $old.hash -ceq $data.hash -and $old.path -ceq $path -and
            $old.extractor -ceq $extractor -and $old.type -ceq $item.type) {
            $record=$old; $metrics.reused++
        } else {
            if (!$old) { $new.Add($path) }
            elseif ($old.hash -ceq $data.hash -and $old.path -ceq $path -and $old.type -ceq $item.type) { $upgraded.Add($path) }
            else { $changed.Add($path) }
            if ($BatchSize -and $metrics.parsed -ge $BatchSize) { $pending.Add($path); continue }
            try {
                $metrics.parsed++;$metrics.parsedBytes+=$item.bytes
                $record=New-OcmiIndexRecord $item $data $extractor
            } catch {
                $reason=if ($_.Exception.Message -eq 'stale-design-revision') {'stale-design-revision'}else{'extractor-failed'}
                $gaps.Add(@{path=$path;state=$reason});continue
            }
        }
        if ($Initial -and $item.primary) {
            foreach ($link in $record.links) {
                if ($link.kind -eq 'relative') {
                    $target=Resolve-OcmiIndexReference $path $link.target
                    if ($target) { $null=$seed.Add($target) }
                }
            }
            foreach ($call in $record.code.calls) {
                if ($call.target -match '^\$(?:PSScriptRoot|\{PSScriptRoot\})/(.+)$') {
                    $target=Resolve-OcmiIndexReference $path $Matches[1]
                    if ($target) { $null=$seed.Add($target) }
                }
            }
        }
        if ($record.code.errors.Count) { $gaps.Add(@{path=$path;state='syntax-unavailable';lines=$record.code.errors}) }
        foreach ($reason in $record.domain.gaps) { $gaps.Add(@{path=$path;state=$reason}) }
        $records.Add($record)
        $null=$fresh.Add($path)
        if ($WithText -and $item.type -ne 'domain') { $texts[$path]=$data.text }
    }
    $lost=[Collections.Generic.List[string]]::new()
    $rulesChanged=$cache.state -eq 'valid' -and $cache.value.rules -cne $inv.rules
    foreach ($oldPath in $previous.Keys) {
        if ($fresh.Contains($oldPath)) { continue }
        $lost.Add($oldPath)
        if ($rulesChanged -or $present.Contains($oldPath)) { continue }
        $uncertain=$false
        foreach ($gap in $gaps) {
            if (Test-OcmiIndexWithin $oldPath $gap.path) { $uncertain=$true;break }
        }
        if (!$uncertain) { $removed.Add($oldPath) }
    }
    $metrics.deferred=$pending.Count
    $metrics.unavailable=$gaps.Count
    $review=@()
    if ($previous.Count -and ($changed.Count -or $lost.Count -or $new.Count)) {
        $before=@(Get-OcmiIndexDependents @($previous.Values) ($changed.ToArray()+$lost.ToArray()))
        $after=@(Get-OcmiIndexDependents $records.ToArray() ($changed.ToArray()+$new.ToArray()))
        $review=@(($before+$after) | Where-Object {$fresh.Contains($_)} | Sort-Object -Unique)
    }
    $branchChanged=$cache.state -eq 'valid' -and $cache.value.branch -cne $branch
    if ((Get-OcmiIndexBranch $ctx) -cne $branch) { throw 'Branch changed during inspection. Retry the selected scope.' }
    if ($Session.requested.Count) {
        $again=Get-OcmiIndexDomains $ctx $Session.requested
        if ($again.key -cne $domain.key) { throw 'Domain access changed during inspection. Recheck the selection.' }
    }
    $snapshot=[ordered]@{files=$records.ToArray();branch=$branch;rules=$inv.rules}
    $same=$cache.state -eq 'valid' -and !$Rebuild -and !$branchChanged -and !$rulesChanged -and
        !$changed.Count -and !$upgraded.Count -and !$lost.Count -and !$new.Count -and $records.Count -eq $previous.Count
    if ($same -or !$ctx.writable) {
        Assert-OcmiIndexContext $ctx
        $storage=if ($same) {'current'}else{$ctx.storage}
    } else {
        $storage=Save-OcmiIndexSlot $ctx -Value $snapshot -Expected $cache.digest
    }
    $metrics.ms=[Math]::Round($clock.Elapsed.TotalMilliseconds,2)
    [ordered]@{records=$snapshot.files;inventory=$inv.items;texts=$texts;metrics=$metrics;cache=$cache.state;storage=$storage
        complete=(!$gaps.Count -and !$pending.Count);gaps=$gaps.ToArray();pending=$pending.ToArray()
        branchChanged=$branchChanged;rulesChanged=$rulesChanged;added=$new.ToArray();changed=$changed.ToArray();upgraded=$upgraded.ToArray()
        removed=$removed.ToArray();lost=$lost.Count;review=$review}
}

function Get-OcmiIndexIntroduction($Snapshot) {
    $areas=[ordered]@{}
    $keySources=[Collections.Generic.List[object]]::new()
    foreach ($item in $Snapshot.inventory) {
        $area=if ($item.path.Contains('/')) { $item.path.Split('/')[0] }else{ '.' }
        $areas[$area]++
    }
    foreach ($record in $Snapshot.records) {
        if ($record.path -notmatch '^(?:AGENTS\.md|README(?:\.[a-z]{2})?\.md|\.ocmi/memory/(?:STATE|PLAN|DECISIONS|CODEMAP)\.md|(?:src/)?(?:main|index|app)\.\w+)$') {
            continue
        }
        $links=[Collections.Generic.List[string]]::new()
        foreach ($link in $record.links) {
            if ($link.kind -eq 'relative') {
                $target=Resolve-OcmiIndexReference $record.path $link.target
                if ($target -and $target -in $Snapshot.records.path) { $links.Add($target) }
            }
        }
        $keySources.Add([ordered]@{path=$record.path;role=$record.role;lines=$record.lines
            references=@($links | Sort-Object -Unique);anchors=@($record.headings|Select-Object -First 4|ForEach-Object {$_.anchor})})
    }
    [ordered]@{areas=$areas;keys=$keySources.ToArray();deferred=$Snapshot.pending.Count}
}
