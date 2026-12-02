<#
.SYNOPSIS
Checks ordinary local STATE-to-PLAN heading links in one selected project.
.DESCRIPTION
Supply an absolute local project path. The check reads only its direct
.ocmi/memory/STATE.md and PLAN.md. It accepts inline PLAN.md#heading and
./PLAN.md#heading links to GitHub-style Markdown anchors. It compares a
single explicit BLOCK, BUNDLE or TASK ID when both the link label and
resolved heading name one.

The command prints one line and exits with 0 (matched local links), 1
(missing local memory or a supported link problem), or 2 (unverified).
External paths, trackers and other reference conventions require readback.

.EXAMPLE
pwsh -NoProfile -File ./tools/Test-OcmiMemoryLink.ps1 -ProjectPath 'D:\Projects\Example'
#>

#Requires -Version 7.0
[CmdletBinding()]
param([string] $ProjectPath)

$ErrorActionPreference = 'Stop'

function Assert-DirectEntry([string] $Path, [bool] $Directory) {
    $attributes = [IO.File]::GetAttributes($Path)
    if (($attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Device)) -or
        ([bool] ($attributes -band [IO.FileAttributes]::Directory) -ne $Directory)) {
        throw 'The path contains a redirect or an unexpected entry type.'
    }
}

function Get-PlanId([string] $Text) {
    $ids = @([regex]::Matches($Text, '(?<![\p{L}\p{N}_-])(?:BLOCK|BUNDLE|TASK)-[0-9]{3,}(?![\p{L}\p{N}_-])', 'IgnoreCase') |
        ForEach-Object { $_.Value.ToUpperInvariant() } | Select-Object -Unique)
    if ($ids.Count -eq 1) { $ids[0] }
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

try {
    if (-not $ProjectPath -or -not [IO.Path]::IsPathFullyQualified($ProjectPath) -or
        $ProjectPath -match '(^|[\\/])\.{1,2}($|[\\/])' -or
        ($IsWindows -and ($ProjectPath -notmatch '^[a-zA-Z]:[\\/][^:]*$' -or $ProjectPath -match '[. ]($|[\\/])'))) {
        throw 'Supply an absolute local path to one project.'
    }
    $project = [IO.Path]::GetFullPath($ProjectPath)
    $current = [IO.Path]::GetPathRoot($project)
    if ($IsWindows -and [IO.DriveInfo]::new($current).DriveType -eq 'Network') {
        throw 'Supply a local project path.'
    }
    Assert-DirectEntry $current $true
    foreach ($segment in $project.Substring($current.Length).Split(
        [IO.Path]::DirectorySeparatorChar, [StringSplitOptions]::RemoveEmptyEntries)) {
        $current = [IO.Path]::Combine($current, $segment)
        Assert-DirectEntry $current $true
    }
} catch {
    'unverified: Select an existing absolute local project directory without path redirects.'
    exit 2
}

try {
    foreach ($directory in @('.ocmi', 'memory')) {
        $current = [IO.Path]::Combine($current, $directory)
        Assert-DirectEntry $current $true
    }
    $statePath = [IO.Path]::Combine($current, 'STATE.md')
    $planPath = [IO.Path]::Combine($current, 'PLAN.md')
    Assert-DirectEntry $statePath $false
    Assert-DirectEntry $planPath $false
    $encoding = [Text.UTF8Encoding]::new($false, $true)
    $state = [IO.File]::ReadAllText($statePath, $encoding)
    $plan = [IO.File]::ReadAllText($planPath, $encoding)
} catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
    'incomplete: The selected project is missing .ocmi/memory/STATE.md or PLAN.md.'
    exit 1
} catch {
    'unverified: The project memory paths must be direct, readable Markdown files.'
    exit 2
}

try {
    # The PowerShell utility module loads its bundled Markdown parser.
    $null = Get-Command Microsoft.PowerShell.Utility\ConvertFrom-Markdown
    $builder = [Markdig.MarkdownPipelineBuilder]::new()
    $null = [Markdig.MarkdownExtensions]::UseAutoIdentifiers(
        $builder, [Markdig.Extensions.AutoIdentifiers.AutoIdentifierOptions]::GitHub)
    $pipeline = $builder.Build()
    $planDocument = [Markdig.Markdown]::Parse($plan, $pipeline)
    $stateDocument = [Markdig.Markdown]::Parse($state, $pipeline)

    $headings = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    $customAnchors = $false
    foreach ($node in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($planDocument)) {
        if ($node -is [Markdig.Syntax.HeadingBlock]) {
            $heading = Get-InlineText $node.Inline
            if ($heading -match '\{\s*(?:#|:\s*#)') {
                $customAnchors = $true
                continue
            }
            $anchor = [Markdig.Renderers.Html.HtmlAttributesExtensions]::TryGetAttributes($node).Id
            if ($anchor) { $headings[$anchor] = $heading }
        } elseif (($node -is [Markdig.Syntax.Inlines.HtmlInline] -and $node.Tag -match '\b(?:id|name)\s*=') -or
            ($node -is [Markdig.Syntax.HtmlBlock] -and $node.Lines.ToString() -match '<[a-z][^>]*\b(?:id|name)\s*=')) {
            $customAnchors = $true
        }
    }

    $matched = 0
    $unverified = 0
    $problems = @(foreach ($link in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($stateDocument)) {
        if ($link -isnot [Markdig.Syntax.Inlines.LinkInline] -or $link.IsImage -or
            $link.IsAutoLink -or $link.Reference -or $link.Url -cnotmatch '^(?:\./)?PLAN\.md#(.+)$') {
            continue
        }
        $fragment = [Uri]::UnescapeDataString($Matches[1])
        if ($fragment -notmatch '^[\p{L}\p{M}\p{N}_-]+$') {
            $unverified++
            continue
        }
        if (-not $headings.ContainsKey($fragment)) {
            if ($customAnchors) {
                $unverified++
                continue
            }
            "PLAN.md#$fragment has no matching heading."
            continue
        }
        $labelId = Get-PlanId (Get-InlineText $link)
        $headingId = Get-PlanId $headings[$fragment]
        if ($labelId -and $headingId -and $labelId -cne $headingId) {
            "Label $labelId points to $headingId at PLAN.md#$fragment."
            continue
        }
        $matched++
    })
} catch {
    'unverified: Markdown could not be checked with the available PowerShell parser.'
    exit 2
}

if ($problems.Count) {
    "incomplete: $($problems -join ' ') Other continuation references require readback."
    exit 1
}
if (-not $matched -or $unverified) {
    "unverified: Matched $matched supported local heading link(s). Read STATE and PLAN to confirm the continuation reference."
    exit 2
}
"matched: $matched supported local heading link(s). Other continuation references require readback."
exit 0
