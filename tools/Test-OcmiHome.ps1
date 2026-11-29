[CmdletBinding()]
param(
    [Alias('Home')] [string] $HomePath,
    [string] $Delivery
)

$ErrorActionPreference = 'Stop'
$components = [Collections.Generic.List[object]]::new()
$version = $null
$sourceCommit = $null
$encoding = [Text.UTF8Encoding]::new($false, $true)
$linkPattern = '(?<!\\)\]\(\s*(?<target><[^>\r\n]+>|(?:\\[() ]|\([^()\s]*\)|[^()\s])+)(?:\s+(?:"[^"]*"|''[^'']*''|\([^()]*\)))?\s*\)'
$referencePattern = '(?m)^ {0,3}\[[^\]\r\n]+\]:[ \t]*(?<target><[^>\r\n]+>|\S+)'

function Add-Component($id, $path, $status, $detail) {
    $components.Add([ordered]@{ id = $id; path = $path; status = $status; detail = $detail })
}

function Complete-Check {
    $statuses = $components | ForEach-Object { $_.status }
    $status = 'verified'
    $code = 0
    if ($statuses -contains 'unverified') {
        $status = 'unverified'
        $code = 2
    } elseif ($statuses | Where-Object { $_ -notin @('verified', 'declined', 'notConfigured') }) {
        $status = 'incomplete'
        $code = 1
    }
    $json = [ordered]@{
        status = $status
        scope = 'home'
        home = $HomePath
        version = $version
        sourceCommit = $sourceCommit
        components = $components.ToArray()
    } | ConvertTo-Json -Depth 5
    # Keep JSON portable through Windows PowerShell's console encoding.
    [regex]::Replace($json, '[^\x00-\x7f]', { param($match) '\u{0:x4}' -f [int][char]$match.Value })
    exit $code
}

function Test-RelativePath([string] $path) {
    if ($path -notmatch '\A[^/\\:<>"|?*\x00-\x1f]+(?:/[^/\\:<>"|?*\x00-\x1f]+)*\z') {
        return $false
    }
    foreach ($part in $path.Split('/')) {
        if ($part -match '[. ]$|^(?:CON|PRN|AUX|NUL|COM[1-9\u00b9\u00b2\u00b3]|LPT[1-9\u00b9\u00b2\u00b3])(?:\.|$)') {
            return $false
        }
    }
    return $true
}

