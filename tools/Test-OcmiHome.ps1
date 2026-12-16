[CmdletBinding()]
param(
    [Alias('Home')] [string] $HomePath,
    [string] $Delivery,
    [ValidateSet('Verify','Preview','Update','Recover')] [string] $Mode = 'Verify',
    [string] $BackupPath,
    [string] $OperationId,
    [string] $PreviousDelivery,
    [string] $PlanHash
)

$ErrorActionPreference = 'Stop'
$projection = @{}
$recordedRelease = $null
$operation = [ordered]@{
    mode = $Mode; planHash = $null; backup = $null; changed = 0; changes = @(); error = $null
}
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
    $result = [ordered]@{
        status = $status
        scope = 'home'
        home = $HomePath
        version = $version
        sourceCommit = $sourceCommit
        components = $components.ToArray()
    }
    if ($Mode -ne 'Verify') {
        if ($code -eq 0) {
            $result.status = @{Preview = 'ready'; Update = 'updated'; Recover = 'recovered'}[$Mode]
        }
        $result += $operation
    }
    if ($Mode -eq 'Verify') {
        $result.recordedRelease = $recordedRelease
        $result.archiveSHA256 = $release.sha256
    }
    $json = $result | ConvertTo-Json -Depth 5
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

# Preview runs the verifier over proposed bytes without creating a shadow installation.
function Read-HomeText([string] $path) {
    if ($projection.ContainsKey($path)) {
        return Read-Text ([IO.MemoryStream]::new($projection[$path], $false))
    }
    return Read-Text ([IO.File]::OpenRead($path))
}

