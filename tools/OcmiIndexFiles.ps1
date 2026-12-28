#Requires -Version 7.0
# A walk starts from one verified project. No git process, hooks or file association.
function Get-OcmiIndexIgnoreRules($Context, [string]$Directory, [string]$Relative, $Totals) {
    $ruleFiles = @("$Directory\.gitignore","$Directory\.ocmiignore")
    if ($Relative -eq '.' -and [IO.Directory]::Exists("$Directory\.git")) {
        $ruleFiles += "$Directory\.git\info\exclude"
    }
    foreach ($file in $ruleFiles) {
        $path = Assert-OcmiPath $file
        if (![IO.File]::Exists($path)) { continue }
        if ([IO.FileInfo]::new($path).Length -gt 64KB) { throw 'Oversize ignore file.' }
        $bytes = [IO.File]::ReadAllBytes($path)
        $Totals.ruleBytes += $bytes.Length
        $Totals.ruleHashes.Add($Relative+'|'+[IO.Path]::GetFileName($file)+'|'+(Get-OcmiIndexDigest $bytes))
        $rules = [Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xfeff)
        foreach ($value in ($rules -split '\r?\n')) {
            $line = $value.TrimEnd()
            if (!$line -or $line.StartsWith('#') -or $line.StartsWith('!')) { continue }
            # Never re-include through a negation. More complex syntax needs a
            # narrower, explicitly reviewed scope, not a permissive approximation.
            if ($line.Length -gt 512 -or $line -match '[\\\[\]]') { throw 'Unsupported ignore syntax.' }
            $line = $line.TrimEnd('/')
            $anchor = $line.Contains('/')
            $line = $line.TrimStart('/')
            $pattern = [regex]::Escape($line).Replace('\*\*/','(?:.*/)?').Replace('\*\*','.*').Replace('\*','[^/]*').Replace('\?','[^/]')
            $prefix = if ($Relative -eq '.') { '' } else { [regex]::Escape($Relative) + '/' }
            if (!$anchor) { $prefix += '(?:.*/)?' }
            [regex]::new('^'+$prefix+$pattern+'(?:/|$)', 'IgnoreCase,CultureInvariant',[timespan]::FromMilliseconds(80))
        }
    }
}

