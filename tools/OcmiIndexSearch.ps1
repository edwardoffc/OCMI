#Requires -Version 7.0
# Literal matching only. Read the current source before a consequential action.
function Get-OcmiIndexTerms([string]$Query,[string[]]$Alternatives) {
    $terms=[Collections.Generic.List[string]]::new()
    $terms.Add($Query.Trim())
    foreach ($term in $Alternatives) { if ($term.Trim()) { $terms.Add($term.Trim()) } }
    $vocabulary=@(
        @('project ideas','идеи проекта','ideas.md'),
        @('decisions','решения','decisions.md'),
        @('permission','разрешение','полномочия'),
        @('consent','согласие','approval','одобрение'),
        @('release','выпуск','поставка'),
        @('recovery','восстановление','rollback','откат'),
        @('exception','исключение','exceptions','исключения'),
        @('project state','состояние проекта','state.md'),
        @('dependencies','зависимости','callers','потребители')
    )
    foreach ($group in $vocabulary) {
        if ($Query -in $group) { foreach ($term in $group) { if ($term -notin $terms) { $terms.Add($term) } } }
    }
    if ($terms.Count -gt 20 -or !$terms[0] -or @($terms | Where-Object {$_.Length -gt 256}).Count) {
        throw 'Use one short literal query and at most twenty terms.'
    }
    $terms.ToArray()
}

function Get-OcmiIndexExcerpt($Lines,[int]$From,[int]$To,[int]$Hit,[bool]$Complete) {
    $start=$From
    $end=$To
    if (!$Complete -and $To-$From -gt 12) {
        $start=[math]::Max($From,$Hit-3)
        $end=[math]::Min($To,$Hit+6)
    }
    $text=($Lines[($start-1)..($end-1)] -join "`n").TrimEnd()
    $cut=($start -ne $From -or $end -ne $To)
    if (!$Complete -and $text.Length -gt 1800) {
        $text=$text.Substring(0,1800)
        $cut=$true
    }
    [ordered]@{start=$start;end=$end;text=$text;partial=$cut}
}