function Get-AbsolutePath([string] $path) {
    $path = $path.Replace('/', '\')
    if ($path -notmatch '^[a-zA-Z]:\\') {
        throw 'A fully qualified local drive path is required.'
    }
    $tail = $path.Substring(3).TrimEnd('\')
    if ($tail -and -not (Test-RelativePath ($tail.Replace('\', '/')))) {
        throw 'The path has ambiguous or invalid segments.'
    }
    return [IO.Path]::GetPathRoot($path) + $tail
}

function Test-WithinPath([string] $path, [string] $root) {
    return $path.Equals($root, 'OrdinalIgnoreCase') -or
        $path.StartsWith($root.TrimEnd('\') + '\', 'OrdinalIgnoreCase')
}

function Get-PathKind([string] $path) {
    $current = [IO.Path]::GetPathRoot($path)
    $segments = $path.Substring($current.Length).Split('\', [StringSplitOptions]::RemoveEmptyEntries)
    for ($index = 0; $index -le $segments.Length; $index++) {
        if ($index -gt 0) {
            $current = [IO.Path]::Combine($current, $segments[$index - 1])
        }
        try {
            $attributes = [IO.File]::GetAttributes($current)
        } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException], [IO.DriveNotFoundException] {
            return 'missing'
        } catch {
            return 'unverified'
        }
        if ($attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Device)) {
            return 'redirected'
        }
        if (-not ($attributes -band [IO.FileAttributes]::Directory)) {
            if ($index -lt $segments.Length) {
                return 'blocked'
            }
            return 'file'
        }
    }
    return 'directory'
}

function Read-Text([IO.Stream] $stream) {
    try {
        $reader = [IO.StreamReader]::new($stream, $encoding, $true)
        try {
            return $reader.ReadToEnd().Replace("`r`n", "`n").Replace("`r", "`n")
        } finally {
            $reader.Dispose()
        }
    } finally {
        $stream.Dispose()
    }
}

function Get-StreamHash([IO.Stream] $stream) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '')
    } finally {
        $sha.Dispose()
    }
}

function Get-FileDigest([string] $path) {
    $stream = [IO.File]::OpenRead($path)
    try {
        return Get-StreamHash $stream
    } finally {
        $stream.Dispose()
    }
}

function Get-ArchiveEntry([string] $path) {
    if (-not $entries.ContainsKey($path) -or $entries[$path].FullName -cne $path) {
        throw 'The delivery entry is absent or incorrectly named.'
    }
    return $entries[$path]
}

function ConvertFrom-FlatJson([string] $json) {
    $keys = @([regex]::Matches($json, '(?s)"(?:[^"\\]|\\.)*"(?<key>\s*:)?') |
        Where-Object { $_.Groups['key'].Success })
    $value = $json | ConvertFrom-Json
    if ($json -notmatch '\A\s*\{' -or $keys.Count -ne @($value.PSObject.Properties).Count) {
        throw 'A JSON object with unique fields is required.'
    }
    return $value
}

function Read-Delivery {
    $metadataPath = Join-Path $Delivery 'release.json'
    $sumsPath = Join-Path $Delivery 'SHA256SUMS'
    if ((Get-PathKind $metadataPath) -ne 'file' -or (Get-PathKind $sumsPath) -ne 'file') {
        throw 'release.json and SHA256SUMS must be direct readable files.'
    }
    try {
        $release = ConvertFrom-FlatJson (Read-Text ([IO.File]::OpenRead($metadataPath)))
    } catch {
        throw 'release.json is unreadable or invalid JSON.'
    }
    if ($release.product -isnot [string] -or $release.product -cne 'OCMI' -or $release.version -isnot [string] -or
        $release.version -notmatch '\A(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\z' -or
        $release.sourceCommit -isnot [string] -or $release.sourceCommit -notmatch '\A[0-9a-f]{40}\z' -or
        $release.sha256 -isnot [string] -or $release.sha256 -notmatch '\A[0-9a-f]{64}\z' -or
        $release.archive -isnot [string] -or $release.archive.Contains('/') -or
        $release.archive -notmatch '\.zip\z' -or -not (Test-RelativePath $release.archive)) {
        throw 'release.json has invalid OCMI release identity or archive metadata.'
    }
    $archivePath = Join-Path $Delivery $release.archive
    if ((Get-PathKind $archivePath) -ne 'file') {
        throw 'The release ZIP must be a direct readable file.'
    }
    try {
        $sums = Read-Text ([IO.File]::OpenRead($sumsPath))
    } catch {
        throw 'SHA256SUMS is unreadable.'
    }
    $checksum = [regex]::Match($sums, '\A(?<hash>[0-9a-fA-F]{64}) [ *](?<file>[^\n]+)\n?\z')
    if (-not $checksum.Success -or $checksum.Groups['file'].Value -cne $release.archive -or
        $checksum.Groups['hash'].Value -ne $release.sha256) {
        throw 'SHA256SUMS does not identify the same release ZIP and checksum as release.json.'
    }
    return $release
}

function Read-Manifest {
    try {
        $manifest = Read-Text ((Get-ArchiveEntry 'home-components.json').Open()) | ConvertFrom-Json
    } catch {
        throw 'The release component manifest is absent or invalid JSON.'
    }
    if ($manifest.schemaVersion -isnot [int] -and $manifest.schemaVersion -isnot [long] -or
        $manifest.schemaVersion -ne 1 -or $manifest.components -isnot [array]) {
        throw 'The release component manifest has an unsupported schema.'
    }
    $ids = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $targets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($component in $manifest.components) {
        if ($component.id -isnot [string] -or $component.id -notmatch '\A[a-zA-Z][a-zA-Z0-9_-]*\z' -or
            -not $ids.Add($component.id) -or $component.target -isnot [string] -or
            -not (Test-RelativePath $component.target) -or -not $targets.Add($component.target) -or
            $component.mode -cnotin @('exact', 'managed', 'readme', 'local', 'state') -or
            $component.when -cnotin @('base', 'personal') -or
            $component.sources.en -isnot [string] -or $component.sources.ru -isnot [string] -or
            -not (Test-RelativePath $component.sources.en) -or -not (Test-RelativePath $component.sources.ru)) {
            throw 'The release component manifest contains an invalid or duplicate component.'
        }
        $isPersonalEntry = $component.target -ceq '00_OCMI_Sync/personal/AGENTS.md'
        if (($component.when -ceq 'personal') -ne $isPersonalEntry -or
            ($component.target -like '00_OCMI_Sync/personal/*' -and -not $isPersonalEntry)) {
            throw 'The release component manifest exceeds the personal entry scope.'
        }
        $null = Get-ArchiveEntry $component.sources.en
        $null = Get-ArchiveEntry $component.sources.ru
    }
    foreach ($target in $targets) {
        $ancestor = $target
        while ($ancestor.Contains('/')) {
            $ancestor = $ancestor.Substring(0, $ancestor.LastIndexOf('/'))
            if ($targets.Contains($ancestor)) {
                throw 'The release component manifest assigns a file and directory to the same path.'
            }
        }
    }
    $local = @($manifest.components | Where-Object { $_.mode -ceq 'local' })
    $versionEntry = @($manifest.components | Where-Object { $_.target -ceq 'VERSION.md' })
    if ($local.Count -ne 1 -or $local[0].target -cne 'LOCAL.md' -or
        $versionEntry.Count -ne 1 -or $versionEntry[0].mode -cne 'exact' -or
        $versionEntry[0].sources.en -cne 'VERSION.md' -or $versionEntry[0].sources.ru -cne 'VERSION.md' -or
        -not $targets.Contains('00_OCMI_Sync/personal/AGENTS.md')) {
        throw 'The release component manifest lacks a required home binding.'
    }
    return $manifest.components
}

function Get-RequiredFile($id, [string] $path) {
    $kind = Get-PathKind $path
    switch ($kind) {
        'file' { return $true }
        'missing' { Add-Component $id $path 'missing' 'Required file is absent.' }
        'directory' { Add-Component $id $path 'conflict' 'Expected a file at this path.' }
        'blocked' { Add-Component $id $path 'conflict' 'A parent path is not a directory.' }
        default { Add-Component $id $path 'unverified' 'The file or an ancestor is unreadable or redirects.' }
    }
    return $false
}

function Read-LocalConfiguration([string] $path) {
    $actual = Read-Text ([IO.File]::OpenRead($path))
    $openMarker = '<!-- ocmi-home-config -->'
    $closeMarker = '<!-- /ocmi-home-config -->'
    $fence = [regex]::Match($actual, '(?m)^<!-- ocmi-home-config -->[ \t]*\n[ \t]*```json[ \t]*\n(?<json>[\s\S]*?)\n[ \t]*```[ \t]*\n<!-- /ocmi-home-config -->[ \t]*$')
    if (-not $fence.Success -or [regex]::Matches($actual, [regex]::Escape($openMarker)).Count -ne 1 -or
        [regex]::Matches($actual, [regex]::Escape($closeMarker)).Count -ne 1) {
        throw 'A single marked JSON configuration is required.'
    }
    $config = ConvertFrom-FlatJson $fence.Groups['json'].Value
    $required = @('schemaVersion', 'language', 'home', 'personal', 'toolData', 'toolDataPath')
    if (@($config.PSObject.Properties.Name | Where-Object { $_ -cnotin $required }).Count -ne 0 -or
        @($config.PSObject.Properties).Count -ne $required.Count -or
        ($config.schemaVersion -isnot [int] -and $config.schemaVersion -isnot [long]) -or $config.schemaVersion -ne 1 -or
        $config.language -isnot [string] -or $config.language -cnotin @('en', 'ru') -or
        $config.home -isnot [string] -or $config.personal -isnot [string] -or $config.toolData -isnot [string] -or
        $config.personal -cnotin @('enabled', 'declined', 'notConfigured') -or
        $config.toolData -cnotin @('enabled', 'declined', 'notConfigured') -or
        ($null -ne $config.toolDataPath -and $config.toolDataPath -isnot [string])) {
        throw 'The local configuration has invalid or ambiguous fields.'
    }
    return $config
}

function Get-MarkdownContent([string] $markdown) {
    $fence = $null
    $content = foreach ($line in $markdown.Split("`n")) {
        $marker = [regex]::Match($line, '^ {0,3}(?<fence>`{3,}|~{3,})(?<info>.*)$')
        if ($fence) {
            if ($marker.Success -and $marker.Groups['info'].Value.Trim().Length -eq 0 -and
                $marker.Groups['fence'].Value.StartsWith($fence, 'Ordinal')) {
                $fence = $null
            }
        } elseif ($marker.Success) {
            $fence = $marker.Groups['fence'].Value
        } else {
            $line
        }
    }
    return [regex]::Replace(($content -join "`n"), '<!--[\s\S]*?-->', '')
}

function Get-LinkDestination([string] $target) {
    return [regex]::Replace($target.Trim('<', '>'), '\\([() ])', '$1')
}

function Test-ExternalLink([string] $destination) {
    return ($destination -match '^(?!file:)[a-z][a-z0-9+.-]*:' -and $destination -notmatch '^[a-z]:') -or
        $destination.StartsWith('//', 'Ordinal')
}

function Get-LocalLinkPath([string] $destination, [string] $path) {
    $relative = [Uri]::UnescapeDataString(($destination -split '[#?]', 2)[0])
    if (-not $relative) {
        return $path
    }
    if ($relative -match '(^[/\\]|[\\:])') {
        throw 'A Markdown link is not a relative path inside the selected home.'
    }
    try {
        $combined = [IO.Path]::Combine([IO.Path]::GetDirectoryName($path), $relative.Replace('/', '\'))
        $linkPath = Get-AbsolutePath ([IO.Path]::GetFullPath($combined))
    } catch {
        throw 'A Markdown link has an invalid local path.'
    }
    if (-not (Test-WithinPath $linkPath $HomePath)) {
        throw 'A Markdown link escapes the selected home.'
    }
    return $linkPath
}

function Test-MarkdownHeading([string] $markdown, [string] $fragment) {
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($heading in [regex]::Matches((Get-MarkdownContent $markdown), '(?m)^ {0,3}#{1,6}[ \t]+(?<title>.+)$')) {
        $title = [regex]::Replace($heading.Groups['title'].Value.Trim(), '\s+#+$', '')
        $slug = [regex]::Replace($title.ToLowerInvariant(), '[^\p{L}\p{M}\p{N}\p{Pc}\- ]', '').Replace(' ', '-')
        $unique = $slug
        $count = 0
        while (-not $seen.Add($unique)) {
            $count++
            $unique = "$slug-$count"
        }
        if ($unique -ceq $fragment) {
            return $true
        }
    }
    return $false
}

function Find-LinkProblem([string] $actual, [string] $path) {
    $content = Get-MarkdownContent $actual
    $content = [regex]::Replace($content, '(?<!`)(`+)(?!`)(?:(?!`)[^\n]|`(?!\1))*?\1(?!`)', '')
    $links = @([regex]::Matches($content, $linkPattern)) + @([regex]::Matches($content, $referencePattern))
    foreach ($link in $links) {
        $destination = Get-LinkDestination $link.Groups['target'].Value
        if (Test-ExternalLink $destination) {
            continue
        }
        try {
            $linkPath = Get-LocalLinkPath $destination $path
        } catch {
            return $_.Exception.Message
        }
        if (-not $linkFiles.Contains($linkPath)) {
            if ($linkDirectories.Contains($linkPath) -or
                ($config.personal -ceq 'enabled' -and (Test-WithinPath $linkPath $personalDirectory))) {
                continue
            }
            return "A Markdown link targets an undeclared home path at $linkPath."
        }
        $kind = Get-PathKind $linkPath
        if ($kind -ne 'file') {
            return "A Markdown link target is $kind at $linkPath."
        }
        $parts = $destination.Split('#', 2)
        if ($parts.Length -eq 2 -and $parts[1] -and $markdownTargets.Contains($linkPath)) {
            $markdown = $actual
            if ($linkPath -ne $path) {
                $markdown = Read-Text ([IO.File]::OpenRead($linkPath))
            }
            if (-not (Test-MarkdownHeading $markdown ([Uri]::UnescapeDataString($parts[1])))) {
                return "A Markdown link heading is absent in $linkPath."
            }
        }
    }
}

function Test-ReadmeReference([string] $reference, [string] $path) {
    $paths = foreach ($link in [regex]::Matches($reference, $linkPattern)) {
        $destination = Get-LinkDestination $link.Groups['target'].Value
        if (-not (Test-ExternalLink $destination)) {
            Get-LocalLinkPath $destination $path
        }
    }
    foreach ($guide in @('BOOTSTRAP.md', 'COORDINATOR.md', 'agent-memory.md')) {
        if ($paths -notcontains (Join-Path $HomePath "instructions\$guide")) {
            return $false
        }
    }
    return $true
}

function Test-Layout([string] $path, $names) {
    $kind = Get-PathKind $path
    if ($kind -ne 'directory') {
        if ($kind -eq 'missing') {
            Add-Component 'home-layout' $path 'missing' 'The layout directory is absent.'
        } elseif ($kind -in @('file', 'blocked')) {
            Add-Component 'home-layout' $path 'conflict' 'Expected a layout directory.'
        } else {
            Add-Component 'home-layout' $path 'unverified' 'The layout directory or an ancestor is unreadable or redirects.'
        }
        return
    }
    try {
        $layoutOk = $true
        foreach ($entryPath in [IO.Directory]::EnumerateFileSystemEntries($path)) {
            if (-not $names.Contains([IO.Path]::GetFileName($entryPath))) {
                Add-Component 'home-layout' $entryPath 'conflict' 'Unexpected layout entry needs review.'
                $layoutOk = $false
            }
        }
        if ($layoutOk) {
            Add-Component 'home-layout' $path 'verified' 'Only declared entries are present at this level.'
        }
    } catch {
        Add-Component 'home-layout' $path 'unverified' 'Layout entries could not be read.'
    }
}

function Test-Component($component, [string] $language) {
    $path = Join-Path $HomePath $component.target.Replace('/', '\')
    if (-not (Get-RequiredFile $component.id $path)) {
        return
    }
    try {
        $entry = Get-ArchiveEntry $component.sources.$language
        $addition = ''
        if ($component.mode -ceq 'exact') {
            $stream = $entry.Open()
            try {
                $expectedHash = Get-StreamHash $stream
            } finally {
                $stream.Dispose()
            }
            if ((Get-FileDigest $path) -ne $expectedHash) {
                Add-Component $component.id $path 'stale' 'File bytes differ from the selected release.'
                return
            }
        }
        if ($component.mode -cne 'exact' -or $path.EndsWith('.md', 'OrdinalIgnoreCase')) {
            $actual = Read-Text ([IO.File]::OpenRead($path))
        }
        switch -CaseSensitive ($component.mode) {
            'managed' {
                $expected = (Read-Text ($entry.Open())).TrimEnd("`n")
                if ($actual -cne $expected -and -not $actual.StartsWith($expected + "`n", 'Ordinal')) {
                    Add-Component $component.id $path 'stale' 'The current managed text is absent or has been changed.'
                    return
                }
                $addition = $actual.Substring($expected.Length)
            }
            'readme' {
                # Use Unicode escapes here so Windows PowerShell can read the script as ASCII.
                $reference = '(?m)^(?:Agent reference|\u0421\u043f\u0440\u0430\u0432\u043a\u0430 \u0434\u043b\u044f \u0430\u0433\u0435\u043d\u0442\u0430):.*(?:\n|\z)'
                $expected = Read-Text ($entry.Open())
                $expectedReference = [regex]::Matches($expected, $reference)
                $actualReference = [regex]::Matches($actual, $reference)
                $expectedBody = [regex]::Replace($expected, $reference, '').TrimEnd("`n")
                $actualBody = [regex]::Replace($actual, $reference, '').TrimEnd("`n")
                if ($expectedReference.Count -ne 1 -or $actualReference.Count -ne 1 -or
                    $expectedReference[0].Value.Split(':', 2)[0] -cne $actualReference[0].Value.Split(':', 2)[0] -or
                    ($actualBody -cne $expectedBody -and -not $actualBody.StartsWith($expectedBody + "`n", 'Ordinal'))) {
                    Add-Component $component.id $path 'stale' 'The installed README differs from the release or lacks its agent reference.'
                    return
                }
                if (-not (Test-ReadmeReference $actualReference[0].Value $path)) {
                    Add-Component $component.id $path 'conflict' 'The agent reference must link to the three installed guides.'
                    return
                }
                $addition = $actualBody.Substring($expectedBody.Length)
            }
            'state' {
                $expected = Read-Text ($entry.Open())
                $content = Get-MarkdownContent $actual
                $heading = [regex]::Match($content, '(?m)^#\s+[^\n]+')
                $scaffold = [regex]::Matches($expected, '(?m)^- .+: \[[^\n]+\][ \t]*$')
                $active = $heading.Success -and $heading.Value.TrimEnd() -ceq $expected.Split("`n")[0].TrimEnd() -and
                    $content.Substring($heading.Index + $heading.Length) -match '[\p{L}\p{N}]'
                $lines = $content.Split("`n").TrimEnd()
                if (-not $active -or ($scaffold | Where-Object { $lines -ccontains $_.Value.TrimEnd() })) {
                    Add-Component $component.id $path 'stale' 'Coordinator STATE lacks the selected heading or still contains unfilled scaffolding.'
                    return
                }
            }
        }
        if ((Get-MarkdownContent $addition) -match '(?i)(?<!`)`(?:\.{1,2}[/\\])*system[/\\][^`\r\n]+`(?!`)') {
            Add-Component $component.id $path 'conflict' 'Appended guidance refers to the retired system directory.'
            return
        }
        if ($path.EndsWith('.md', 'OrdinalIgnoreCase') -and $component.mode -cin @('exact', 'managed', 'readme')) {
            $problem = Find-LinkProblem $actual $path
            if ($problem) {
                Add-Component $component.id $path 'conflict' $problem
                return
            }
        }
        Add-Component $component.id $path 'verified' 'Matches the selected release and applicable home checks.'
    } catch {
        Add-Component $component.id $path 'unverified' 'The component or an applicable Markdown target could not be read.'
    }
}

try {
    $HomePath = Get-AbsolutePath $HomePath
    if ((Get-PathKind $HomePath) -ne 'directory') {
        throw 'Home must be an existing readable directory without redirects.'
    }
} catch {
    Add-Component 'home' $HomePath 'unverified' 'Home must be an absolute existing readable directory without redirects.'
    Complete-Check
}

$archiveStream = $null
$zip = $null
try {
    $deliveryCheck = 'Delivery must be an absolute existing readable directory without redirects.'
    $Delivery = Get-AbsolutePath $Delivery
    if ((Get-PathKind $Delivery) -ne 'directory') {
        throw $deliveryCheck
    }
    $deliveryCheck = 'release.json, SHA256SUMS and the declared ZIP must identify the same delivery.'
    try {
        $release = Read-Delivery
    } catch {
        $deliveryCheck = $_.Exception.Message
        throw
    }
    $deliveryCheck = 'The ZIP is unreadable or its SHA-256 differs from the release identity.'
    $archiveStream = [IO.File]::OpenRead((Join-Path $Delivery $release.archive))
    if ((Get-StreamHash $archiveStream) -ne $release.sha256) {
        throw $deliveryCheck
    }
    $deliveryCheck = 'The ZIP has unreadable or ambiguous entries.'
    $archiveStream.Position = 0
    Add-Type -AssemblyName System.IO.Compression
    $zip = [IO.Compression.ZipArchive]::new($archiveStream, [IO.Compression.ZipArchiveMode]::Read, $true)
    $entries = [Collections.Generic.Dictionary[string, IO.Compression.ZipArchiveEntry]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $zip.Entries) {
        if ($entries.ContainsKey($entry.FullName)) {
            throw $deliveryCheck
        }
        $entries.Add($entry.FullName, $entry)
    }
    $deliveryCheck = 'VERSION.md in the ZIP does not establish the selected release version.'
    $versionText = Read-Text ((Get-ArchiveEntry 'VERSION.md').Open())
    $versionLines = [regex]::Matches($versionText, '(?m)^(?<version>[0-9]+\.[0-9]+\.[0-9]+)(?:[ \t].*)?$')
    if ($versionLines.Count -ne 1 -or $versionLines[0].Groups['version'].Value -cne $release.version) {
        throw $deliveryCheck
    }
    $deliveryCheck = 'The running verifier is unreadable or differs from the verifier in the ZIP.'
    $verifierStream = (Get-ArchiveEntry 'tools/Test-OcmiHome.ps1').Open()
    try {
        if ((Get-FileDigest $PSCommandPath) -ne (Get-StreamHash $verifierStream)) {
            throw $deliveryCheck
        }
    } finally {
        $verifierStream.Dispose()
    }
    $deliveryCheck = 'The release component manifest is absent, unreadable or invalid.'
    $manifest = @(Read-Manifest)
    $version = $release.version
    $sourceCommit = $release.sourceCommit
    Add-Component 'delivery' (Join-Path $Delivery $release.archive) 'verified' 'ZIP, version, release metadata and running verifier agree.'
} catch {
    if ($zip) { $zip.Dispose() }
    if ($archiveStream) { $archiveStream.Dispose() }
    Add-Component 'delivery' $Delivery 'unverified' $deliveryCheck
    Complete-Check
}

try {
    $local = $manifest | Where-Object { $_.mode -ceq 'local' }
    $localPath = Join-Path $HomePath $local.target
    $config = $null
    if (Get-RequiredFile $local.id $localPath) {
        try {
            $candidate = Read-LocalConfiguration $localPath
            $boundHome = Get-AbsolutePath $candidate.home
            if ($boundHome -ne $HomePath) {
                Add-Component $local.id $localPath 'conflict' 'The recorded home differs from the selected home.'
            } else {
                $config = $candidate
                Add-Component $local.id $localPath 'verified' 'The configuration binds the selected home and language.'
            }
        } catch {
            Add-Component $local.id $localPath 'unverified' 'A single valid OCMI home configuration is required.'
        }
    }

    $rootNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $sharedNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $linkFiles = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $linkDirectories = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $markdownTargets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $null = $linkDirectories.Add($HomePath)
    foreach ($component in $manifest) {
        $segments = $component.target.Split('/')
        $null = $rootNames.Add($segments[0])
        if ($segments[0] -ceq '00_OCMI_Sync') {
            $null = $sharedNames.Add($segments[1])
        }
        if ($component.when -ceq 'personal' -and $config.personal -cne 'enabled') {
            continue
        }
        $target = Join-Path $HomePath $component.target.Replace('/', '\')
        $null = $linkFiles.Add($target)
        $parent = [IO.Path]::GetDirectoryName($target)
        while ($linkDirectories.Add($parent)) {
            $parent = [IO.Path]::GetDirectoryName($parent)
        }
        if ($component.mode -cin @('exact', 'managed', 'readme') -and $component.target.EndsWith('.md', 'OrdinalIgnoreCase')) {
            $null = $markdownTargets.Add($target)
        }
    }
    Test-Layout $HomePath $rootNames
    Test-Layout (Join-Path $HomePath '00_OCMI_Sync') $sharedNames

    $personalDirectory = Join-Path $HomePath '00_OCMI_Sync\personal'
    $personalPath = Join-Path $personalDirectory 'AGENTS.md'
    if ($null -eq $config) {
        Add-Component 'personal' $personalPath 'unverified' 'The recorded personal choice could not be established.'
        Add-Component 'toolData' $localPath 'unverified' 'The recorded ToolData choice could not be established.'
    }
    foreach ($component in $manifest | Where-Object { $_.when -ceq 'base' -and $_.mode -cne 'local' }) {
        $componentLanguage = $config.language
        if (-not $componentLanguage -and $component.sources.en -ceq $component.sources.ru) {
            $componentLanguage = 'en'
        }
        if ($componentLanguage) {
            Test-Component $component $componentLanguage
        } else {
            $path = Join-Path $HomePath $component.target.Replace('/', '\')
            if (Get-RequiredFile $component.id $path) {
                Add-Component $component.id $path 'unverified' 'The home language could not be established.'
            }
        }
    }
    if ($null -ne $config) {
        if ($config.personal -ceq 'enabled') {
            $personalComponent = $manifest | Where-Object { $_.when -ceq 'personal' }
            Test-Component $personalComponent $config.language
            Add-Component 'personal-choice' $localPath 'verified' 'Personal memory is recorded as enabled.'
        } else {
            $kind = Get-PathKind $personalPath
            if ($kind -eq 'missing') {
                Add-Component 'personal' $personalPath $config.personal 'The recorded choice leaves the personal entry absent.'
            } elseif ($kind -in @('file', 'directory', 'blocked')) {
                Add-Component 'personal' $personalPath 'conflict' "Personal memory is recorded as $($config.personal), but the entry exists or is blocked."
            } else {
                Add-Component 'personal' $personalPath 'unverified' 'The personal entry or an ancestor is unreadable or redirects.'
            }
        }
        if ($config.toolData -ceq 'enabled') {
            $toolPath = $null
            try { $toolPath = Get-AbsolutePath $config.toolDataPath } catch { }
            if (-not $toolPath) {
                Add-Component 'toolData' $localPath 'unverified' 'Enabled ToolData requires an unambiguous absolute path in LOCAL.md.'
            } elseif (Test-WithinPath $toolPath $HomePath) {
                Add-Component 'toolData' $toolPath 'conflict' 'The recorded ToolData path is inside the selected home.'
            } else {
                $kind = Get-PathKind $toolPath
                switch ($kind) {
                    'directory' { Add-Component 'toolData' $toolPath 'verified' 'Directory metadata is readable at the exact path recorded in LOCAL.md.' }
                    'missing' { Add-Component 'toolData' $toolPath 'missing' 'The recorded directory is absent.' }
                    'file' { Add-Component 'toolData' $toolPath 'conflict' 'The recorded path is a file.' }
                    'blocked' { Add-Component 'toolData' $toolPath 'conflict' 'A recorded path ancestor is not a directory.' }
                    default { Add-Component 'toolData' $toolPath 'unverified' 'The recorded directory or an ancestor is unreadable or redirects.' }
                }
            }
        } elseif ($null -ne $config.toolDataPath) {
            Add-Component 'toolData' $localPath 'conflict' "ToolData is recorded as $($config.toolData), but LOCAL.md also names a path."
        } else {
            Add-Component 'toolData' $localPath $config.toolData 'The recorded choice leaves ToolData unbound.'
        }
    }
} catch {
    Add-Component 'home' $HomePath 'unverified' 'The home checks could not be completed.'
} finally {
    $zip.Dispose()
    $archiveStream.Dispose()
}

Complete-Check
