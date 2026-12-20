<#
.SYNOPSIS
Checks the structural continuation of one project, never permission to act.
.DESCRIPTION
Select an absolute local project path. A project receipt binds shared memory.
Before adoption supply -SharedContinuation with the absolute shared PLAN.md.
Exit 0 for a matched route, 1 for a conflict, 2 for targeted manual readback.
-AsObject returns the route and a separate local entry check to the project tool.
-NewId checks comma-separated new heading IDs when delivering a plan.
#>

#Requires -Version 7.0
[CmdletBinding()]
param([string] $ProjectPath, [string] $SharedContinuation, [switch] $AsObject, [string] $NewId)

$ErrorActionPreference = 'Stop'

function Assert-DirectEntry([string] $Path, [bool] $Directory) {
    $attributes = [IO.File]::GetAttributes($Path)
    if (($attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Device)) -or
        ([bool] ($attributes -band [IO.FileAttributes]::Directory) -ne $Directory)) {
        throw 'The path contains a redirect or an unexpected entry type.'
    }
}

function Get-PlanId([string] $Text) {
    $ids = @([regex]::Matches($Text, '(?<![\p{L}\p{N}_-])(?:BLOCK|BUNDLE|TASK)-[\p{L}\p{N}]+(?:-[\p{L}\p{N}]+)*(?![\p{L}\p{N}_-])', 'IgnoreCase') |
        ForEach-Object { $_.Value.ToUpperInvariant() } | Select-Object -Unique)
    $ids
}

function Get-InlineText($Container) {
    @(foreach ($inline in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($Container)) {
        if ($inline -is [Markdig.Syntax.Inlines.LiteralInline] -or $inline -is [Markdig.Syntax.Inlines.CodeInline]) {
            [string] $inline.Content
        } elseif ($inline -is [Markdig.Syntax.Inlines.HtmlEntityInline]) {
            [string] $inline.Transcoded
        } elseif ($inline -is [Markdig.Syntax.Inlines.LineBreakInline]) {
            ' '
        }
    }) -join ''
}

function Assert-LocalDirectory([string] $Path) {
    if (-not [IO.Path]::IsPathFullyQualified($Path) -or $Path -match '(^|[\\/])\.{1,2}($|[\\/])' -or
        ($IsWindows -and ($Path -notmatch '^[a-zA-Z]:[\\/][^:]*$' -or $Path -match '[. ]($|[\\/])'))) {
        throw 'Select an absolute local directory.'
    }
    $full = [IO.Path]::GetFullPath($Path)
    $current = [IO.Path]::GetPathRoot($full)
    if ($IsWindows -and [IO.DriveInfo]::new($current).DriveType -eq 'Network') { throw 'Use a local drive.' }
    Assert-DirectEntry $current $true
    foreach ($part in $full.Substring($current.Length).Split(
        [IO.Path]::DirectorySeparatorChar, [StringSplitOptions]::RemoveEmptyEntries)) {
        $current = [IO.Path]::Combine($current, $part)
        Assert-DirectEntry $current $true
    }
}

function Test-DirectFile([string] $Path) {
    try {
        Assert-LocalDirectory ([IO.Path]::GetDirectoryName($Path))
        Assert-DirectEntry $Path $false
        return $true
    } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
        return $false
    }
}

function Read-RouteFile([string] $Path) {
    $text = [Text.UTF8Encoding]::new($false, $true).GetString([IO.File]::ReadAllBytes($Path)).TrimStart([char]0xfeff)
    if ([string]::IsNullOrWhiteSpace($text)) { throw "Empty file at $Path." }
    return $text
}

function Get-RouteResult($Status, $Detail, $Readiness = 'readback', $Anchor = '') {
    if ($Status -eq 'conflict') { $Readiness = 'blocked' }
    [pscustomobject]@{
        status = $Status
        detail = $Detail
        readiness = $Readiness
        state = $statePath
        plan = $planPath
        section = $section
        anchor = $Anchor
    }
}