function Find-OcmiIndexEvidence {
    param($Snapshot,[string]$Query,[string[]]$Alternatives=@(),
        [ValidateSet('Any','Decision','Release','Installed','Change','Diagnosis')][string]$Intent='Any',
        [string]$Version,[ValidateRange(1,500)][int]$Limit=3,[switch]$All,[switch]$Risk)
    $terms=@(Get-OcmiIndexTerms $Query $Alternatives)
    $needle=$terms[0]
    $pattern=[regex]::new('(?<![\p{L}\d_-])'+[regex]::Escape($needle)+'(?![\p{L}\d_-])','IgnoreCase,CultureInvariant')
    $literalId=$needle -match '^[\p{L}_]{2,24}-\d+[\p{L}\d.-]*$'
    $hazard='(?i)(?:\b(?:STOP|exception|forbidden|requires?|must not|blocked|consent|approval|approved|authori[sz](?:ed|ation)|denied|prohibited|permission|unless|supersedes?|revoked|deprecated|conflict|do not|only if)\b|\b(?:стоп|отмен\w*|запре\w*|исключени\w*|требу\w*|соглас\w*|одобр\w*|разреш\w*|полномочи\w*|отказ\w*|исключая|нельзя|противореч\w*|не допуска\w*|только при)\b)'
    $ranked=[Collections.Generic.List[object]]::new()
    $skipped=0
    foreach ($record in $Snapshot.records) {
        $path=$record.path
        if ($record.domain) {
            foreach ($edge in $record.domain.references) {
                $label="$($edge.source) $($edge.kind) $($edge.target)"
                if ($label.Contains($needle,'OrdinalIgnoreCase') -or $path.Contains($needle,'OrdinalIgnoreCase')) {
                    $ranked.Add([ordered]@{path=$path;start=0;end=0;anchor=$null;role=$record.domain.kind
                        score=80;critical=$false;partial=$false;text=$label;group=$path})
                }
            }
            if ($record.domain.kind -eq 'design' -and $record.domain.nodes.Contains($needle)) {
                $ranked.Add([ordered]@{path=$path;start=0;end=0;anchor=$null;role='design';score=90
                    critical=$false;partial=$false;text="$needle $($record.domain.nodes[$needle]) revision $($record.domain.revision) (local)";group=$path})
            }
            continue
        }
        if (!$Snapshot.texts.ContainsKey($path)) { $skipped++;continue }
        $text=$Snapshot.texts[$path]
        $fileHit=[IO.Path]::GetFileName($path) -eq $needle -or $path -eq $needle
        $possible=$fileHit
        foreach ($word in $terms) {
            if ($text.Contains($word,'OrdinalIgnoreCase')) { $possible=$true;break }
        }
        if (!$possible) { continue }
        $lines=$text -split '\r\n|\n|\r'
        $matchesBySection=[ordered]@{}
        $headingIndex=0
        $current=$null
        $scopeTitle=''
        for ($i=0; $i -lt $lines.Count; $i++) {
            $line=$lines[$i]
            while ($headingIndex -lt $record.headings.Count -and $record.headings[$headingIndex].start -le $i+1) {
                $heading=$record.headings[$headingIndex++]
                if ($heading.level -eq 1) { $scopeTitle=$heading.title }
                if ($heading.level -le 2 -or !$current) { $current=$heading }
            }
            $score=0
            if ($line.Contains($needle,'OrdinalIgnoreCase')) {
                if ($pattern.IsMatch($line)) { $score=85 }
                elseif (!$literalId) { $score=58 }
            }
            if (!$score) {
                for ($k=1; $k -lt $terms.Count; $k++) {
                    if ($line.Contains($terms[$k],'OrdinalIgnoreCase')) { $score=40;break }
                }
            }
            if ($fileHit -and $i -eq 0) { $score=95 }
            if (!$score) { continue }
            if ($current) {
                $start=[int]$current.start
                $end=[int]$current.end
                $anchor=$current.anchor
                $role=$current.role
                if ($current.title.Contains($needle,'OrdinalIgnoreCase')) { $score+=24 }
            } else {
                $start=[Math]::Max(1,$i)
                $end=[Math]::Min($lines.Count,$i+3)
                $anchor=$null;$role=$record.role
            }
            if ($Version) {
                if ($scopeTitle.Contains($Version) -or $path.Contains($Version) -or $line.Contains($Version)) { $score+=50 }
                elseif ($scopeTitle -match '\d+\.\d+\.\d+') { $score-=45 }
            }
            if ($role -eq 'historical-or-example') { $score-=140 }
            if ($role -eq 'decision') { $score+=25; if ($Intent -eq 'Decision') { $score+=50 } }
            if ($role -eq 'current') { $score+=15; if ($Intent -in 'Change','Diagnosis') { $score+=30 } }
            if ($role -eq 'release' -and $Intent -eq 'Release') { $score+=70 }
            $key=[string]$start
            if (!$matchesBySection.Contains($key) -or $score -gt $matchesBySection[$key].score) {
                $matchesBySection[$key]=@{from=$start;to=$end;line=$i+1;anchor=$anchor;role=$role;score=$score}
            }
        }
        foreach ($group in $matchesBySection.Values) {
            $body=($lines[($group.from-1)..($group.to-1)] -join "`n")
            $critical=$group.role -ne 'historical-or-example' -and $body -match $hazard
            $show=Get-OcmiIndexExcerpt $lines $group.from $group.to $group.line ($All -or $critical -or $Risk)
            $family=($path -replace '(^|/)locales/(?:en|ru)/','$1') -replace '\.(?:en|ru)\.','.'
            $ranked.Add([ordered]@{path=$path;start=$show.start;end=$show.end;anchor=$group.anchor;role=$group.role
                score=$group.score;critical=$critical;partial=$show.partial;text=$show.text;group=$family})
        }
    }
    # Reconcile a linked contradiction even when its wording lacks the query.
    # Only one hop, within the already checked scope, never open a link target.
    $matched=@{}
    $byPath=@{}
    foreach ($candidate in $ranked) {
        if (!$candidate.partial -and $candidate.critical) {
            $matched["$($candidate.path):$($candidate.start):$($candidate.end)"]=$true
        }
    }
    foreach ($record in $Snapshot.records) { $byPath[$record.path]=$record }
    $related=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in @($ranked.ToArray())) {
        if ($entry.role -eq 'historical-or-example') { continue }
        foreach ($link in $byPath[$entry.path].links) {
            if ($link.kind -ne 'relative' -or $link.line -lt $entry.start -or $link.line -gt $entry.end) { continue }
            $destination=Resolve-OcmiIndexReference $entry.path $link.target
            if (!$destination -or !$byPath.ContainsKey($destination) -or !$Snapshot.texts.ContainsKey($destination)) { continue }
            $null=$related.Add($destination)
            if ($byPath[$destination].role -eq 'historical-or-example') { continue }
            $target=$byPath[$destination]
            $parts=$link.target -split '#',2
            $fragment=$Snapshot.texts[$destination] -split '\r\n|\n|\r'
            $from=1;$to=$fragment.Count;$anchor=$null
            if ($parts.Count -eq 2 -and $parts[1]) {
                $anchor=[uri]::UnescapeDataString($parts[1])
                $address=@($target.headings | Where-Object anchor -CEQ $anchor)
                if ($address.Count -ne 1) { continue }
                $from=$address[0].start;$to=$address[0].end
            }
            $key="${destination}:${from}:$to"
            if ($matched.ContainsKey($key)) { continue }
            $body=$fragment[($from-1)..($to-1)] -join "`n"
            if ($body -match $hazard) {
                $ranked.Add([ordered]@{path=$destination;start=$from;end=$to;anchor=$anchor;role=$target.role
                    score=50;critical=$true;partial=$false;text=$body;group=$destination})
                $matched[$key]=$true
            }
        }
    }
    foreach ($candidate in $ranked) { if ($related.Contains($candidate.path)) { $candidate.score+=5 } }
    $sorted=@($ranked|Sort-Object @{Expression={$_.score};Descending=$true},{$_.path},{$_.start})
    $chosen=[Collections.Generic.List[object]]::new()
    $exceptions=0
    $authority=@{}
    $sources=@{}
    foreach ($candidate in $sorted) {
        $role=$candidate.role
        $current=$role -ne 'historical-or-example'
        $distinct=$current -and $role -in 'decision','current','release' -and !$authority.ContainsKey($role)
        if ($All -or $Risk -or $candidate.critical -or $distinct -or $chosen.Count -lt $Limit) {
            if ($candidate.critical) { $exceptions++ }
            $authority[$role]=$true
            $sources[$candidate.group]=$true
            $chosen.Add($candidate)
        }
    }
    $partial=@($chosen|Where-Object {$_.partial}).Count
    $needsReview=$exceptions -gt 0 -or ($authority.Contains('decision') -and $authority.Contains('release'))
    $status=if ($chosen.Count) {'matches'} elseif (!$Snapshot.complete -or $skipped) {'incomplete'} else {'no-literal-match-in-scope'}
    [ordered]@{status=$status;items=$chosen.ToArray();total=$sorted.Count;omitted=$sorted.Count-$chosen.Count
        partial=$partial;expanded=($chosen.Count -gt $Limit);review=$needsReview;critical=$exceptions;
        sourceGroups=$sources.Count;linked=@($related | Sort-Object);directChecked=(!$skipped);aliases=$terms.Count-1}
}