function Get-OcmiIndexInventory {
    param($Context, [string]$Only, [string[]]$DomainFiles=@())
    $items = [Collections.Generic.List[object]]::new()
    $gaps = [Collections.Generic.List[object]]::new()
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $totals = [ordered]@{ignored=0;ruleBytes=0;directories=0;ruleHashes=[Collections.Generic.List[string]]::new()}
    $pending = [Collections.Generic.Stack[object]]::new()
    $pending.Push(@{path='.';rules=@()})
    if ($Only) {
        $Only = ConvertTo-OcmiIndexRelative $Context.project $Only
        if (!(Test-OcmiIndexAllowed $Context $Only)) { throw 'Outside the selected sources.' }
    }
    while ($pending.Count) {
        $next = $pending.Pop()
        $parent = $next.path
        $directory = if ($parent -eq '.') { $Context.project } else { "$($Context.project)\$parent" }
        try {
            $directory = Assert-OcmiPath $directory
            if ($parent -ne '.' -and
                ((Test-Path -LiteralPath "$directory\.git") -or (Test-Path -LiteralPath "$directory\.ocmi\project.json"))) {
                $gaps.Add(@{path=$parent;state='nested-project'})
                continue
            }
            $rules = $next.rules + @(Get-OcmiIndexIgnoreRules $Context $directory $parent $totals)
            $totals.directories++
            if ($Only) {
                $tail = if ($parent -eq '.') { $Only } else { $Only.Substring($parent.Length+1) }
                $children = @("$directory\$($tail.Split('/')[0])")
            } else {
                $children = [IO.Directory]::GetFileSystemEntries($directory)
                [array]::Sort($children,[StringComparer]::OrdinalIgnoreCase)
            }
        } catch {
            $gaps.Add(@{path=$parent;state='unavailable-directory-or-rules'})
            continue
        }
        foreach ($child in $children) {
            $name = [IO.Path]::GetFileName($child)
            $rel = if ($parent -eq '.') { $name } else { "$parent/$name" }
            if ($name -in '.gitignore','.ocmiignore','.gitattributes' -or !(Test-OcmiIndexAllowed $Context $rel -Traverse)) {
                $totals.ignored++; continue
            }
            try {
                $skip = $false
                foreach ($rule in $rules) { if ($rule.IsMatch($rel)) { $skip=$true;break } }
                if ($skip) { $totals.ignored++;continue }
                if (!$seen.Add($rel.Normalize())) { $gaps.Add(@{path=$rel;state='ambiguous-name'}); continue }
                if ($seen.Count -gt 20000) {
                    $gaps.Add(@{path='.';state='inventory-limit'});$pending.Clear();break
                }
                $attr = [IO.File]::GetAttributes($child)
                if ($attr -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Device -bor [IO.FileAttributes]::Offline)) {
                    $gaps.Add(@{path=$rel;state='redirected-or-offline'});continue
                }
                if ($attr -band [IO.FileAttributes]::Directory) {
                    $pending.Push(@{path=$rel;rules=$rules});continue
                }
                if (!(Test-OcmiIndexAllowed $Context $rel)) { continue }
                if ($name -match '(?i)(?:\.part(?:ial)?$|\.sync-conflict-|conflicted copy|конфликтующая копия)') {
                    $gaps.Add(@{path=$rel;state='partial-or-conflicted'});continue
                }
                if ($name -match '^(?:\..+|.*\.(?:min\.js|map|lock))$' -and $name -ne '.editorconfig') { $totals.ignored++;continue }
                $info = [IO.FileInfo]::new($child)
                $ext = $info.Extension.ToLowerInvariant()
                $kind = switch -Regex ($ext) {
                    '^\.(md|markdown)$' {'markdown'}
                    '^\.(ps1|psm1|psd1)$' {'powershell'}
                    '^\.(txt|rst|csv|tsv|json|jsonc|xml|yaml|yml|toml|html|css|sql|cs|fs|py|java|kt|swift|rs|cpp|c|go|js|mjs|jsx|ts|tsx|sh|rb|php)$' {'text'}
                    default {'unsupported'}
                }
                if ($rel -in $DomainFiles) { $kind='domain' }
                if ($ext -in '.xlsx','.xlsm' -or $name -match '(?i)\.(?:figma|design|openapi|schema)\.json$') {
                    if ($rel -notin $DomainFiles) { $kind='unsupported' }
                }
                $reason = if ($kind -eq 'unsupported') { 'unsupported' }
                    elseif ($info.Length -gt $(if ($kind -eq 'domain') { 4MB } else { 1MB })) { 'too-large' }
                    elseif ([Ocmi.WindowsPathInspection]::LinkCount($child) -ne 1) { 'multiple-links' }
                    else { 'available' }
                if ($reason -ne 'available') { $gaps.Add(@{path=$rel;state=$reason}) }
                $items.Add([ordered]@{path=$rel;type=$kind;state=$reason;bytes=$info.Length;stamp=$info.LastWriteTimeUtc.Ticks})
            } catch {
                $gaps.Add(@{path=$rel;state='unavailable'})
            }
        }
    }
    if (!$Only) {
        foreach ($requested in $Context.scope) {
            if ($requested -ne '.' -and !$seen.Contains($requested.Normalize())) {
                $gaps.Add(@{path=$requested;state='selected-root-missing-or-ignored'})
            }
        }
    }
    [ordered]@{items=$items.ToArray();gaps=$gaps.ToArray();ignored=$totals.ignored;ruleBytes=$totals.ruleBytes
        directories=$totals.directories;rules=Get-OcmiIndexDigest ([Text.Encoding]::UTF8.GetBytes(($totals.ruleHashes -join "\n")))}
}

function Read-OcmiIndexContent($Context, $Item) {
    if ($Item.state -ne 'available' -or !(Test-OcmiIndexAllowed $Context $Item.path)) { throw 'Unavailable source.' }
    # File names come only from the live allow-listed walk, never from a cache link.
    $path = Assert-OcmiPath "$($Context.project)\$($Item.path)"
    $inputStream = [IO.File]::Open($path,'Open','Read','Read')
    try {
        if ($inputStream.Length -ne $Item.bytes -or $inputStream.Length -gt 4MB) { throw 'Source changed while opening.' }
        $reader = [IO.BinaryReader]::new($inputStream)
        $bytes = $reader.ReadBytes([int]$inputStream.Length)
    } finally { $inputStream.Dispose() }
    $digest = Get-OcmiIndexDigest $bytes
    if ($Item.type -eq 'domain') { return @{hash=$digest;data=$bytes} }
    $text = [Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xfeff)
    if ($text.Contains([char]0)) { throw 'Not UTF-8 text.' }
    return @{hash=$digest;text=$text}
}

function Get-OcmiIndexRole([string]$Path, [string]$Title) {
    if ($Path -match '(?:^|/)(?:archive|history|examples?|samples?|fixtures?)(?:[/.-]|$)' -or
        $Title -match '^(?:archive|history|example|sample|архив|история|пример)(?:\b|$)') { return 'historical-or-example' }
    if ($Path -match '(?:^|/)DECISIONS\.md$') { return 'decision' }
    if ($Path -match '(?:^|/)(?:STATE|PLAN|AGENTS)\.md$') { return 'current' }
    if ($Title -match '\b(?:release[d]?|выпуск)\s+v?\d+\.\d+') { return 'release' }
    return 'source'
}