function Test-NewHeadingIds($Headings, [string] $Requested) {
    # Planning is opt-in. Legacy IDs and references in ordinary text stay readable.
    $counts = @{}
    foreach ($value in $Requested.Split(',')) {
        $id = $value.Trim()
        if ($id -cnotmatch '^(BLOCK|BUNDLE|TASK)-[0-9]{3,}$') {
            return "Invalid new ID '$id'. Use BLOCK-, BUNDLE- or TASK- and at least three digits."
        }
        if ($counts.ContainsKey($id)) { return "Repeated new ID $id." }
        $counts[$id] = 0
    }
    foreach ($heading in $Headings) {
        $title = (Get-InlineText $heading.Inline).TrimStart()
        if ($title -match '^(?<id>(?:BLOCK|BUNDLE|TASK)-[0-9]+)(?![\p{L}\p{N}_-])' -and
            $counts.ContainsKey($Matches.id)) {
            if ($Matches.id -cne $Matches.id.ToUpperInvariant()) {
                return "Use an uppercase prefix for new ID $($Matches.id)."
            }
            $counts[$Matches.id]++
        }
    }
    foreach ($id in $counts.Keys) {
        if ($counts[$id] -ne 1) { return "Expected one heading for $id in PLAN.md. Found $($counts[$id])." }
    }
}

function Test-PlanRoute($State, $Plan, $Pipeline) {
    $stateDoc = [Markdig.Markdown]::Parse($State, $Pipeline)
    $lines = $State -split '\r\n|\n|\r'
    $routes = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $manual = 0
    $historyLevel = 0
    foreach ($node in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($stateDoc)) {
        if ($node -is [Markdig.Syntax.HeadingBlock]) {
            if ($node.Level -le $historyLevel) { $historyLevel = 0 }
            if ((Get-InlineText $node.Inline) -match '^(History|Archive|История|Архив)\b') { $historyLevel = $node.Level }
        }
        if ($node -isnot [Markdig.Syntax.Inlines.LinkInline] -or $node.IsImage -or $historyLevel) { continue }
        $line = $lines[$node.Line]
        if ($line -match '^\s*(?:[-*+]\s+)?(?:History|Archive|Previously|История|Архив|Ранее)\s*[:—-]') { continue }
        $label = Get-InlineText $node
        if ($label -match '^(?:historical|archived|previous|историческ\w*|архивн\w*|предыдущ\w*)\s') { continue }
        $ids = @(Get-PlanId $label)
        $url = [string] $node.Url
        if ($url -cnotmatch '^(?:\./)?PLAN\.md#(.+)$') {
            if ($url -match '(?:^|[/\\])PLAN\.md(?:[#?]|$)' -or $ids.Count -or
                $label -match '\b(PLAN|tracker|трекер|план)\b' -or
                $line -match '^\s*(?:[-*+]\s+)?(Continue|Next|Active|Продолжить|Следующ\w*|Текущ\w*)\b') {
                $manual = $node.Line + 1
            }
            continue
        }
        $fragment = [Uri]::UnescapeDataString($Matches[1])
        if ($node.Reference -or $fragment -notmatch '^[\p{L}\p{M}\p{N}_-]+$' -or $ids.Count -gt 1) {
            $manual = $node.Line + 1
            continue
        }
        if ($routes.ContainsKey($fragment)) {
            $other = $routes[$fragment]
            if ($other.id -and $ids.Count -and $other.id -cne $ids[0]) {
                return Get-RouteResult conflict "Conflicting labels for PLAN.md#$fragment."
            }
            if (-not $ids.Count) { continue }
        }
        $routes[$fragment] = @{ id = $ids[0]; line = $node.Line + 1 }
    }
    if ($routes.Count -gt 1) { return Get-RouteResult conflict 'Competing STATE routes. Identify one current item and mark history separately.' }
    if ($manual -or -not $routes.Count) {
        $where = if ($manual) { " at STATE.md line $manual" } else { ' in STATE.md' }
        return Get-RouteResult unverified "Read the authoritative tracker or unsupported route$where. Keep one queue."
    }

    $fragment = @($routes.Keys)[0]
    $link = $routes[$fragment]
    $planDoc = [Markdig.Markdown]::Parse($Plan, $Pipeline)
    $headings = @([Markdig.Syntax.MarkdownObjectExtensions]::Descendants($planDoc) |
        Where-Object { $_ -is [Markdig.Syntax.HeadingBlock] })
    if ($checkNewIds) {
        $problem = Test-NewHeadingIds $headings $NewId
        if ($problem) { return Get-RouteResult conflict $problem }
    }
    $target = $null
    $end = ($Plan.TrimEnd([char]10, [char]13) -split '\r\n|\n|\r').Count
    foreach ($heading in $headings) {
        if ($target -and $heading.Level -le $target.Level) { $end = $heading.Line; break }
        $attrs = [Markdig.Renderers.Html.HtmlAttributesExtensions]::TryGetAttributes($heading)
        if ($attrs.Id -ceq $fragment) { $target = $heading }
    }
    if (-not $target) {
        if ($Plan -match '\{\s*(?:#|:\s*#)|<[a-z][^>]*\b(?:id|name)\s*=') {
            return Get-RouteResult unverified "Check custom anchor PLAN.md#$fragment."
        }
        return Get-RouteResult conflict "PLAN.md#$fragment has no matching heading."
    }
    $headingIds = @(Get-PlanId (Get-InlineText $target.Inline))
    if ($headingIds.Count -gt 1) { return Get-RouteResult unverified "Ambiguous IDs at PLAN.md#$fragment." }
    # Auto-generated suffixes disambiguate Markdown links, not the active work ID.
    if ($headingIds.Count -eq 1) {
        $pattern = '^\s*' + [regex]::Escape($headingIds[0]) + '(?![\p{L}\p{N}_-])'
        $seen = 0
        foreach ($heading in $headings) {
            if ((Get-InlineText $heading.Inline) -match $pattern -and ++$seen -gt 1) {
                return Get-RouteResult conflict "Duplicate active heading ID $($headingIds[0]) in PLAN.md."
            }
        }
    }
    if ($link.id -and $link.id -cne $headingIds[0]) {
        return Get-RouteResult conflict "Label $($link.id) does not match the heading at PLAN.md#$fragment."
    }
    $section = "STATE.md line $($link.line) -> PLAN.md#$fragment lines $($target.Line + 1)-$end"
    if ($checkNewIds) { $section += ". Verified heading IDs: $NewId" }
    if ($headings.Count -eq 1 -and $State -match '(?i)queue\]\([^)]+\) is empty|очередь PLAN\]\([^)]+\) пуста' -and
        $Plan -match '(?m)^(?:The queue is empty|Очередь пуста)\.') {
        return Get-RouteResult verified "Empty queue. $section." empty $fragment
    }
    return Get-RouteResult verified "Matched $section. Read back scope, status, prerequisites, STOP, owner and next action before continuing." readback $fragment
}