function Find-OcmiIndexImpact($Snapshot,[string]$Query,[string]$Field,[string]$Direction,[int]$Hops) {
    $graph=Get-OcmiIndexGraph $Snapshot.records
    $impact=Get-OcmiIndexImpact $graph $Query -Field $Field -Direction $Direction -Hops $Hops
    $domain=[Collections.Generic.List[object]]::new()
    $mentions=[Collections.Generic.List[object]]::new()
    $callAddresses=@{}
    foreach ($edge in $graph.edges) {
        if ($edge.kind -in 'call','symbol-candidate') { $callAddresses["$($edge.source):$($edge.line)"]=$true }
    }
    foreach ($record in $Snapshot.records) {
        $path=$record.path
        foreach ($ref in $record.domain.references) {
            if ($Query -eq $path -or ($Direction -ne 'Out' -and $ref.target -eq $Query) -or
                ($Direction -ne 'In' -and $ref.source -eq $Query)) {
                $domain.Add([ordered]@{path=$path;source=$ref.source;target=$ref.target;kind=$ref.kind})
            }
        }
        if (!$Snapshot.texts.ContainsKey($path)) { continue }
        $body=$Snapshot.texts[$path]
        if (!$body.Contains($Query,'OrdinalIgnoreCase')) { continue }
        $lines=$body -split '\r\n|\n|\r'
        for ($i=0;$i -lt $lines.Count;$i++) {
            if ($lines[$i].Contains($Query,'OrdinalIgnoreCase') -and !$callAddresses.ContainsKey("$path`:$($i+1)")) {
                $mentions.Add([ordered]@{path=$path;line=$i+1;role=$record.role})
            }
        }
    }
    # Expose the actual variable head when possible, never its arguments.
    foreach ($gap in $impact.unresolved) {
        if ($gap.reason -ne 'dynamic-call' -or !$Snapshot.texts.ContainsKey($gap.source)) {continue}
        $body=$Snapshot.texts[$gap.source]
        $line=($body -split '\r\n|\n|\r')[$gap.line-1]
        if ($line -match '(?:^|[=\s])(&\s+\$[a-zA-Z_][a-zA-Z_0-9]*)(?=\s|$)') { $gap['head']=$Matches[1] }
    }
    $impact['mentions']=$mentions.ToArray()
    $impact['domain']=$domain.ToArray()
    $impact['exhaustive']=($Snapshot.complete -and !$impact.unresolved.Count -and !$impact.textOnly.Count -and
        ($impact.roots.Count -eq 1 -or $domain.Count -gt 0))
    $impact
}

