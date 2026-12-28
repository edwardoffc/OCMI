#Requires -Version 7.0
# One opt-in aggregate per selected area. No query, time series, transcripts,
# paths, file IDs, user names or document content. File size is independently capped.
function Get-OcmiIndexArea($Context,[string[]]$Focus) {
    $parts=@($Focus | ForEach-Object {
        $rel=ConvertTo-OcmiIndexRelative $Context.project $_
        if (!(Test-OcmiIndexAllowed $Context $rel)) { throw 'Focus is outside the selected scope.' }
        $rel.ToLowerInvariant()
    } | Sort-Object -Unique)
    $label=$Context.key+"`n"+($parts -join "`n")
    (Get-OcmiIndexDigest ([Text.Encoding]::UTF8.GetBytes($label))).Substring(0,16)
}

function New-OcmiIndexCounters {
    [ordered]@{lookups=0L;repeated=0L;expanded=0L;staleInputs=0L;returnedChars=0L;empty=0L;
        partial=0L;highRisk=0L;covered=0L;considered=0L}
}

function Read-OcmiIndexCounters($Context) {
    $slot=Read-OcmiIndexSlot $Context stats -JustVerified
    $areas=[ordered]@{}
    if ($slot.state -eq 'valid') {
        $fields=New-OcmiIndexCounters
        try {
            if ($slot.value.Count -gt 64) { throw 'Too many areas.' }
            foreach ($id in $slot.value.Keys) {
                $row=$slot.value[$id]
                if ($id -cnotmatch '^[0-9a-f]{16}$' -or $row -isnot [Collections.IDictionary] -or
                    $row.Count -ne $fields.Count) { throw 'Unknown aggregate.' }
                foreach ($field in $fields.Keys) {
                    if ($row[$field] -isnot [long] -or $row[$field] -lt 0 -or $row[$field] -gt 9000000000000000L) {
                        throw 'Invalid aggregate.'
                    }
                }
                $areas[$id]=$row
            }
        } catch { $areas=[ordered]@{}; $slot.state='invalid' }
    }
    [ordered]@{areas=$areas;state=$slot.state;digest=$slot.digest}
}

function Get-OcmiIndexAdvice($Counters,[switch]$Risk) {
    if ($Risk) { return 'check-critical-dependencies' }
    if ($Counters.empty -ge 2 -and $Counters.empty*2 -ge $Counters.lookups) { return 'change-terms-or-check-access' }
    if ($Counters.lookups -lt 2) { return 'sparse' }
    if ($Counters.expanded -ge 2 -or $Counters.partial -ge 2 -or $Counters.staleInputs -ge 2) {
        return 'deepen-selected-area'
    }
    'keep-current-depth'
}

function Get-OcmiIndexReport($Stats,[string]$Area) {
    $rows=foreach ($id in $Stats.areas.Keys) {
        if ($Area -and $Area -ne $id) { continue }
        $row=$Stats.areas[$id]
        [ordered]@{area=$id;counters=$row;advice=Get-OcmiIndexAdvice $row}
    }
    [ordered]@{state=$Stats.state;areas=@($rows | Where-Object {$_})
        coverage='last observed, not revalidated';repeated='same selected area, not identical text'
        volume='UTF-16 evidence units, objects measured as compact JSON';quota=$null;tokens=$null}
}

function Add-OcmiIndexCounters($Context,$Stats,[string]$Area,$Result,$Snapshot,[long]$Chars,[bool]$Risk) {
    if (!$Context.writable) { return $Context.storage }
    if (!$Stats.areas.Contains($Area)) {
        if ($Stats.areas.Count -ge 64) { return 'capacity' }
        $Stats.areas[$Area]=New-OcmiIndexCounters
    }
    $counts=$Stats.areas[$Area]
    if ($counts.lookups) { $counts.repeated++ }
    $counts.lookups++
    if ($Result.search.expanded) { $counts.expanded++ }
    if ($Risk) { $counts.highRisk++ }
    if ($Snapshot.changed.Count -or $Snapshot.lost -or $Snapshot.branchChanged -or $Snapshot.cache -eq 'invalid') {
        $counts.staleInputs++
    }
    if (($Result.mode -eq 'Search' -and !$Result.search.items.Count) -or
        ($Result.mode -eq 'Impact' -and !$Result.impact.roots.Count -and !$Result.impact.domain.Count)) { $counts.empty++ }
    if (!$Snapshot.complete -or $Result.search.partial) { $counts.partial++ }
    $counts.returnedChars+=$Chars
    $counts.covered=$Snapshot.records.Count
    $counts.considered=$Snapshot.metrics.inventoried
    Save-OcmiIndexSlot $Context stats -Value $Stats.areas -Expected $Stats.digest
}
