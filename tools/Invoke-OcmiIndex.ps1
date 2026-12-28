#Requires -Version 7.0
# On-demand project evidence. No implicit store, background process or remote lookup.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ProjectPath, [string]$HomePath,
    [ValidateSet('Read','Search','Impact','Refresh','Reset','Files','Status','Start','Full','Check','Report','ResetStats')][string]$Mode='Search',
    [string[]]$Scope=@('.'), [string[]]$Exclude=@(), [string]$CachePath, [switch]$NoSave,
    [string]$Path, [string]$Anchor, [int]$Line=1, [int]$EndLine=0,
    [string]$PreviousPath, [Nullable[int]]$ExitCode, [Nullable[decimal]]$Minimum,
    [Nullable[decimal]]$Observed, [Nullable[decimal]]$PreviousValue, [string]$Unit,
    [string]$Query, [string[]]$Alternatives=@(), [string]$Version,
    [ValidateSet('Any','Decision','Release','Installed','Change','Diagnosis')][string]$Intent='Any',
    [ValidateRange(1,500)][int]$Limit=3, [switch]$All, [switch]$Risk,
    [string]$Field, [ValidateSet('In','Out','Both')][string]$Direction='Both',
    [ValidateRange(1,64)][int]$Hops=1,
    [ValidateSet('Structure','Dependencies','Selective','Full')][string]$Depth,
    [string[]]$Focus=@(), [hashtable]$DomainSources=@{}, [switch]$Rebuild,
    [ValidateRange(0,20000)][int]$BatchSize=0,[switch]$Statistics,[switch]$AsObject,[switch]$Json
)
$ErrorActionPreference='Stop'
if ($Mode -in 'Search','Impact' -and [string]::IsNullOrWhiteSpace($Query)) { throw 'Select a query.' }
if ($Mode -eq 'Search' -and !$PSBoundParameters.ContainsKey('Limit') -and
    ($Query.Trim() -match '^[\p{L}_]{2,24}-\d+[\p{L}\d.-]*$' -or
        ($Intent -eq 'Release' -and $Query -match '^[^\\/]+\.md$'))) { $Limit=1 }
if ($Mode -eq 'Read' -and !$Path) { throw 'Select a project-relative source.' }
if ($Mode -in 'Reset','ResetStats' -and (!$CachePath -or $NoSave)) { throw 'Select writable cache storage for this reset.' }
if ($BatchSize -and $Mode -ne 'Full') { throw 'BatchSize requires an explicit full pass.' }
if ($Mode -in 'Read','Status','Check' -and $DomainSources.Count) { throw 'Use Search or Impact for local domain references.' }
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
foreach ($component in 'Store','Files','Graph','PowerShell','Workbook','Domains','Refresh','Search','Stats') {
    . "$PSScriptRoot/OcmiIndex$component.ps1"
}
$selection=@{ProjectPath=$ProjectPath;HomePath=$HomePath;Scope=$Scope;Exclude=$Exclude;CachePath=$CachePath;NoSave=$NoSave}
$session=Open-OcmiIndexScope $selection $DomainSources
$ctx=$session.context
if ([IO.Path]::GetFileName([IO.Path]::GetDirectoryName($PSScriptRoot)) -eq 'base' -and
    $PSScriptRoot -ine "$($ctx.home)\base\tools") { throw 'Use the selected installation for this project.' }
