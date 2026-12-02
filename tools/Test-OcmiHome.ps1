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
    } elseif ($statuses | Where-Object { $_ -notin @('verified', 'declined', 'disabled', 'notConfigured') }) {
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
    $rows = @($manifest.components) + @(Read-QualityComponents)
    foreach ($component in $rows) {
        if (-not (Register-Component $component $ids $targets '\A[a-zA-Z][a-zA-Z0-9_-]*\z') -or
            $component.mode -cnotin @('exact', 'managed', 'readme', 'local', 'state') -or
            $component.when -cnotin @('base', 'personal') -or
            -not (Test-ComponentPath $component.sources.en) -or -not (Test-ComponentPath $component.sources.ru)) {
            throw 'The release component manifest contains an invalid or duplicate component.'
        }
        $isPersonalEntry = $component.target -ceq '00_OCMI_Sync/personal/AGENTS.md'
        if (($component.when -ceq 'personal') -ne $isPersonalEntry -or
            ($component.target -like '00_OCMI_Sync/personal/*' -and -not $isPersonalEntry)) {
            throw 'The release component manifest exceeds the personal entry scope.'
        }
        Assert-ComponentSources $component
    }
    Assert-ComponentTargets $targets 'The release component manifest assigns a file and directory to the same path.'
    $local = @($rows | Where-Object { $_.mode -ceq 'local' })
    $versionEntry = @($rows | Where-Object { $_.target -ceq 'VERSION.md' })
    if ($local.Count -ne 1 -or $local[0].target -cne 'LOCAL.md' -or
        $versionEntry.Count -ne 1 -or $versionEntry[0].mode -cne 'exact' -or
        $versionEntry[0].sources.en -cne 'VERSION.md' -or $versionEntry[0].sources.ru -cne 'VERSION.md' -or
        -not $targets.Contains('00_OCMI_Sync/personal/AGENTS.md')) {
        throw 'The release component manifest lacks a required home binding.'
    }
    return $rows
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

function Read-HomeAddonSelection([string] $path, [string] $id, [string] $language) {
    $kind = Get-PathKind $path
    if ($kind -ceq 'missing') { return $null }
    if ($kind -cne 'file') { throw 'The selection is blocked, redirected or unreadable.' }

    $record = ConvertFrom-FlatJson (Read-Text ([IO.File]::OpenRead($path)))
    $fields = @('schemaVersion', 'id', 'scope', 'enabled', 'version', 'language', 'generation', 'bindingPath')
    $names = @($record.PSObject.Properties.Name)
    if ($names.Count -ne $fields.Count -or @($names | Where-Object { $_ -cnotin $fields }).Count -or
        ($record.schemaVersion -isnot [int] -and $record.schemaVersion -isnot [long]) -or $record.schemaVersion -ne 1 -or
        $record.id -isnot [string] -or $record.id -cne $id -or $record.scope -isnot [string] -or $record.scope -cne 'home' -or
        $record.enabled -isnot [bool] -or $record.language -isnot [string] -or $record.language -cnotin @('en', 'ru') -or
        ($record.enabled -and $record.language -cne $language)) {
        throw 'The selection has invalid fields, scope or language.'
    }
    if ($null -eq $record.version -and $null -eq $record.generation) {
        if ($record.enabled -or $null -ne $record.bindingPath) { throw 'An uninstalled selection must be a decline.' }
    } else {
        $parsedVersion = $null
        if ($record.version -isnot [string] -or
            $record.version -cnotmatch '\A(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\z' -or
            -not [version]::TryParse($record.version, [ref] $parsedVersion) -or
            $record.generation -isnot [string] -or $record.generation -cnotmatch '\A[0-9a-f]{64}\z') {
            throw 'The selection has an invalid version or generation.'
        }
    }
    if ($null -ne $record.bindingPath -and ($id -ceq 'personal-memory' -or $record.bindingPath -isnot [string] -or
            (Get-AbsolutePath $record.bindingPath) -cne $record.bindingPath)) {
        throw 'The selection has an invalid directory binding.'
    }
    return $record
}

function Get-HomeAddonChoice([string] $id, [string] $legacy, [string] $language) {
    $source = "addons/$id/addon.json"
    $path = Join-Path $HomePath "skills/addons/$id/selection.json"
    $choice = [pscustomobject]@{
        native = $entries.ContainsKey($source); valid = $true; path = $path; status = $legacy; record = $null; pending = $false
    }
    if (-not $choice.native) { return $choice }
    try {
        $null = Get-ArchiveEntry $source
        $choice.record = Read-HomeAddonSelection $path $id $language
        if ($null -eq $choice.record) { $choice.pending = $legacy -cne 'notConfigured' }
        elseif ($choice.record.enabled) { $choice.status = 'enabled' }
        elseif ($null -eq $choice.record.generation) { $choice.status = 'declined' }
        else { $choice.status = 'disabled' }
    } catch {
        $choice.valid = $false
        $choice.status = $null
        Add-Component "$id-selection" $path 'unverified' $_.Exception.Message
    }
    return $choice
}

function Add-MigrationPending($choice, [string] $id) {
    if ($choice.pending -and $components[$components.Count - 1].status -cin @('verified', 'declined')) {
        Add-Component "$id-selection" $choice.path 'migrationPending' 'Run a preserving home update to migrate the existing choice.'
    }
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
                ($personal.status -ceq 'enabled' -and (Test-WithinPath $linkPath $personalDirectory))) {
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
    $helperPath = Join-Path $PSScriptRoot 'OcmiDelivery.ps1'
    $libraryStream = [IO.File]::OpenRead($helperPath)
    try {
        if ((Get-FileHash -InputStream $libraryStream -Algorithm SHA256).Hash -ne 'E21E9F5EB341DB3B7ADBD581C2FD634BF78936C07A0D365AF82FC4514C0D7A18') {
            throw 'The release delivery helper differs from the expected implementation.'
        }
        . $helperPath
    } finally { $libraryStream.Dispose() }
} catch {
    Add-Component 'delivery' $Delivery 'unverified' $_.Exception.Message
    Complete-Check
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

$zip = $null
try {
    $package = Open-OcmiDelivery $Delivery $PSCommandPath
    $zip = $package.zip
    $release = $package.release
    $entries = $package.entries
    $manifest = @(Read-Manifest)
    $version = $release.version
    $sourceCommit = $release.sourceCommit
    Add-Component 'delivery' (Join-Path $Delivery $release.archive) 'verified' 'ZIP, version, release metadata and running verifier agree.'
} catch {
    if ($zip) { $zip.Dispose() }
    Add-Component 'delivery' $Delivery 'unverified' $_.Exception.Message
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

    $personal = $null
    $toolData = $null
    if ($config) {
        $personal = Get-HomeAddonChoice 'personal-memory' $config.personal $config.language
        $toolData = Get-HomeAddonChoice 'tooldata' $config.toolData $config.language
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
        if ($component.when -ceq 'personal' -and $personal.status -cne 'enabled') {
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
    if ($personal.valid) {
        if ($personal.status -ceq 'enabled') {
            $personalComponent = $manifest | Where-Object { $_.when -ceq 'personal' }
            Test-Component $personalComponent $config.language
            if ($personal.record) {
                Add-Component 'personal-choice' $personal.path 'verified' 'Personal memory is recorded as enabled in its selection.'
            } elseif (-not $personal.pending) {
                Add-Component 'personal-choice' $localPath 'verified' 'Personal memory is recorded as enabled.'
            }
        } elseif ($personal.record) {
            Add-Component 'personal' $personal.path $personal.status 'Personal memory is inactive. Retained data and entry are outside this check.'
        } else {
            $kind = Get-PathKind $personalPath
            if ($kind -eq 'missing') {
                Add-Component 'personal' $personalPath $personal.status 'The recorded choice leaves the personal entry absent.'
            } elseif ($kind -in @('file', 'directory', 'blocked')) {
                Add-Component 'personal' $personalPath 'conflict' "Personal memory is recorded as $($personal.status), but the entry exists or is blocked."
            } else {
                Add-Component 'personal' $personalPath 'unverified' 'The personal entry or an ancestor is unreadable or redirects.'
            }
        }
        Add-MigrationPending $personal 'personal-memory'
    }
    if ($toolData.valid) {
        $binding = $config.toolDataPath
        if ($toolData.record) { $binding = $toolData.record.bindingPath }
        if ($toolData.status -ceq 'enabled') {
            $toolPath = $null
            try { $toolPath = Get-AbsolutePath $binding } catch { }
            if (-not $toolPath) {
                if ($toolData.record) { Add-Component 'toolData' $toolData.path 'unverified' 'Enabled ToolData requires its recorded absolute directory binding.' }
                else { Add-Component 'toolData' $localPath 'unverified' 'Enabled ToolData requires an unambiguous absolute path in LOCAL.md.' }
            } elseif (Test-WithinPath $toolPath $HomePath) {
                Add-Component 'toolData' $toolPath 'conflict' 'The recorded ToolData path is inside the selected home.'
            } elseif ($toolData.native -and ((Test-WithinPath $HomePath $toolPath) -or
                    (Test-WithinPath $toolPath (Get-AbsolutePath $Delivery)) -or (Test-WithinPath (Get-AbsolutePath $Delivery) $toolPath))) {
                Add-Component 'toolData' $toolPath 'conflict' 'The recorded ToolData directory overlaps the selected home or delivery.'
            } else {
                $kind = Get-PathKind $toolPath
                switch ($kind) {
                    'directory' {
                        if ($toolData.record) { Add-Component 'toolData' $toolPath 'verified' 'Directory metadata is readable at the exact path in the add-on selection.' }
                        else { Add-Component 'toolData' $toolPath 'verified' 'Directory metadata is readable at the exact path recorded in LOCAL.md.' }
                    }
                    'missing' { Add-Component 'toolData' $toolPath 'missing' 'The recorded directory is absent.' }
                    'file' { Add-Component 'toolData' $toolPath 'conflict' 'The recorded path is a file.' }
                    'blocked' { Add-Component 'toolData' $toolPath 'conflict' 'A recorded path ancestor is not a directory.' }
                    default { Add-Component 'toolData' $toolPath 'unverified' 'The recorded directory or an ancestor is unreadable or redirects.' }
                }
            }
        } elseif ($toolData.record) {
            Add-Component 'toolData' $toolData.path $toolData.status 'ToolData is inactive. Its retained directory binding was not probed.'
        } elseif ($null -ne $binding) {
            Add-Component 'toolData' $localPath 'conflict' "ToolData is recorded as $($toolData.status), but LOCAL.md also names a path."
        } else {
            Add-Component 'toolData' $localPath $toolData.status 'The recorded choice leaves ToolData unbound.'
        }
        Add-MigrationPending $toolData 'tooldata'
    }
} catch {
    Add-Component 'home' $HomePath 'unverified' 'The home checks could not be completed.'
} finally {
    $zip.Dispose()
}

Complete-Check