function Test-EntryLinks([string] $Project, [string] $StatePath, [string] $PlanPath, $Pipeline, [string] $Anchor) {
    $entry = [IO.Path]::Combine($Project, 'AGENTS.md')
    try {
        try { Assert-DirectEntry $entry $false }
        catch [IO.FileNotFoundException] {
            return [pscustomobject]@{status='verified'; detail='No project-local AGENTS.md.'}
        }
        $utf8 = [Text.UTF8Encoding]::new($false, $true)
        $body = [IO.File]::ReadAllText($entry, $utf8)
        $doc = [Markdig.Markdown]::Parse($body, $Pipeline)
        $documents = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        $documents[$entry] = $doc
        $managed = $false
        $blocks = 0
        $lines = $body -split '\r\n|\n|\r'
        $checked = 0
        $sections = @{}
        $comparison = if ($IsWindows) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
        $prefix = [IO.Path]::TrimEndingDirectorySeparator($Project)
        if (-not $prefix.EndsWith([IO.Path]::DirectorySeparatorChar)) { $prefix += [IO.Path]::DirectorySeparatorChar }
        foreach ($node in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($doc)) {
            if ($node -is [Markdig.Syntax.HtmlBlock]) {
                switch ($node.Lines.ToString().Trim()) {
                    '<!-- ocmi-project -->' {
                        if ($managed -or $blocks) { throw 'Ambiguous managed AGENTS.md block.' }
                        $managed = $true
                        $blocks++
                    }
                    '<!-- /ocmi-project -->' {
                        if (-not $managed) { throw 'Unpaired managed AGENTS.md marker.' }
                        $managed = $false
                    }
                }
            }
            if ($managed) { continue }
            if ($node -is [Markdig.Syntax.HeadingBlock]) {
                foreach ($level in @($sections.Keys)) {
                    if ($level -ge $node.Level) { $sections.Remove($level) }
                }
                $sections[$node.Level] = Get-InlineText $node.Inline
            }
            if ($node -isnot [Markdig.Syntax.Inlines.LinkInline] -or $node.IsImage) { continue }
            $url = [string]$node.Url
            $label = Get-InlineText $node
            $historical = (@($sections.Values) + @($label)) -match '\b(?:histor(?:y|ical)|archives?|archived|previous|истори\w*|архив\w*)\b'
            if ($lines[$node.Line] -match '^\s*(?:[-*+]\s+)?(?:History|Archive|История|Архив)\s*[:—-]') { continue }
            $route = if ($label -match '^(?:(?:active|current|shared|project)\s+)*(STATE|PLAN)(?:\.md)?$') { $Matches[1] } else { '' }
            $tracker = $label -match '\b(?:tracker|трекер\w*|jira|backlog|бэклог\w*)\b' -or
                ($url -match '^https?://' -and $label -match '^(?:issues|tasks|задачи)$') -or
                $lines[$node.Line] -match '^\s*(?:[-*+]\s+)?(?:continue|resume|next task|продолж\w*|следующая задача)\b'
            if ($url -match '^(?:https?://|mailto:)') {
                if (($route -or $tracker) -and -not $historical) { throw "Read back the external continuation link '$label' in AGENTS.md." }
                continue
            }
            if ($url -match '[:?\\]|^/|%(?:2[fFeE]|5[cC]|00)|%(?![a-fA-F0-9]{2})') { throw "Unsupported AGENTS.md link '$label'." }
            $parts = $url -split '#', 2
            $path = [Uri]::UnescapeDataString($parts[0])
            if ($path -match '[\x00-\x1f:\\?*|"<>]|(?:^|/)(?!\.{1,2}(?:/|$))[^/]*[. ](?:/|$)|(?:^|/)(?:CON|NUL|PRN|AUX|(?:LPT|COM)[0-9¹²³])(?:\.|/|$)' -or
                $path -match '(^/|(?:^|/)(?!\.{1,2}/)[^/]+/(?:\./)*\.\.(?:/|$))') { throw "Unsupported AGENTS.md path for '$label'." }
            $target = if ($path) { [IO.Path]::GetFullPath($path, $Project) } else { $entry }
            $name = [IO.Path]::GetFileName($target)
            if (-not $route -and $name -match '^(STATE|PLAN)\.md$') { $route = $Matches[1] }
            if ($historical -and ($route -or $tracker)) { continue }
            $isState = $target.Equals($StatePath, $comparison)
            $isPlan = $target.Equals($PlanPath, $comparison)
            if (($route -eq 'STATE' -and -not $isState) -or
                ($route -eq 'PLAN' -and -not $isPlan) -or ($tracker -and -not ($isState -or $isPlan))) {
                return [pscustomobject]@{status='conflict'; detail="AGENTS.md link '$label' points to a competing continuation target ($target)."}
            }
            if (-not $target.StartsWith($prefix, $comparison) -and -not $target.Equals($Project, $comparison) -and -not ($isPlan -or $isState)) {
                throw "Read back the out-of-project AGENTS.md link '$label'."
            }
            Assert-LocalDirectory ([IO.Path]::GetDirectoryName($target))
            $directoryTarget = [bool]([IO.File]::GetAttributes($target) -band [IO.FileAttributes]::Directory)
            Assert-DirectEntry $target $directoryTarget
            if (-not $directoryTarget) { [IO.File]::OpenRead($target).Dispose() }
            if ($parts.Count -eq 2 -and $parts[1]) {
                if ($directoryTarget -or $target -notmatch '\.md$') { throw "Read back the anchor for '$label' in AGENTS.md." }
                if (-not $documents.ContainsKey($target)) {
                    $documents[$target] = [Markdig.Markdown]::Parse([IO.File]::ReadAllText($target, $utf8), $Pipeline)
                }
                $fragment = [Uri]::UnescapeDataString($parts[1])
                if ($isPlan -and $Anchor -and $fragment -cne $Anchor -and
                    ($tracker -or $label -match '^(?:active|current|next|текущ\w*|активн\w*|следующ\w*)\b')) {
                    return [pscustomobject]@{status='conflict'; detail="AGENTS.md link '$label' disagrees with STATE at PLAN.md#$Anchor."}
                }
                $found = $false
                foreach ($heading in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($documents[$target])) {
                    if ($heading -is [Markdig.Syntax.HeadingBlock] -and
                        [Markdig.Renderers.Html.HtmlAttributesExtensions]::TryGetAttributes($heading).Id -ceq $fragment) {
                        $found = $true
                        break
                    }
                }
                if (-not $found) { throw "Read back AGENTS.md link '$label'. Its heading could not be verified in $target." }
            }
            $checked++
        }
        if ($managed) { throw 'Unclosed managed AGENTS.md block.' }
        [pscustomobject]@{status='verified'; detail="Checked $checked project-local AGENTS.md link(s)."}
    } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
        [pscustomobject]@{status='conflict'; detail="Missing AGENTS.md target for '$label' at $target."}
    } catch {
        [pscustomobject]@{status='unverified'; detail="AGENTS.md needs readback. $($_.Exception.Message)"}
    }
}