$result=[ordered]@{mode=$Mode;scope=$ctx.scope;exclusions=$ctx.exclude.Count}
$counting=$Statistics -and $Mode -in 'Search','Impact' -and $ctx.writable
if ($counting -or $Mode -eq 'Report') {
    $area=Get-OcmiIndexArea $ctx $Focus
    $stats=Read-OcmiIndexCounters $ctx
}
switch ($Mode) {
    Report {
        $filter=if ($Focus.Count) { $area } else { '' }
        $result.report=Get-OcmiIndexReport $stats $filter
    }
    ResetStats {
        if ($session.domains.gaps.Count) { throw 'Cannot identify a verified domain scope to reset.' }
        $result.storage=Save-OcmiIndexSlot $ctx stats -Reset
    }
    Status {
        $result.installed=$ctx.release
        $result.binding=$ctx.mode
        $result.storage=$ctx.storage
    }
    Check {
        $result.check=Get-OcmiIndexCheck $ctx $Path $PreviousPath $ExitCode $Minimum $Observed $PreviousValue $Unit
    }
    Read {
        $result.passage=Get-OcmiIndexPassage $ctx $Path $Anchor $Line $EndLine
    }
    Files {
        $result.inventory=Get-OcmiIndexInventory $ctx -DomainFiles $session.domains.files
        $result.gaps=$session.domains.gaps
    }
    Reset {
        if ($session.domains.gaps.Count) { throw 'Cannot identify a verified domain scope to reset.' }
        $result.storage=Save-OcmiIndexSlot $ctx -Reset
    }
    default {
        if (!$Depth) {
            $Depth=if ($Mode -eq 'Search') {'Structure'}else{'Dependencies'}
            $advice=if ($Risk) { 'check-critical-dependencies' }
                elseif ($counting) { Get-OcmiIndexAdvice $stats.areas[$area] }
            if ($Mode -eq 'Search' -and $advice -in 'deepen-selected-area','check-critical-dependencies') {
                if ($Focus.Count) { $Depth='Selective' }
                elseif ($Risk -or $ctx.scope -notcontains '.') { $Depth='Dependencies' }
            }
        }
        if ($Mode -eq 'Full') { $Depth='Full' }
        if ($BatchSize -and !$ctx.writable) { throw 'For a resumable pass select authorized storage, or omit BatchSize for an in-memory pass.' }
        if ($Mode -eq 'Impact' -and $Depth -ne 'Full') { $Depth='Dependencies' }
        $snap=Update-OcmiIndex $session -Depth $Depth -Focus $Focus -Rebuild:$Rebuild -JustVerified -Initial:($Mode -eq 'Start') -BatchSize $BatchSize -WithText:($Mode -in 'Search','Impact')
        $result.storage=$snap.storage
        $result.previous=$snap.cache
        $result.covered=$snap.records.Count
        $result.deferred=$snap.pending.Count
        $result.complete=$snap.complete
        $result.gaps=$snap.gaps
        $result.metrics=$snap.metrics
        $result.depth=$Depth
        $result.review=$snap.review
        if ($Intent -eq 'Installed') { $result.installed=$ctx.release }
        if ($Mode -eq 'Start') {
            $result.map=Get-OcmiIndexIntroduction $snap
        } elseif ($Mode -eq 'Full') {
            $result.remaining=$snap.pending.Count
            $result.resumable=$snap.storage -in 'current','published' -and $snap.pending.Count -gt 0
        } elseif ($Mode -eq 'Search') {
            $result.search=Find-OcmiIndexEvidence $snap $Query $Alternatives $Intent $Version $Limit -All:$All -Risk:$Risk
            if ($Depth -ne 'Structure' -and ($Query -match '\.ps(?:1|m1)$' -or $Query -in $snap.records.code.declarations.name)) {
                $graph=Get-OcmiIndexGraph $snap.records
                $technical=Get-OcmiIndexImpact $graph $Query -Direction In
                $result.search.technical=@(foreach ($edge in $technical.relations) {
                    if ($edge.kind -in 'call','symbol-candidate') {
                        [ordered]@{source=$edge.source;line=$edge.line;kind=$edge.kind;reads=@($edge.fields | ForEach-Object {$_.name})}
                    }
                })
            }
        } elseif ($Mode -eq 'Impact') {
            $result.impact=Find-OcmiIndexImpact $snap $Query $Field $Direction $Hops
        } else {
            foreach ($key in 'added','changed','upgraded','removed','lost','branchChanged','rulesChanged') { $result[$key]=$snap[$key] }
        }
        if ($DomainSources.Count) { $result.localSources=$session.domains.sources }
    }
}
if ($Json -or ($AsObject -and $counting)) {
    $rendered=ConvertTo-Json -InputObject $result -Depth 24 -Compress
} elseif (!$AsObject) { $rendered=Format-OcmiIndexResult $result }
if ($counting) {
    $state=Add-OcmiIndexCounters $ctx $stats $area $result $snap $rendered.Length ([bool]$Risk)
    if ($state -notin 'published','current') { Write-Verbose "Counters skipped: $state" }
}
if ($AsObject) { return $result }
$rendered
