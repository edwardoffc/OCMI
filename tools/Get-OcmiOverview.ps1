#Requires -Version 7.0
<#
.SYNOPSIS
Reports selected project routes without granting permission to continue.
.DESCRIPTION
TraceReads lists attempted project checks, including failed attempts.
Only the current STATE prefix and local PLAN headings participate. Unknown
formats require project readback. No project prose is returned.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $HomePath,
    [Parameter(Mandatory)] [string[]] $ProjectId,
    [switch] $TraceReads
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\OcmiPaths.ps1"
. "$PSScriptRoot\OcmiBinding.ps1"

function Read-CurrentState($Path) {
    $lines = [Collections.Generic.List[string]]::new()
    foreach ($line in [IO.File]::ReadLines((Assert-OcmiPath $Path))) {
        if ($line -match '^\s*(?:#{1,6}\s+|[-*+]\s+)?(?:History|Archive|Previously|История|Архив|Ранее)\b') { break }
        if ($lines.Count -ge 64 -or $line.Length -gt 4096) { return $null }
        $lines.Add($line)
    }
    return $lines -join [Environment]::NewLine
}

function Test-OverviewHeading($Path, $Anchor, $Item) {
    # Use the same GitHub heading rules as Test-OcmiMemoryLink. Keep only
    # the candidate heading in memory and ignore fenced examples.
    $null = Get-Command Microsoft.PowerShell.Utility\ConvertFrom-Markdown
    $builder = [Markdig.MarkdownPipelineBuilder]::new()
    $null = [Markdig.MarkdownExtensions]::UseAutoIdentifiers(
        $builder, [Markdig.Extensions.AutoIdentifiers.AutoIdentifierOptions]::GitHub)
    $pipeline = $builder.Build()
    $fence = $null
    $found = $false
    $empty = $false
    foreach ($line in [IO.File]::ReadLines((Assert-OcmiPath $Path))) {
        if ($fence) {
            if ($line -match $fence) { $fence = $null }
            continue
        }
        if ($line -match '^ {0,3}([~]{3,}|[\x60]{3,})') {
            $fence = '^ {0,3}' + $Matches[1] + '+\s*$'
            continue
        }
        if ($line -match '^(The queue is empty|Очередь пуста)\.') { $empty = $true }
        if ($line -notmatch '^ {0,3}#{1,6}\s+(.+)$') { continue }
        if ($Item -and $Matches[1] -notmatch ('^' + $Item + '(?:\s|$)')) { continue }
        if ($found) { return $false }
        $heading = [Markdig.Markdown]::Parse($line, $pipeline)[0]
        $attrs = [Markdig.Renderers.Html.HtmlAttributesExtensions]::TryGetAttributes($heading)
        if ($attrs.Id -cne $Anchor) { return $false }
        $found = $true
    }
    return $found -and ($Item -or $empty)
}

function Get-OverviewStatus($Row, $Result, $Reads) {
    if (!$Row -or !$Row.overview) { return 'denied' }
    $Reads.Add('binding')
    $binding = Get-OcmiBinding -HomePath $HomePath -ProjectPath $Row.path
    if ($binding.Project.projectId -cne $Row.projectId) { return 'unavailable' }
    if ($binding.SharedContinuation) { return 'shared' }
    $memory = "$($Row.path)\.ocmi\memory"
    $Reads.Add('state')
    $state = Read-CurrentState "$memory\STATE.md"
    if ($state -match '\b(?:STOP|Stopped|Blocked|Paused|СТОП|Остановлено|Приостановлено|Заблокировано)\b') {
        return 'stopped'
    }
    if (!$state) { return 'unverified' }
    $links = [regex]::Matches($state, '\[([^\]\r\n]+)\]\(PLAN\.md#([\p{L}\p{N}_-]+)\)')
    if ($links.Count -ne 1) { return 'unverified' }
    $anchor = $links[0].Groups[2].Value
    $item = $null
    if ($links[0].Groups[1].Value -cmatch '^((?:BLOCK|BUNDLE|TASK)-[0-9]{3,})(?:\s|$)') {
        $item = $Matches[1]
    } elseif ($state -notmatch 'queue\]\([^)]+\) is empty|очередь PLAN\]\([^)]+\) пуста') {
        return 'unverified'
    }
    $Reads.Add('plan')
    if (!(Test-OverviewHeading "$memory\PLAN.md" $anchor $item)) { return 'stale' }
    if (!$item) { return 'empty' }
    $Result.itemId = $item
    if ($state -match '(?im)^\s*(?:[-*+]\s+)?(?:Next|Ready|Далее|Следующ\w*|Готово)\b') { return 'ready' }
    if ($state -match '(?im)^\s*(?:[-*+]\s+)?(?:Active|Активн\w*|В работе)\b') { return 'active' }
    return 'unverified'
}

$actions = @{
    denied = 'request-access'
    unavailable = 'check-binding'
    shared = 'request-queue-access'
    stopped = 'wait'
    empty = 'define-outcome'
    stale = 'repair-link'
    unverified = 'check-state'
    ready = 'review-item'
    active = 'review-item'
}
try {
    $homeBinding = Get-OcmiBinding -HomePath $HomePath
    foreach ($id in $ProjectId) { Assert-OcmiId $id }
} catch {
    throw 'Check the selected home and project IDs.'
}
foreach ($id in $ProjectId) {
    $row = $homeBinding.Machine.projects | Where-Object { $_.projectId -eq $id }
    $reads = [Collections.Generic.List[string]]::new()
    $result = [ordered]@{ projectId = $id; status = $null; itemId = $null; nextAction = $null }
    try {
        $result.status = Get-OverviewStatus $row $result $reads
    } catch {
        $result.status = 'unavailable'
    }
    $result.nextAction = $actions[$result.status]
    if ($TraceReads) { $result.reads = $reads.ToArray() }
    [pscustomobject] $result
}
