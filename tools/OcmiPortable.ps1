#Requires -Version 7.0
# The caller validates the store record and owns the device lock. Never run item content.
function Assert-OcmiPortableText([string]$Text) {
    if ($Text -match '\x00|(?<![a-z0-9])[a-z]:[\\/]|\\\\[^\\\s]+\\|file:/{1,3}|(?:^|\s)/(?:Users|home|mnt|Volumes)/' -or
        $Text -match '-----BEGIN [\w ]*PRIVATE KEY-----|\b(?:sk-|gh[pousr]_|github_pat_)[\w-]{12,}|\bAKIA[A-Z0-9]{16}\b' -or
        $Text -match '\b(?:password|passwd|secret|(?:access[_-]?)?token|api[_-]?key|client[_-]?secret|authorization)["'']?\s*[:=]\s*\S|Bearer\s+\S+|https?://[^/\s]+:[^/\s]+@') {
        throw 'Review local paths, binary data or possible credentials before handoff.'
    }
}

function Assert-OcmiPortablePackage($Stream,$Extension) {
    $main=@{'.docx'='word/document.xml';'.xlsx'='xl/workbook.xml';'.pptx'='ppt/presentation.xml'}
    $archive=[IO.Compression.ZipArchive]::new($Stream,'Read',$true)
    try {
        $names=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $total=0L
        $settings=[Xml.XmlReaderSettings]::new()
        $settings.DtdProcessing='Prohibit'
        $settings.XmlResolver=$null
        foreach ($entry in $archive.Entries) {
            $name=$entry.FullName
            $total+=$entry.Length
            if ($total -gt 128MB -or !$names.Add($name) -or $name -match '(^|/)\.{0,2}/|[:\\%]|macro|vba|activeX|embeddings|externalLinks' -or
                $name -notmatch '\.(xml|rels|png|jpe?g|gif)\z') { throw 'Unsupported Office package part or size.' }
            if ($name -notmatch '\.(xml|rels)\z') { continue }
            $part=$entry.Open()
            try {
                $reader=[Xml.XmlReader]::Create($part,$settings)
                try {
                    while ($reader.Read()) {
                        if ($reader.NodeType -eq 'Element') {
                            while ($reader.MoveToNextAttribute()) {
                                if (($reader.LocalName -eq 'TargetMode' -and $reader.Value -ne 'Internal') -or
                                    ($reader.LocalName -eq 'Target' -and $reader.Value -match ':|^//|\\') -or
                                    $reader.Value -match 'macroEnabled|vbaProject|oleObject|activeX') { throw 'Active or external Office content.' }
                                Assert-OcmiPortableText $reader.Value
                            }
                            $null=$reader.MoveToElement()
                        } elseif ($reader.HasValue) { Assert-OcmiPortableText $reader.Value }
                    }
                } finally { $reader.Dispose() }
            } finally { $part.Dispose() }
        }
        foreach ($required in '[Content_Types].xml','_rels/.rels',$main[$Extension]) {
            if (!$archive.GetEntry($required)) { throw 'Incomplete Office package.' }
        }
    } finally { $archive.Dispose() }
}

function Assert-OcmiPortableLinks($Text,$Path,$Files,$Items,$Headings,$Fragments,$Pipeline) {
    $document=[Markdig.Markdown]::Parse($Text,$Pipeline)
    foreach ($node in [Markdig.Syntax.MarkdownObjectExtensions]::Descendants($document)) {
        if ($node -is [Markdig.Syntax.HeadingBlock]) {
            $attrs=[Markdig.Renderers.Html.HtmlAttributesExtensions]::TryGetAttributes($node)
            if ($attrs -and $attrs.Id) { $null=$Headings.Add("$Path#$($attrs.Id)") }
        }
    }
    foreach ($match in [regex]::Matches($Text,'(?i)\bOCMI Sync ID\b[ \t]*(?<id>[\w-]*)(?:[ \t]+\((?<file>[^)\r\n]*)\))?')) {
        $item=$Items[$match.Groups['id'].Value]
        $file=$match.Groups['file']
        if (!$item -or ($file.Success -and !$Files.ContainsKey("$item/$($file.Value)"))) { throw "Broken item link in $Path." }
    }
    # Resolve against inventory only. Never probe a destination supplied by Markdown.
    foreach ($match in [regex]::Matches($Text,'(?m)\]\(\s*([^)]+)\)|^ {0,3}\[[^\]\r\n]+\]:[ \t]*([^\r\n]+)')) {
        $target=($match.Groups[1].Value+$match.Groups[2].Value).Trim() -replace '\s+["''].*["'']$',''
        $target=$target.Trim('<','>')
        if ($target -match '^(https?://|mailto:)') { continue }
        $link=$target.Split('#',2)
        if ($target.StartsWith('#')) {
            $Fragments.Add("$Path#$([uri]::UnescapeDataString($link[1]))")
            continue
        }
        $target=[uri]::UnescapeDataString($link[0])
        if (!$target -or $target -match '^/|[:\\?]') { throw "Unsafe link in $Path." }
        $parts=[Collections.Generic.List[string]]::new()
        $parts.AddRange($Path.Split('/'))
        $parts.RemoveAt($parts.Count-1)
        foreach ($part in $target.Split('/')) {
            if ($part -eq '..') {
                if (!$parts.Count) { throw "Link leaves store in $Path." }
                $parts.RemoveAt($parts.Count-1)
            } elseif ($part -ne '.') { $parts.Add($part) }
        }
        $destination=$parts -join '/'
        if (!$Files.ContainsKey($destination)) { throw "Broken file link in $Path." }
        if ($link.Count -eq 2) { $Fragments.Add("$destination#$([uri]::UnescapeDataString($link[1]))") }
    }
}