function Format-OcmiIndexResult($Result) {
    $lines=[Collections.Generic.List[string]]::new()
    if ($Result.mode -eq 'Read') {
        $p=$Result.passage
        return "$($p.path):$($p.start)-$($p.end)`n$($p.text)"
    }
    if ($Result.mode -in 'Start','Full') {
        $lines.Add("$($Result.mode) $($Result.covered)/$($Result.metrics.inventoried) | deferred=$($Result.deferred) | $($Result.storage)")
        if ($Result.mode -eq 'Start') {
            $lines.Add((@(foreach ($key in $Result.map.areas.Keys) { "$key $($Result.map.areas[$key])" }) -join ', '))
            foreach ($item in $Result.map.keys) {
                $links=if ($item.references.Count) { ' -> '+($item.references -join ', ') }else{''}
                $lines.Add("$($item.path)$links")
            }
        }
    } elseif ($Result.mode -eq 'Search') {
        $r=$Result.search
        $header="$($r.status) $($r.items.Count)/$($r.total)"
        if ($r.review) { $header+=' | review' }
        if ($r.partial) { $header+=" | partial=$($r.partial)" }
        $lines.Add($header)
        foreach ($item in $r.items) {
            $lines.Add("$($item.path):$($item.start)-$($item.end) [$($item.role)]`n$($item.text)")
        }
        foreach ($site in $r.technical) {
            $lines.Add("$($site.source):$($site.line) $($site.kind) $($site.reads -join ', ')")
        }
        if ($r.omitted -or $r.partial) { $lines.Add('Use -All for remaining matches or Read for a specific passage.') }
        if (!$r.items.Count) { $lines.Add("Direct check=$($r.directChecked), alternate terms=$($r.aliases). Check scope and vocabulary.") }
    } elseif ($Result.mode -eq 'Impact') {
        $impact=$Result.impact
        $lines.Add("$($impact.direction) $($impact.roots -join ', ') | hops=$($impact.hops) | exhaustive=$($impact.exhaustive)")
        foreach ($edge in $impact.relations) {
            $fields=(@(foreach ($read in $edge.fields) { "$($read.name)@$($read.line)" }) -join ',')
            $arrow=if ($impact.roots.Count -eq 1 -and $impact.roots[0] -eq $edge.target -and $edge.kind -eq 'call') {''}
                else { " -> $($edge.target):$($edge.targetLine)" }
            $marker=if ($edge.asObject) {' -AsObject'}else{''}
            $reads=if ($fields) { " | reads $fields" }else{''}
            $lines.Add("$($edge.kind) $($edge.source):$($edge.line)$marker$arrow$reads")
        }
        foreach ($edge in $impact.domain) { $lines.Add("$($edge.path) $($edge.source) $($edge.kind) -> $($edge.target)") }
        foreach ($item in $impact.mentions) { $lines.Add("$($item.path):$($item.line) text-only") }
        $groups=[ordered]@{}
        foreach ($item in $impact.unresolved) {
            $reason=$item.reason
            if (!$groups.Contains($reason)) { $groups[$reason]=[ordered]@{} }
            if (!$groups[$reason].Contains($item.source)) { $groups[$reason][$item.source]=[Collections.Generic.List[string]]::new() }
            $label="$($item.line)"
            if ($item.head) { $label+=" $($item.head)" }
            $groups[$reason][$item.source].Add($label)
        }
        foreach ($reason in $groups.Keys) {
            $addresses=foreach ($key in $groups[$reason].Keys) { "$key`:$($groups[$reason][$key] -join ',')" }
            $lines.Add("$reason $($addresses -join ' ')")
        }
        foreach ($item in $impact.textOnly) { $lines.Add("$item no code extractor") }
    } else { return ConvertTo-Json -InputObject $Result -Depth 20 -Compress }
    if ($Result.installed) { $lines.Add("Bound installation $($Result.installed.version) via .ocmi/project.json and verified home") }
    if ($Result.gaps.Count -or ($Result.deferred -and $Result.mode -notin 'Start','Full')) {
        $lines.Add("Incomplete scope, deferred=$($Result.deferred), gaps=$($Result.gaps.Count)")
        foreach ($gap in $Result.gaps) { $lines.Add("$($gap.path) $($gap.state)") }
    }
    if ($Result.review.Count) { $lines.Add("Recheck: $($Result.review -join ', ')") }
    if ($Result.storage -notin 'memory','published','current') { $lines.Add("Local cache: $($Result.storage). Used current sources.") }
    $lines.Add("Scope $($Result.scope -join ', ') | $($Result.covered) files | $($Result.exclusions) exclusions")
    $lines -join "`n"
}