$checkNewIds = $PSBoundParameters.ContainsKey('NewId')
$statePath = $planPath = $section = ''
$entry = [pscustomobject]@{status='unverified'; detail='Entry links were not checked.'}
try {
    Assert-LocalDirectory $ProjectPath
    $project = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($ProjectPath))
    $record = $null
    $receipt = [IO.Path]::Combine($project, '.ocmi/system/project-install.json')
    if (Test-DirectFile $receipt) {
        $record = (Read-RouteFile $receipt) | ConvertFrom-Json
        if ($record.schemaVersion -ne 1 -or $record -isnot [pscustomobject] -or
            $record.PSObject.Properties.Name -cnotcontains 'sharedContinuation' -or
            ($null -ne $record.sharedContinuation -and $record.sharedContinuation -isnot [string])) {
            throw 'Check the project receipt and its shared continuation binding.'
        }
        if ($SharedContinuation -and $SharedContinuation -ine $record.sharedContinuation) {
            throw 'The requested shared PLAN differs from the project receipt.'
        }
        $SharedContinuation = $record.sharedContinuation
    }
    $owner = [IO.Path]::Combine($project, '.ocmi', 'memory')
    $statePath = [IO.Path]::Combine($owner, 'STATE.md')
    $planPath = [IO.Path]::Combine($owner, 'PLAN.md')
    if ($SharedContinuation) {
        if ((Test-DirectFile $statePath) -or (Test-DirectFile $planPath)) {
            throw 'Reconcile competing local and shared continuation files.'
        }
        $owner = [IO.Path]::GetDirectoryName($SharedContinuation)
        if ([IO.Path]::GetFileName($SharedContinuation) -ine 'PLAN.md' -or
            [IO.Path]::GetFullPath($SharedContinuation).StartsWith($project + [IO.Path]::DirectorySeparatorChar, 'OrdinalIgnoreCase')) {
            throw 'Select an absolute shared PLAN.md outside this project.'
        }
        $statePath = [IO.Path]::Combine($owner, 'STATE.md')
        $planPath = [IO.Path]::Combine($owner, 'PLAN.md')
    }

    $null = Get-Command Microsoft.PowerShell.Utility\ConvertFrom-Markdown
    $builder = [Markdig.MarkdownPipelineBuilder]::new()
    $builder.PreciseSourceLocation = $true
    $null = [Markdig.MarkdownExtensions]::UseAutoIdentifiers(
        $builder, [Markdig.Extensions.AutoIdentifiers.AutoIdentifierOptions]::GitHub)
    $pipeline = $builder.Build()
    if (-not (Test-DirectFile $statePath) -or -not (Test-DirectFile $planPath)) {
        $agents = [IO.Path]::Combine($project, 'AGENTS.md')
        if ((Test-DirectFile $statePath) -and (Read-RouteFile $statePath) -match '(?i)https?://|\b(?:tracker|трекер\w*|jira|backlog|бэклог\w*)\b') {
            $route = Get-RouteResult unverified "Check the tracker referenced by $statePath. Keep one queue."
        } elseif (-not $SharedContinuation -and -not $record -and (Test-DirectFile $agents) -and
            [IO.File]::ReadAllText($agents) -match
            '(?im)\b(?:tracker|трекер\w*|jira|linear|backlog|бэклог\w*)\b|https?://\S+/(?:issues|boards|tasks)\b|(?:continue|next|resume|queue|plan|issues|tasks|задач\w*|продолж\w*|следующ\w*|очередь|план)[^\r\n]*(?:https?://|\]\()') {
            $route = Get-RouteResult unverified 'Read back the existing continuation in AGENTS.md before creating any local queue.'
        } else {
            $route = Get-RouteResult conflict "Missing continuation file. Check $statePath and $planPath before seeding."
        }
    } else {
        $route = Test-PlanRoute (Read-RouteFile $statePath) (Read-RouteFile $planPath) $pipeline
    }
    if ($AsObject) { $entry = Test-EntryLinks $project $statePath $planPath $pipeline $route.anchor }
} catch {
    $route = Get-RouteResult unverified "Read back the selected continuation. $($_.Exception.Message)"
}

if ($AsObject) { return [pscustomobject]@{ route = $route; entry = $entry } }
"$($route.status): $($route.detail)"
if ($route.status -eq 'verified') { exit 0 }
if ($route.status -eq 'conflict') { exit 1 }
exit 2