function New-OcmiIndexTextRecord([string]$Path, [string]$Type, [string]$Text) {
    $headings = [Collections.Generic.List[object]]::new()
    $links = [Collections.Generic.List[object]]::new()
    $ids = [Collections.Generic.List[object]]::new()
    $lines = $Text -split '\r\n|\n|\r'
    $active = [Collections.Generic.Stack[object]]::new()
    if ($Type -eq 'markdown') {
        if (!$script:ocmiIndexMarkdown) {
            $null = Get-Command Microsoft.PowerShell.Utility\ConvertFrom-Markdown
            $builder = [Markdig.MarkdownPipelineBuilder]::new()
            $builder.PreciseSourceLocation=$true
            $null = [Markdig.MarkdownExtensions]::UseAutoIdentifiers($builder,[Markdig.Extensions.AutoIdentifiers.AutoIdentifierOptions]::GitHub)
            $script:ocmiIndexMarkdown=$builder.Build()
        }
        $doc = [Markdig.Markdown]::Parse($Text,$script:ocmiIndexMarkdown)
        foreach ($node in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($doc)) {
            if ($node -is [Markdig.Syntax.HeadingBlock]) {
                while ($active.Count -and $active.Peek().level -ge $node.Level) {
                    $active.Pop().end = $node.Line
                }
                $attrs = [Markdig.Renderers.Html.HtmlAttributesExtensions]::TryGetAttributes($node)
                $title = $lines[$node.Line].TrimStart('#',' ').Trim()
                $role = Get-OcmiIndexRole $Path $title
                if ($active.Count -and $active.Peek().role -in 'historical-or-example','release') { $role=$active.Peek().role }
                $h = [ordered]@{title=$title;anchor=$attrs.Id;level=$node.Level;start=$node.Line+1;end=$lines.Count;role=$role}
                $headings.Add($h)
                $active.Push($h)
            } elseif ($node -is [Markdig.Syntax.Inlines.LinkInline] -and !$node.IsImage) {
                $url=[string]$node.Url
                $kind = if ($url -match '^(?:[a-z][a-z0-9+.-]*:|[/\\])') {'external'} else {'relative'}
                # Keep external addresses out of the derived store, including credentials and query strings.
                $target = if ($kind -eq 'relative') { ($url -split '\?',2)[0] } else { $null }
                $links.Add([ordered]@{line=$node.Line+1;kind=$kind;target=$target})
            }
        }
    }
    if ($Type -ne 'powershell') {
        for ($i=0; $i -lt $lines.Count; $i++) {
            foreach ($hit in [regex]::Matches($lines[$i],'(?<![\p{L}\d_-])[\p{Lu}][\p{Lu}\d_]{1,23}-\d+[\p{L}\d.-]*(?![\p{L}\d_-])')) {
                $ids.Add([ordered]@{id=$hit.Value.TrimEnd('.');line=$i+1})
            }
        }
    }
    [ordered]@{role=Get-OcmiIndexRole $Path '';lines=$lines.Count;headings=$headings.ToArray();ids=$ids.ToArray();links=$links.ToArray()}
}

function Get-OcmiIndexPassage {
    param($Context, [string]$Path, [string]$Anchor, [int]$Line=1, [int]$EndLine=0)
    $inv = Get-OcmiIndexInventory $Context -Only $Path
    if ($inv.items.Count -ne 1 -or $inv.items[0].state -ne 'available') { throw 'No readable passage in the selected sources.' }
    $item=$inv.items[0]
    $content = Read-OcmiIndexContent $Context $item
    $lines = $content.text -split '\r\n|\n|\r'
    if ($Anchor) {
        $parsed = New-OcmiIndexTextRecord $item.path $item.type $content.text
        $section = @($parsed.headings | Where-Object anchor -CEQ $Anchor)
        if ($section.Count -ne 1) { throw 'Missing or ambiguous section.' }
        $Line=$section[0].start; $EndLine=$section[0].end
    }
    if (!$EndLine) { $EndLine=$lines.Count }
    if ($Line -lt 1 -or $EndLine -lt $Line -or $EndLine -gt $lines.Count) { throw 'Invalid passage range.' }
    [ordered]@{path=$item.path;hash=$content.hash;start=$Line;end=$EndLine;text=($lines[($Line-1)..($EndLine-1)] -join "`n")}
}