# Compact already-authorized text output. No command is invoked and no log is saved.
function Get-OcmiIndexCheck {
    param($Context,[string]$Path,[string]$PreviousPath,[Nullable[int]]$ExitCode,
          [Nullable[decimal]]$Minimum,[Nullable[decimal]]$Observed,[Nullable[decimal]]$PreviousValue,[string]$Unit)
    if (!$Path -or ($null -eq $Minimum -and ($null -ne $Observed -or $null -ne $PreviousValue))) {
        throw 'Choose a readable report and a minimum for any supplied observations.'
    }
    $report=Get-OcmiIndexPassage $Context $Path
    $lines=$report.text -split '\n'
    $prior=@{}
    $previous='not-selected'
    if ($PreviousPath) {
        try {
            $old=Get-OcmiIndexPassage $Context $PreviousPath
            foreach ($line in ($old.text -split '\n')) { $prior[$line]=$true }
            $previous=if ($old.hash -ceq $report.hash) {'same'}else{'different'}
        } catch { $previous='unavailable' }
    }
    $errors=[Collections.Generic.List[object]]::new()
    $distinct=@{}
    $matched=0
    for ($i=0; $i -lt $lines.Count; $i++) {
        $line=$lines[$i]
        if ($line -notmatch '(?i)(?:^|\s|[:\[])(?:error|fatal|fail(?:ed|ure)?|exception|panic|ошибка|сбой|отказ|исключение)\b') { continue }
        $matched++
        if (!$distinct.ContainsKey($line)) {
            $row=[ordered]@{line=$i+1;message=$line;count=1;seen=$prior.ContainsKey($line)}
            $errors.Add($row)
            $distinct[$line]=$row
        } else { $distinct[$line].count++ }
    }
    $gate=if ($null -eq $Minimum) {'unspecified'} elseif ($null -eq $Observed) {'unconfirmed'}
        elseif ($Observed -lt $Minimum) {'below-minimum'} else { 'met' }
    $status=if ($null -ne $ExitCode -and $ExitCode -ne 0) {'failed'}
        elseif ($gate -in 'below-minimum','unconfirmed') {'blocked'}
        elseif ($matched -or $null -eq $ExitCode) {'review'} else {'no-reported-error'}
    [ordered]@{status=$status;path=$Path;hash=$report.hash;exit=$ExitCode;previous=$previous;
        failures=$errors.ToArray();matched=$matched;omittedLines=$lines.Count-$matched;
        condition=@{minimum=$Minimum;observed=$Observed;previous=$PreviousValue;unit=$Unit;status=$gate}}
}