function Get-OcmiPortableInventory($Root,$Store) {
    $top=Assert-OcmiPath $Root
    $files=[Collections.Generic.SortedDictionary[string,object]]::new([StringComparer]::Ordinal)
    $dirs=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $items=@{}
    foreach ($section in $Store.sections.Values) {
        $null=$dirs.Add($section)
        if ($section -ne $Store.sections.archive) { $null=$dirs.Add("$($Store.sections.archive)/$section") }
    }
    foreach ($name in 'AGENTS.md','README.md','.ocmi/store.json') { $files.Add($name,$null) }
    foreach ($item in $Store.items) {
        $items.Add($item.id,$item.path)
        if (!$item.files.Count) { throw 'Incomplete item.' }
        foreach ($file in $item.files) {
            $name="$($item.path)/$($file.path)"
            if ($name -match '(?:^|/)\.?(?:cache|backups?|credentials?|secrets?|passwords?|tokens?|bindings?|machine|ToolData|node_modules|base|addons?|packages?|\.git|\.ssh|\.env)(?:[./_-]|$)|(?:^|/)(?:~\$|\.~)|\.(?:part|tmp|bak|partial|exe|ps1|cmd|bat)\.' -or
                ($file.path -notmatch '\.(?:md|txt|csv|docx|xlsx|pptx)$' -and $file.path -cnotin '.ocmi/project.json','.ocmi/facts.json') -or
                ($file.path -match '(^|/)\.ocmi/' -and $file.path -cnotmatch '^\.ocmi/(?:(project|facts)\.json|(?:memory|skills)/.+\.md)$')) {
                throw 'Unsupported personal file or reserved location.'
            }
            $files.Add($name,$file)
        }
    }
    foreach ($name in $files.Keys) {
        while ($name.Contains('/')) {
            $name=$name.Substring(0,$name.LastIndexOf('/'))
            $null=$dirs.Add($name)
        }
    }
    $todo=[Collections.Generic.Stack[string]]::new()
    $todo.Push($top)
    $found=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    while ($todo.Count) {
        foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($todo.Pop())) {
            $path=Assert-OcmiPath $entry
            $name=$path.Substring($top.Length+1).Replace('\','/')
            $attributes=[IO.File]::GetAttributes($path)
            # Offline, temporary, recall-on-open or recall-on-data-access
            if ($attributes -band 0x441100) { throw 'Incomplete or offline content.' }
            if ($attributes -band [IO.FileAttributes]::Directory) {
                if (!$dirs.Contains($name)) { throw 'Unlisted folder.' }
                $todo.Push($path)
            } elseif (!$files.ContainsKey($name) -or !$found.Add($name)) { throw 'Unlisted file.' }
        }
    }
    if ($found.Count -ne $files.Count) { throw 'Incomplete personal inventory.' }
    $null=Get-Command Microsoft.PowerShell.Utility\ConvertFrom-Markdown
    $builder=[Markdig.MarkdownPipelineBuilder]::new()
    $null=[Markdig.MarkdownExtensions]::UseAutoIdentifiers($builder,[Markdig.Extensions.AutoIdentifiers.AutoIdentifierOptions]::GitHub)
    $pipeline=$builder.Build()
    $headings=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $fragments=[Collections.Generic.List[string]]::new()
    $result=[Collections.Generic.List[object]]::new()
    foreach ($name in $files.Keys) {
        $path=Assert-OcmiPath "$top/$name"
        $stream=[IO.File]::Open($path,'Open','Read','None')
        try {
            $hash=(Get-FileHash -InputStream $stream -ErrorAction Stop).Hash.ToLowerInvariant()
            $expected=$files[$name]
            if ($expected -and ($expected.bytes -ne $stream.Length -or $expected.sha256 -cne $hash)) { throw "Changed file $name." }
            $stream.Position=0
            $ext=[IO.Path]::GetExtension($name)
            if ($ext -in '.docx','.xlsx','.pptx') {
                Assert-OcmiPortablePackage $stream $ext
            } else {
                $reader=[IO.StreamReader]::new($stream,[Text.UTF8Encoding]::new($false,$true),$false,4096,$true)
                try { $text=$reader.ReadToEnd() } finally { $reader.Dispose() }
                Assert-OcmiPortableText $text
                if ($ext -eq '.md') { Assert-OcmiPortableLinks $text $name $files $items $headings $fragments $pipeline }
            }
            $result.Add([ordered]@{path=$name;bytes=$stream.Length;sha256=$hash})
        } finally { $stream.Dispose() }
    }
    foreach ($fragment in $fragments) {
        if (!$headings.Contains($fragment)) { throw 'Broken personal Markdown heading link.' }
    }
    return $result
}