function Get-RequiredFile($id, [string] $path) {
    if ($projection.ContainsKey($path)) { return $true }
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

function Get-HomeAddonChoice([string] $id) {
    try {
        $null = Get-ArchiveEntry "addons/$id/addon.json"
        return Get-OcmiHomeChoice $HomePath $config $id
    } catch {
        Add-Component "$id-selection" (Join-Path $HomePath "skills/addons/$id/selection.json") 'unverified' $_.Exception.Message
        return $null
    }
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
        $private = $personal.status -ceq 'enabled' -and (Test-WithinPath $linkPath $personalDirectory) -and
            $linkPath -ne $personalPath
        $extension = $false
        foreach ($root in $extensions) {
            if (Test-WithinPath $linkPath $root) { $extension = $true; break }
        }
        $directory = $linkDirectories.Contains($linkPath)
        if (-not ($linkFiles.Contains($linkPath) -or $directory -or $private -or $extension)) {
            return "A Markdown link targets an undeclared or inactive home path at $linkPath."
        }
        $kind = Get-PathKind $linkPath
        if ($projection.ContainsKey($linkPath)) { $kind = 'file' }
        elseif ($kind -eq 'missing' -and $directory -and $projection.Count) { $kind = 'directory' }
        $parts = $destination.Split('#', 2)
        $fragment = $parts.Length -eq 2 -and $parts[1]
        if ($kind -eq 'directory' -and ($directory -or $private -or $extension) -and -not $fragment) { continue }
        if ($kind -ne 'file' -or $directory) {
            return "A Markdown link target is $kind at $linkPath."
        }
        if ($fragment) {
            if ($private -or -not $linkPath.EndsWith('.md', 'OrdinalIgnoreCase')) {
                return "The linked heading needs separate review at $linkPath."
            }
            $markdown = $actual
            if ($linkPath -ne $path) {
                $markdown = Read-HomeText $linkPath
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

function Test-HomeRelease([string] $text, [string] $path, $release) {
    $versionPattern = '(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)'
    # The second label is the previous Russian LOCAL.md template's active release line.
    $legacyLabel = '(?:Active release|\u0414\u0435\u0439\u0441\u0442\u0432\u0443\u044e\u0449\u0438\u0439 \u0440\u0435\u043b\u0438\u0437)'
    $content = Get-MarkdownContent $text
    $legacyNotes = [regex]::Matches($content, "(?im)^ {0,3}[-+*][ \t]+$legacyLabel[ \t]*:[^\n]*$")
    $markerName = 'ocmi-home-release'
    $markerCount = [regex]::Matches($text, '(?i)<!--\s*/?\s*ocmi-home-release\b').Count

    if ($markerCount) {
        if ($markerCount -ne 2 -or $legacyNotes.Count) {
            Add-Component 'home-release' $path 'unverified' 'Conflicting or incomplete active release markers or notes.'
            return
        }
        # The opening marker must sit in the document, outside any example fence or comment.
        $opening = '(?m)^<!-- ocmi-home-release -->[ \t]*$'
        $probe = '(?m)^ocmi-home-release$'
        $withOpening = Get-MarkdownContent ([regex]::Replace($text, $opening, $markerName))
        if ([regex]::Matches($withOpening, $probe).Count -ne 1 + [regex]::Matches($content, $probe).Count) {
            Add-Component 'home-release' $path 'unverified' 'The marked home release record is misplaced or malformed.'
            return
        }
        try {
            $identity = Read-OcmiPlacementBlock $text $markerName
        } catch {
            Add-Component 'home-release' $path 'unverified' 'The marked home release record is malformed or ambiguous.'
            return
        }
        if (-not (Test-OcmiPlacementRecord $identity @('schemaVersion', 'version', 'tag', 'sourceCommit', 'sha256')) -or
            $identity.version -isnot [string] -or $identity.version -cnotmatch "\A$versionPattern\z" -or
            $identity.tag -isnot [string] -or $identity.tag -cnotmatch "\Av$versionPattern\z" -or
            $identity.sourceCommit -isnot [string] -or $identity.sourceCommit -notmatch '\A[0-9a-f]{40}\z' -or
            $identity.sha256 -isnot [string] -or $identity.sha256 -notmatch '\A[0-9a-f]{64}\z') {
            Add-Component 'home-release' $path 'unverified' 'The marked home release record has invalid schema or fields.'
            return
        }
    } else {
        if ($legacyNotes.Count -ne 1) {
            $reason = if ($legacyNotes.Count) { 'Multiple active legacy release notes.' } else { 'The active home release record is missing.' }
            Add-Component 'home-release' $path 'unverified' $reason
            return
        }
        $legacyPattern = "\A- ${legacyLabel}: (?<version>$versionPattern), (?<tag>v$versionPattern), " +
            '(?<sourceCommit>[0-9a-fA-F]{40}), (?<sha256>[0-9a-fA-F]{64})[ \t]*\z'
        $legacy = [regex]::Match($legacyNotes[0].Value, $legacyPattern)
        if (-not $legacy.Success -or $legacy.Groups['tag'].Value -cne ('v' + $legacy.Groups['version'].Value)) {
            Add-Component 'home-release' $path 'unverified' 'The legacy active release note is incomplete or ambiguous.'
            return
        }
        $identity = @{
            version = $legacy.Groups['version'].Value
            tag = $legacy.Groups['tag'].Value
            sourceCommit = $legacy.Groups['sourceCommit'].Value
            sha256 = $legacy.Groups['sha256'].Value
        }
    }

    $expected = [ordered]@{
        version = $release.version
        tag = 'v' + $release.version
        sourceCommit = $release.sourceCommit
        sha256 = $release.sha256
    }
    if ($Mode -eq 'Verify') {
        $script:recordedRelease = [ordered]@{
            version = $identity.version; tag = $identity.tag
            sourceCommit = $identity.sourceCommit; sha256 = $identity.sha256
        }
    }
    $different = @($expected.Keys | Where-Object { $identity.$_ -ine $expected[$_] })
    if ($different.Count) {
        Add-Component 'home-release' $path 'stale' ('Fields differ from selected delivery: ' + ($different -join ', ') + '.')
    } elseif (-not $markerCount) {
        Add-Component 'home-release' $path 'migrationPending' 'The legacy note matches the delivery and needs migration to the marked home release record.'
    } else {
        Add-Component 'home-release' $path 'verified' 'The active home release record matches the selected delivery.'
    }
}

function Find-CoordinatorProblem([string] $actual, [string] $expected) {
    $content = Get-MarkdownContent $actual
    $content = [regex]::Replace($content, '<!--[\s\S]*\z', '')
    $heading = [regex]::Match($content, '(?m)^# [^\n]+').Value.TrimEnd()
    if ($heading -cne $expected.Split("`n")[0].TrimEnd()) {
        return 'Coordinator STATE lacks the selected heading.'
    }

    # Read the fields shared by both release templates to keep this script ASCII.
    $fields = [regex]::Matches($expected, '(?m)^- (?<label>[^:\n]+): \[[^\n]+\][ \t]*$')
    if ($fields.Count -ne 7) {
        return 'The release coordinator STATE template lacks the expected fields.'
    }
    $currentWork = $fields[3].Groups['label'].Value
    $shortCurrentWork = ($currentWork -split ' / ', 2)[0]
    $operations = $fields[4].Groups['label'].Value
    $nextStep = $fields[6].Groups['label'].Value
    $joiner = if ($shortCurrentWork -eq 'Current work') { ' and ' } else { ' ' + [char]0x0438 + ' ' }
    $shortOperations = ($operations -split ' ', 2)[1]
    $combinedLabels = @(
        if ($shortCurrentWork -eq 'Current work') { 'Current work and owned operations' }
        $shortCurrentWork + $joiner + $operations.ToLowerInvariant()
        $shortCurrentWork + $joiner + $shortOperations
    )
    $templateLabels = $fields | ForEach-Object { $_.Groups['label'].Value }

    $hasCurrentWork = $false
    $hasOperations = $false
    $hasNextStep = $false
    $placeholder = '^(?:\[[^\[\]]*\]|\{\{?.*?\}\}?|<[^>]*>|(?:active|pending|tbd|todo|placeholder|unknown|fill in|\u0430\u043a\u0442\u0438\u0432\u043d\u043e|\u043d\u0435\u0438\u0437\u0432\u0435\u0441\u0442\u043d\u043e)[.!? ]*)$'
    $noAction = '^(?:none|n/a|stop|\u043d\u0435\u0442)[.!? ]*$'
    $entries = [regex]::Matches($content, '(?m)^ {0,3}(?:[-+*][ \t]+)?(?<label>[^:\s][^:\n]*):[ \t]*(?<value>[^\n]*)$')
    foreach ($entry in $entries) {
        $label = $entry.Groups['label'].Value.Trim().Trim('*', '_')
        $isCombined = $label -in $combinedLabels
        $isCurrentWork = $label -in @($currentWork, $shortCurrentWork)
        if (-not $isCombined -and -not $isCurrentWork -and $label -notin $templateLabels) {
            continue
        }
        $value = $entry.Groups['value'].Value.Trim(' ', "`t", '*', '_', '`')
        if ($value -notmatch '[\p{L}\p{N}]' -or $value -match $placeholder) {
            return 'Coordinator STATE contains an empty or placeholder field.'
        }
        if ((($isCurrentWork -or $isCombined) -and $hasCurrentWork) -or
            (($label -eq $operations -or $isCombined) -and $hasOperations) -or
            ($label -eq $nextStep -and ($hasNextStep -or $value -match $noAction))) {
            return 'Coordinator STATE has conflicting fields or lacks a concrete next step.'
        }
        if ($isCurrentWork -or $isCombined) {
            $hasCurrentWork = $true
        }
        if ($label -eq $operations -or $isCombined) {
            $hasOperations = $true
        }
        if ($label -eq $nextStep) {
            $hasNextStep = $true
        }
    }

    if (-not $hasCurrentWork -or -not $hasOperations -or -not $hasNextStep) {
        return 'Coordinator STATE must record current work or STOP, owned active operations, and a next step.'
    }
}

function Add-HomeTarget([string] $target) {
    $null = $linkFiles.Add($target)
    $parent = [IO.Path]::GetDirectoryName($target)
    while ($linkDirectories.Add($parent)) {
        $parent = [IO.Path]::GetDirectoryName($parent)
    }
}

function Test-HomeLayout {
    # Only list the immediate children of manifest-owned directories.
    foreach ($directory in $linkDirectories) {
        if ($directory -eq $personalDirectory -or $directory -in $addonContainers -or
            (Get-PathKind $directory) -ne 'directory') { continue }
        try {
            foreach ($item in [IO.Directory]::EnumerateFileSystemEntries($directory)) {
                if ($linkFiles.Contains($item) -or $linkDirectories.Contains($item) -or
                    $item -eq $personalDirectory -or $item -eq $addonStore) { continue }
                if ($item -in $extensions -and (Get-PathKind $item) -eq 'directory') { continue }
                Add-Component 'home-layout' $item 'conflict' 'Unexpected entry in a managed directory. Preserve for review.'
            }
        } catch {
            Add-Component 'home-layout' $directory 'unverified' 'Cannot list this managed directory.'
        }
    }
    if ('home-layout' -notin $components.id) {
        Add-Component 'home-layout' $HomePath 'verified' 'No unexpected entries in the inspected base directories.'
    }
}

function Test-SelectedGeneration($record, [string] $directory) {
    $id = $record.id
    $root = Join-Path $directory "versions/$($record.generation)"
    $componentId = "$id-generation"
    $path = Join-Path $root 'addon.json'
    if (-not (Get-RequiredFile $componentId $path)) { return }
    try {
        $manifest = Read-OcmiAddonManifest -id $id -installedText (Read-Text ([IO.File]::OpenRead($path)))
        if ($manifest.scope -cne 'home' -or $manifest.version -cne $record.version) {
            Add-Component $componentId $path 'conflict' 'The installed manifest disagrees with the selected scope or version.'
            return
        }
        # Hash in the same order as Connect, independent of the catalog in this base delivery.
        $targets = @('addon.json', 'README.md') + @($manifest.files | ForEach-Object { "files/$($_.target)" })
        $files = foreach ($target in $targets) {
            $path = Join-Path $root $target
            if (-not (Get-RequiredFile $componentId $path)) { return }
            [pscustomobject]@{ target = $target; digest = Get-FileDigest $path }
        }
        if ((Get-AddonGeneration $files $record.language) -cne $record.generation) {
            Add-Component $componentId $root 'stale' 'Installed files differ from the selected generation.'
            return
        }
        $path = Join-Path $root 'files'
        if ((Get-PathKind $path) -ne 'directory') {
            Add-Component $componentId $path 'conflict' 'The selected payload directory is missing, blocked or redirected.'
            return
        }
        $null = $linkDirectories.Add($path)
        foreach ($target in $targets) { Add-HomeTarget (Join-Path $root $target) }
        Add-Component $componentId $root 'verified' 'The installed generation matches the enabled selection.'
    } catch {
        Add-Component $componentId $path 'unverified' 'Cannot verify the selected generation or its manifest.'
    }
}

function Test-HomeAddonStore {
    $kind = Get-PathKind $addonStore
    if ($kind -eq 'missing') { return }
    if ($kind -ne 'directory') {
        Add-Component 'home-layout' $addonStore 'unverified' 'The add-on store must be a direct directory.'
        return
    }
    try {
        $directory = $addonStore
        foreach ($directory in [IO.Directory]::EnumerateFileSystemEntries($addonStore)) {
            $id = [IO.Path]::GetFileName($directory)
            if ($id -ceq 'legacy-imported.json' -and (Get-PathKind $directory) -eq 'file') { continue }
            if (-not (Test-OcmiAddonId $id) -or (Get-PathKind $directory) -ne 'directory') {
                Add-Component 'home-layout' $directory 'conflict' 'Unexpected add-on store entry needs review.'
                continue
            }
            $selection = Join-Path $directory 'selection.json'
            $versions = Join-Path $directory 'versions'
            $null = $addonContainers.Add($directory)
            $null = $addonContainers.Add($versions)
            foreach ($item in [IO.Directory]::EnumerateFileSystemEntries($directory)) {
                if ($item -eq $selection) { continue }
                if ($item -ne $versions -or (Get-PathKind $item) -ne 'directory') {
                    Add-Component 'home-layout' $item 'conflict' 'Unexpected add-on entry needs review.'
                    continue
                }
                foreach ($generation in [IO.Directory]::EnumerateFileSystemEntries($versions)) {
                    if ([IO.Path]::GetFileName($generation) -cnotmatch '\A[0-9a-f]{64}\z' -or
                        (Get-PathKind $generation) -ne 'directory') {
                        Add-Component 'home-layout' $generation 'conflict' 'Unexpected generation entry needs review.'
                    }
                }
            }
            if (-not $config) { continue }
            if ($id -ceq 'personal-memory') { $record = $personal.record }
            elseif ($id -ceq 'tooldata') { $record = $toolData.record }
            else {
                try {
                    $record = Read-OcmiSelection $selection $id 'home' $config.language
                    if (-not $record) { throw 'Absent selection.' }
                } catch {
                    Add-Component "$id-selection" $selection 'unverified' 'A valid home selection is required.'
                    continue
                }
            }
            if ($record.enabled) {
                $null = $linkFiles.Add($selection)
                Test-SelectedGeneration $record $directory
            }
        }
    } catch {
        Add-Component 'home-layout' $directory 'unverified' 'Cannot list the add-on store or a managed package directory.'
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
            $digest = if ($projection.ContainsKey($path)) { Get-HomeHash $projection[$path] } else { Get-FileDigest $path }
            if ($digest -ne $expectedHash) {
                Add-Component $component.id $path 'stale' 'File bytes differ from the selected release.'
                return
            }
        }
        if ($component.mode -cne 'exact' -or $path.EndsWith('.md', 'OrdinalIgnoreCase')) {
            $actual = Read-HomeText $path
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
                $addition = $actual
                $problem = Find-CoordinatorProblem $actual $expected
                if ($problem) {
                    Add-Component $component.id $path 'stale' $problem
                    return
                }
            }
        }
        if ((Get-MarkdownContent $addition) -match '(?i)(?<!`)`(?:\.{1,2}[/\\])*(?:system|OCMI_Sync|legacy|machine)[/\\][^`\r\n]+`(?!`)') {
            Add-Component $component.id $path 'conflict' 'Local guidance refers to a retired home directory.'
            return
        }
        if ($path.EndsWith('.md', 'OrdinalIgnoreCase')) {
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
        if ((Get-FileHash -InputStream $libraryStream -Algorithm SHA256).Hash -ne '42FF426F96595AC7499CE1FBF494E30071B2CA287913C4355902958E8B036BA7') {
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
    $Delivery = Get-AbsolutePath $Delivery
    if ((Get-OcmiPlacementDirectoryKind $HomePath @($Delivery)) -ne 'directory') {
        throw 'Select a direct home separate from the delivery.'
    }
    $package = Open-OcmiDelivery $Delivery $PSCommandPath
    $zip = $package.zip
    $release = $package.release
    $entries = $package.entries
    $manifestHelper = Join-Path $PSScriptRoot 'OcmiAddonManifest.ps1'
    $source = (Get-ArchiveEntry 'tools/OcmiAddonManifest.ps1').Open()
    try {
        if ((Get-PathKind $manifestHelper) -ne 'file') { throw 'The add-on manifest helper is not a direct file.' }
        $helperStream = [IO.File]::OpenRead($manifestHelper)
        try {
            if ((Get-StreamHash $helperStream) -ne (Get-StreamHash $source)) {
                throw 'The add-on manifest helper differs from the verified archive.'
            }
            . $manifestHelper
        } finally { $helperStream.Dispose() }
    } finally { $source.Dispose() }
    $manifest = @(Read-Manifest)
    if ($release.PSObject.Properties['tag'] -and ($release.tag -isnot [string] -or $release.tag -cne ('v' + $release.version))) {
        throw 'The release tag conflicts with the numbered delivery.'
    }
    if ($zip.PSObject.Properties['Comment'] -and $zip.Comment -match '\A[0-9a-f]{40}\z' -and
        $zip.Comment -ine $release.sourceCommit) {
        throw 'The Git archive comment conflicts with the selected product commit.'
    }
    $version = $release.version
    $sourceCommit = $release.sourceCommit
    Add-Component 'delivery' (Join-Path $Delivery $release.archive) 'verified' "Verified ZIP and tools for v$version, SHA-256 $($release.sha256)."
} catch {
    if ($zip) { $zip.Dispose() }
    Add-Component 'delivery' $Delivery 'unverified' $_.Exception.Message
    Complete-Check
}

function Invoke-HomeInspection {
    $local = $manifest | Where-Object { $_.mode -ceq 'local' }
    $localPath = Join-Path $HomePath $local.target
    $config = $null
    if (Get-RequiredFile $local.id $localPath) {
        try {
            Test-HomeRelease (Read-HomeText $localPath) $localPath $release
        } catch {
            Add-Component 'home-release' $localPath 'unverified' 'The active home release could not be read.'
        }
        try {
            $settings = Read-OcmiHomeSetup $HomePath
            $config = $settings.config
            Add-Component $local.id $localPath 'verified' 'The configuration binds the selected home and language.'
            if ($settings.backupRoot) {
                $kind = Get-OcmiPlacementDirectoryKind $settings.backupRoot @($HomePath, $Delivery)
                if ($kind -eq 'directory') { $kind = 'verified' }
                Add-Component 'backup-root' $settings.backupRoot $kind 'Checked the configured rollback root.'
            }
        } catch {
            Add-Component $local.id $localPath 'unverified' $_.Exception.Message
        }
    } else {
        Add-Component 'home-release' $localPath 'unverified' 'Cannot establish the active release without LOCAL.md.'
    }

    $personal = $null
    $toolData = $null
    if ($config) {
        $personal = Get-HomeAddonChoice 'personal-memory'
        $toolData = Get-HomeAddonChoice 'tooldata'
    }

    $linkFiles = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $linkDirectories = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $null = $linkDirectories.Add($HomePath)
    foreach ($component in $manifest) {
        if ($component.when -ceq 'personal' -and $personal.status -cne 'enabled') {
            continue
        }
        $target = Join-Path $HomePath $component.target.Replace('/', '\')
        Add-HomeTarget $target
    }
    $personalDirectory = Join-Path $HomePath '00_OCMI_Sync\personal'
    $personalPath = Join-Path $personalDirectory 'AGENTS.md'
    $addonStore = Join-Path $HomePath 'skills/addons'
    $extensions = @('skills/local', 'instructions/local', '00_OCMI_Sync/coordinator/local') |
        ForEach-Object { Join-Path $HomePath $_ }
    $addonContainers = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $null = $addonContainers.Add($addonStore)
    Test-HomeAddonStore
    Test-HomeLayout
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
    if ($personal) {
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
    if ($toolData) {
        if ($toolData.status -ceq 'enabled') {
            $binding = $toolData.bindingPath
            $kind = Get-OcmiPlacementDirectoryKind $binding @($HomePath, $Delivery)
            if ($kind -eq 'directory') { $kind = 'verified' }
            Add-Component 'toolData' $binding $kind 'Checked the exact directory binding without inspecting its contents.'
        } else {
            $path = if ($toolData.record) { $toolData.path } else { $localPath }
            Add-Component 'toolData' $path $toolData.status 'Inactive ToolData. No retained binding was probed.'
        }
        Add-MigrationPending $toolData 'tooldata'
    }
}

try {
    if ($Mode -eq 'Verify') {
        Invoke-HomeInspection
    } else {
        if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'Home operations require PowerShell 7.' }
        $helper = Join-Path $PSScriptRoot 'OcmiHomeOperation.ps1'
        if ((Get-PathKind $helper) -ne 'file') { throw 'Missing direct home operation helper.' }
        $file = [IO.File]::OpenRead($helper)
        try {
            $source = (Get-ArchiveEntry 'tools/OcmiHomeOperation.ps1').Open()
            try {
                if ((Get-StreamHash $file) -ne (Get-StreamHash $source)) {
                    throw 'Home operation helper differs from the verified archive.'
                }
            } finally { $source.Dispose() }
            . $helper
            Invoke-HomeOperation
        } finally { $file.Dispose() }
    }
} catch {
    if ($Mode -eq 'Verify') {
        Add-Component 'home' $HomePath 'unverified' 'The home checks could not be completed.'
    } else {
        $operation.error = $_.Exception.Message
        Add-Component 'operation' $HomePath 'unverified' $operation.error
    }
} finally {
    $zip.Dispose()
}

Complete-Check
