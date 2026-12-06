#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Catalog', 'Inventory', 'List', 'Verify', 'Connect', 'Disconnect', 'Update', 'Migrate')] [string] $Mode = 'List',
    [ValidateSet('Home', 'Project')] [string] $Scope,
    [string] $Root,
    [Parameter(Mandatory)] [string] $Delivery,
    [string] $Id,
    [string] $BindingPath,
    [string[]] $AvailableDependency = @(),
    [string[]] $UnavailableDependency = @()
)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false, $true)
$scopeName = if ($Mode -eq 'Catalog') { 'catalog' } else { $Scope.ToLowerInvariant() }
$rows = [Collections.Generic.List[object]]::new()
$package = $null
$lock = $null
$locked = $false
$changed = $false
$failure = $null
$nativeHomeIds = @('personal-memory', 'tooldata')
$personalEntry = '00_OCMI_Sync/personal/AGENTS.md'

function Read-AddonSetup {
    if ($Scope -eq 'Home') {
        $configPath = Join-Path $Root 'LOCAL.md'
        if ((Get-PathKind $configPath) -ne 'file') { throw 'The home needs its local setup record.' }
        $config = Read-Text ([IO.File]::OpenRead($configPath))
        $section = [regex]::Match($config, '(?m)^<!-- ocmi-home-config -->[ \t]*\n[ \t]*\x60{3}json[ \t]*\n(?<json>[\s\S]*?)\n[ \t]*\x60{3}[ \t]*\n<!-- /ocmi-home-config -->[ \t]*$')
        if (-not $section.Success -or [regex]::Matches($config, '<!-- /?ocmi-home-config -->').Count -ne 2) {
            throw 'A single marked home setup record is required.'
        }
        $setup = ConvertFrom-OcmiAddonJson $section.Groups['json'].Value
        if ($setup.home -isnot [string] -or (Get-AbsolutePath $setup.home) -ine $Root) {
            throw 'The home setup record belongs to another root.'
        }
    } else {
        $configPath = Join-Path $Root '.ocmi/system/project-install.json'
        if ((Get-PathKind $configPath) -ne 'file') { throw 'Run the OCMI project setup first.' }
        $setup = ConvertFrom-OcmiAddonJson (Read-Text ([IO.File]::OpenRead($configPath)))
        Assert-OcmiAddonFields $setup @('schemaVersion', 'language', 'sharedContinuation', 'version', 'sourceCommit', 'archiveSHA256', 'hashes')
        if ($setup.sourceCommit -isnot [string] -or $setup.sourceCommit -notmatch '\A[0-9a-f]{40}\z' -or
            $setup.archiveSHA256 -isnot [string] -or $setup.archiveSHA256 -notmatch '\A[0-9a-f]{64}\z' -or
            $setup.hashes -isnot [pscustomobject] -or
            $setup.hashes.'.ocmi/system/VERSION.md' -isnot [string] -or
            $setup.hashes.'.ocmi/system/VERSION.md' -notmatch '\A[0-9a-f]{64}\z') {
            throw 'The project installation record does not establish a valid base version and delivery.'
        }
    }
    if ($setup.schemaVersion -isnot [long] -or $setup.schemaVersion -ne 1 -or
        $setup.language -isnot [string] -or $setup.language -cnotin @('en', 'ru')) {
        throw 'The setup format or installed language is unsupported.'
    }
    return $setup
}

function Read-InstalledAddonBaseVersion([string] $versionPath, $setup) {
    if ((Get-PathKind $versionPath) -ne 'file') { throw 'The selected root has no OCMI version file.' }
    $text = Read-Text ([IO.File]::OpenRead($versionPath))
    $lines = [regex]::Matches($text, '(?m)^(?<version>[0-9]+\.[0-9]+\.[0-9]+)(?:[ \t].*)?$')
    if ($lines.Count -ne 1) { throw 'The selected root does not establish one installed OCMI version.' }
    $version = Get-OcmiAddonVersion $lines[0].Groups['version'].Value
    if ($Scope -eq 'Project' -and ((Get-OcmiAddonVersion $setup.version) -ne $version -or
            (Get-FileDigest $versionPath) -ne $setup.hashes.'.ocmi/system/VERSION.md')) {
        throw 'The installed OCMI version file differs from the project installation record.'
    }
    return $version
}

function Read-AddonSelection([string] $path, [string] $addonId) {
    $kind = Get-PathKind $path
    if ($kind -eq 'missing') { return $null }
    if ($kind -ne 'file') { throw "The add-on selection is unreadable or has a path conflict: $path." }
    $saved = ConvertFrom-OcmiAddonJson (Read-Text ([IO.File]::OpenRead($path)))
    Assert-OcmiAddonFields $saved @('schemaVersion', 'id', 'scope', 'enabled', 'version', 'language', 'generation', 'bindingPath')
    if ($saved.schemaVersion -isnot [long] -or $saved.schemaVersion -ne 1 -or
        $saved.id -isnot [string] -or $saved.id -cne $addonId -or
        $saved.scope -isnot [string] -or $saved.scope -cne $scopeName -or
        $saved.enabled -isnot [bool] -or $saved.language -isnot [string] -or $saved.language -cnotin @('en', 'ru') -or
        ($null -ne $saved.bindingPath -and $saved.bindingPath -isnot [string])) {
        throw "Invalid add-on selection at $path."
    }
    if ($null -eq $saved.version -and $null -eq $saved.generation -and $null -eq $saved.bindingPath -and
        -not $saved.enabled -and $scopeName -ceq 'home' -and $addonId -cin $nativeHomeIds) {
        return $saved
    }
    if ($saved.generation -isnot [string] -or $saved.generation -cnotmatch '\A[0-9a-f]{64}\z') {
        throw "Invalid add-on generation at $path."
    }
    $null = Get-OcmiAddonVersion $saved.version
    if ($addonId -ceq 'personal-memory' -and $null -ne $saved.bindingPath) {
        throw 'Personal memory must use its standard location in the selected home.'
    }
    if ($null -ne $saved.bindingPath -and (Get-AbsolutePath $saved.bindingPath) -cne $saved.bindingPath) {
        throw "The add-on binding is not a canonical absolute path: $path."
    }
    return $saved
}

function Get-LegacyAddonChoice([string] $addonId) {
    if ($setup.schemaVersion -isnot [long] -or $setup.schemaVersion -ne 1) {
        throw 'The legacy home setup format could not be established.'
    }
    $choice = $setup.personal
    $path = $null
    if ($addonId -ceq 'tooldata') {
        $choice = $setup.toolData
        if ($choice -ceq 'enabled') {
            if ($setup.toolDataPath -isnot [string] -or -not $setup.toolDataPath) {
                throw 'The legacy ToolData selection requires an absolute directory.'
            }
            $path = Get-AbsolutePath $setup.toolDataPath
        } elseif ($null -ne $setup.toolDataPath) {
            throw 'The legacy ToolData choice is disabled or unconfigured, but still has a path.'
        }
    }
    if ($choice -isnot [string] -or $choice -cnotin @('enabled', 'declined', 'notConfigured')) {
        throw "Invalid legacy home selection for $addonId."
    }
    return [pscustomobject]@{ choice = $choice; bindingPath = $path }
}

function Get-AddonComponents($manifest) {
    $sources = [ordered]@{
        'addon.json' = "addons/$($manifest.id)/addon.json"
        'README.md' = "addons/$($manifest.id)/README.md"
    }
    foreach ($file in $manifest.files) { $sources["files/$($file.target)"] = $file.sources.$language }
    foreach ($source in $sources.GetEnumerator()) {
        $entry = Get-ArchiveEntry $source.Value
        $stream = $entry.Open()
        try { $digest = Get-StreamHash $stream } finally { $stream.Dispose() }
        [pscustomobject]@{ target = $source.Key; entry = $entry; digest = $digest }
    }
}

function Get-AddonGeneration($components) {
    $identity = [ordered]@{
        language = $language
        files = @($components | Select-Object target, digest)
    } | ConvertTo-Json -Depth 4 -Compress
    $stream = [IO.MemoryStream]::new($encoding.GetBytes($identity), $false)
    try { return (Get-StreamHash $stream).ToLowerInvariant() } finally { $stream.Dispose() }
}

function New-Check([string] $status, [string] $path, [string] $detail) {
    return [pscustomobject]@{ status = $status; path = $path; detail = $detail }
}

function Test-AddonComponents([string] $generationPath, $components, $missingComponents) {
    $paths = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $directories = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $null = $directories.Add($generationPath)
    $payload = Join-Path $generationPath 'files'
    $null = $directories.Add($payload)
    $missingPath = $null
    switch (Get-PathKind $payload) {
        'missing' { $missingPath = $payload }
        'directory' {}
        default { return New-Check 'conflict' $payload 'Managed files directory is blocked, redirected or unreadable.' }
    }
    foreach ($component in $components) {
        $path = Join-Path $generationPath $component.target
        $null = $paths.Add($path)
        $parent = [IO.Path]::GetDirectoryName($path)
        while ($directories.Add($parent)) { $parent = [IO.Path]::GetDirectoryName($parent) }
        switch (Get-PathKind $path) {
            'missing' {
                if (-not $missingPath) { $missingPath = $path }
                if ($null -ne $missingComponents) { $missingComponents.Add($component) }
            }
            'file' {
                if ((Get-FileDigest $path) -ne $component.digest) {
                    return New-Check 'conflict' $path 'Managed file does not match delivery bytes.'
                }
            }
            default { return New-Check 'conflict' $path 'Managed path is blocked, redirected or unreadable.' }
        }
    }
    foreach ($directory in $directories) {
        $kind = Get-PathKind $directory
        if ($kind -eq 'missing') { continue }
        if ($kind -ne 'directory') { return New-Check 'conflict' $directory 'Managed directory has a path conflict.' }
        foreach ($path in [IO.Directory]::EnumerateFileSystemEntries($directory)) {
            if (-not $paths.Contains($path) -and -not $directories.Contains($path)) {
                return New-Check 'conflict' $path 'Unexpected entry in the managed generation.'
            }
        }
    }
    if ($missingPath) { return New-Check 'missing' $missingPath 'Managed file or directory is absent.' }
    return New-Check 'verified' $generationPath 'Managed files match the verified delivery.'
}

function Get-AddonBinding($manifest, [string] $path) {
    if ('directoryBinding' -cnotin $manifest.checks) { return New-Check 'notApplicable' '' '' }
    if (-not $path) { return New-Check 'missing' '' 'An approved absolute directory binding is required.' }
    if ((Test-WithinPath $path $Root) -or (Test-WithinPath $Root $path) -or
        (Test-WithinPath $path $Delivery) -or (Test-WithinPath $Delivery $path)) {
        return New-Check 'conflict' $path 'Select a directory separate from the OCMI root and delivery.'
    }
    switch (Get-PathKind $path) {
        'directory' { return New-Check 'verified' $path 'The recorded directory is directly accessible.' }
        'missing' { return New-Check 'missing' $path 'The recorded directory is absent.' }
        default { return New-Check 'conflict' $path 'The recorded directory is blocked, redirected or unreadable.' }
    }
}

function Get-PersonalAddonSource([string] $template) {
    $path = "templates/$template/AGENTS.md"
    if ($language -ceq 'ru') { $path = 'locales/ru/' + $path }
    return Get-ArchiveEntry $path
}

function Test-PersonalAddonRoute([string] $path, [string] $template) {
    $kind = Get-PathKind $path
    if ($kind -eq 'missing') { return New-Check 'missing' $path 'Managed personal routing file is absent.' }
    if ($kind -ne 'file') { return New-Check 'conflict' $path 'Managed personal routing path is blocked, redirected or unreadable.' }
    $expected = (Read-Text ((Get-PersonalAddonSource $template).Open())).TrimEnd([char]10)
    $actual = Read-Text ([IO.File]::OpenRead($path))
    if ($actual -ceq $expected -or $actual.StartsWith($expected + [char]10, 'Ordinal')) {
        return New-Check 'verified' $path 'The managed routing text matches the selected home release.'
    }
    return New-Check 'stale' $path 'Reconcile the managed personal routing text with the preserving home update.'
}

function Get-AddonEntry($manifest) {
    if ('homePersonalEntry' -cnotin $manifest.checks) { return New-Check 'notApplicable' '' '' }
    $path = Join-Path $Root $personalEntry
    if ($manifest.id -ceq 'personal-memory') {
        foreach ($route in @(@('AGENTS.md', 'home'), @('00_OCMI_Sync/AGENTS.md', 'sync'), @($personalEntry, 'personal-root'))) {
            $check = Test-PersonalAddonRoute (Join-Path $Root $route[0]) $route[1]
            if ($check.status -cne 'verified') { return $check }
        }
        return New-Check 'verified' $path 'The managed home, shared and personal entries match the selected delivery.'
    }
    switch (Get-PathKind $path) {
        'file' { return New-Check 'verified' $path 'The personal entry is a direct file. Use the home verifier for routing.' }
        'missing' { return New-Check 'missing' $path 'The personal entry is absent.' }
        default { return New-Check 'conflict' $path 'The personal entry is blocked, redirected or unreadable.' }
    }
}

function Confirm-AddonPlacement($manifest, [string] $binding) {
    $bindingCheck = Get-AddonBinding $manifest $binding
    if ($bindingCheck.status -cnotin @('notApplicable', 'verified')) {
        throw "$($bindingCheck.detail) $($bindingCheck.path)"
    }
    $entryCheck = Get-AddonEntry $manifest
    if ($manifest.id -ceq 'personal-memory' -and $entryCheck.status -ceq 'missing' -and
        $entryCheck.path -ieq (Join-Path $Root $personalEntry)) {
        return $entryCheck.path
    }
    if ($entryCheck.status -cnotin @('notApplicable', 'verified')) {
        throw "$($entryCheck.detail) $($entryCheck.path)"
    }
}

function Add-NativePersonalEntry([string] $path) {
    if ((Get-PathKind $path) -ne 'missing') { throw "The personal entry path changed before writing: $path." }
    $parent = [IO.Path]::GetDirectoryName($path)
    $null = [IO.Directory]::CreateDirectory($parent)
    $temp = Join-Path $parent ('.personal-entry-' + [guid]::NewGuid().ToString('N'))
    $source = (Get-PersonalAddonSource 'personal-root').Open()
    try {
        $file = [IO.File]::Open($temp, 'CreateNew', 'Write', 'None')
        try {
            try { $source.CopyTo($file); $file.Flush($true) } finally { $file.Dispose() }
            [IO.File]::Move($temp, $path)
        } finally {
            if ((Get-PathKind $temp) -eq 'file') { [IO.File]::Delete($temp) }
        }
    } finally { $source.Dispose() }
}

function Restore-AddonComponents([string] $destination, [string] $versions, $components) {
    $null = [IO.Directory]::CreateDirectory((Join-Path $destination 'files'))
    foreach ($component in $components) {
        $target = Join-Path $destination $component.target
        if ((Get-PathKind $target) -ne 'missing') { throw "The managed path changed before writing: $target." }
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        $temp = Join-Path $versions ('.file-' + [guid]::NewGuid().ToString('N'))
        $source = $component.entry.Open()
        try {
            $file = [IO.File]::Open($temp, 'CreateNew', 'Write', 'None')
            try {
                try { $source.CopyTo($file); $file.Flush($true) } finally { $file.Dispose() }
                if ((Get-FileDigest $temp) -ne $component.digest) { throw "Staged bytes differ from delivery: $target." }
                [IO.File]::Move($temp, $target)
            } finally {
                if ((Get-PathKind $temp) -eq 'file') { [IO.File]::Delete($temp) }
            }
        } finally { $source.Dispose() }
    }
}

function Install-AddonGeneration([string] $destination, $components) {
    $versions = [IO.Path]::GetDirectoryName($destination)
    $kind = Get-PathKind $destination
    if ($kind -eq 'directory') {
        $missing = [Collections.Generic.List[object]]::new()
        $check = Test-AddonComponents $destination $components $missing
        if ($check.status -ceq 'verified') { return $false }
        if ($check.status -cne 'missing') { throw "$($check.detail) $($check.path)" }
        Restore-AddonComponents $destination $versions $missing
        $check = Test-AddonComponents $destination $components
        if ($check.status -cne 'verified') { throw "$($check.detail) $($check.path)" }
        return $true
    }
    if ($kind -ne 'missing') { throw "The generation path is blocked or redirected: $destination." }

    $stage = Join-Path $versions ('.staging-' + [guid]::NewGuid().ToString('N'))
    if (-not (Test-WithinPath $destination $store) -or -not (Test-WithinPath $stage $store) -or
        (Get-PathKind $stage) -ne 'missing') {
        throw 'The generation staging paths are outside the owned add-on store or already occupied.'
    }
    Restore-AddonComponents $stage $versions $components
    $check = Test-AddonComponents $stage $components
    if ($check.status -cne 'verified' -or (Get-PathKind $destination) -ne 'missing') {
        throw "The staged generation could not be activated: $($check.path)."
    }
    [IO.Directory]::Move($stage, $destination)
    return $true
}

function Write-AddonSelection([string] $path, $selection, $before) {
    $kind = Get-PathKind $path
    if (($null -eq $before -and $kind -ne 'missing') -or ($null -ne $before -and $kind -ne 'file')) {
        throw "The selection path changed before writing: $path."
    }
    $json = $selection | ConvertTo-Json -Compress
    if ($before -and ($before | ConvertTo-Json -Compress) -ceq $json) { return $false }
    $temp = Join-Path ([IO.Path]::GetDirectoryName($path)) ('.selection-' + [guid]::NewGuid().ToString('N'))
    $file = [IO.File]::Open($temp, 'CreateNew', 'Write', 'None')
    try {
        try {
            $bytes = $encoding.GetBytes($json + [char]10)
            $file.Write($bytes, 0, $bytes.Length)
            $file.Flush($true)
        } finally { $file.Dispose() }
        [IO.File]::Move($temp, $path, ($null -ne $before))
    } finally {
        if ((Get-PathKind $temp) -eq 'file') { [IO.File]::Delete($temp) }
    }
    return $true
}

function New-AddonSelection([string] $addonId, $version, $generation, $bindingPath, [bool] $enabled) {
    return [pscustomobject][ordered]@{
        schemaVersion = 1; id = $addonId; scope = $scopeName; enabled = $enabled
        version = $version; language = $language; generation = $generation; bindingPath = $bindingPath
    }
}

function Set-AddonSelection([string] $addonId, [string] $recordPath, $saved, $manifest, $components, [string] $generation, $legacy) {
    if ($Mode -eq 'Disconnect') {
        if ($saved -and $saved.enabled) {
            $before = $saved.PSObject.Copy()
            $saved.enabled = $false
            return Write-AddonSelection $recordPath $saved $before
        }
        return $false
    }
    if ($Mode -eq 'Update' -and (-not $saved -or -not $saved.enabled)) { return $false }
    if ($Mode -eq 'Migrate' -and ($saved -or $legacy.choice -ceq 'notConfigured')) { return $false }
    if (-not $manifest -or -not $manifest.compatible) {
        throw 'The selected add-on is unavailable for this scope or incompatible with the installed OCMI version.'
    }
    if ($Mode -eq 'Migrate' -and $legacy.choice -ceq 'declined') {
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($recordPath))
        return Write-AddonSelection $recordPath (New-AddonSelection $addonId $null $null $null $false) $null
    }
    $binding = $saved.bindingPath
    if ($Mode -eq 'Migrate') { $binding = $legacy.bindingPath }
    if ($BindingPath) {
        if ('directoryBinding' -cnotin $manifest.checks) { throw 'This add-on does not accept a directory binding.' }
        $binding = Get-AbsolutePath $BindingPath
    }
    $missingEntry = Confirm-AddonPlacement $manifest $binding
    $destination = Join-Path $store "$addonId/versions/$generation"
    $generationInstalled = Install-AddonGeneration $destination $components
    if ($missingEntry) { Add-NativePersonalEntry $missingEntry }
    $next = New-AddonSelection $addonId $manifest.version $generation $binding $true
    $selectionChanged = Write-AddonSelection $recordPath $next $saved
    return $generationInstalled -or $selectionChanged -or [bool] $missingEntry
}

function Get-AddonResult([string] $addonId, $saved, $manifest, $components, [string] $generation, $legacy) {
    $selection = 'notConfigured'
    $payload = $null
    $files = New-Check 'notApplicable' '' ''
    $binding = New-Check 'notApplicable' '' ''
    $entry = New-Check 'notApplicable' '' ''
    if (-not $saved -and $legacy -and $legacy.choice -cne 'notConfigured') {
        $selection = 'migrationPending'
        if ($legacy.choice -ceq 'enabled') {
            $binding = Get-AddonBinding $manifest $legacy.bindingPath
            $entry = Get-AddonEntry $manifest
        }
    }
    if ($saved) {
        $selection = 'disabled'
        if (-not $saved.enabled -and $saved.bindingPath) {
            $binding = New-Check 'notApplicable' $saved.bindingPath 'The directory binding is retained without probing it.'
        }
        if ($saved.enabled) {
            $selection = 'enabled'
            $installed = Join-Path $store "$addonId/versions/$($saved.generation)"
            if (-not $manifest -or -not $manifest.compatible -or $saved.generation -cne $generation -or
                $saved.version -cne $manifest.version -or $saved.language -cne $language) {
                $files = New-Check 'stale' $installed 'The active generation does not match a compatible add-on in this delivery.'
            } else {
                $files = Test-AddonComponents $installed $components
                if ($files.status -ceq 'verified') { $payload = Join-Path $installed 'files' }
            }
            if ($manifest) {
                $binding = Get-AddonBinding $manifest $saved.bindingPath
                $entry = Get-AddonEntry $manifest
            }
        }
    }
    $dependencies = @(foreach ($dependency in $manifest.dependencies) {
        $status = 'notChecked'
        if ($dependency.id -cin $AvailableDependency) { $status = 'available' }
        if ($dependency.id -cin $UnavailableDependency) { $status = 'unavailable' }
        [pscustomobject]@{ id = $dependency.id; kind = $dependency.kind; status = $status }
    })
    return [pscustomobject]@{
        id = $addonId; name = $manifest.name; summary = $manifest.summary; selection = $selection
        legacyChoice = $legacy.choice
        installedVersion = $saved.version; availableVersion = $manifest.version; compatible = $manifest.compatible
        workflowPath = $payload; files = $files; binding = $binding; entry = $entry; dependencies = $dependencies
    }
}

function Write-AddonReport([string] $status) {
    $reportedRoot = if ($Mode -eq 'Catalog') { '' } else { $Root }
    $json = [ordered]@{
        status = $status; scope = $scopeName; root = $reportedRoot; mode = $Mode; version = $release.version
        sourceCommit = $release.sourceCommit; changed = $changed; addons = $rows.ToArray(); error = $failure
    } | ConvertTo-Json -Depth 8
    [regex]::Replace($json, '[^\x00-\x7f]', { param($match) '\u{0:x4}' -f [int][char]$match.Value })
}

try {
    if ($Mode -eq 'Catalog') {
        foreach ($option in @('Scope', 'Root', 'Id', 'BindingPath', 'AvailableDependency', 'UnavailableDependency')) {
            if ($PSBoundParameters.ContainsKey($option)) { throw 'Catalog requires only a verified delivery.' }
        }
    } elseif (-not $Scope -or -not $Root) {
        throw 'Select a home or project scope and root.'
    }
    $library = Join-Path $PSScriptRoot 'OcmiDelivery.ps1'
    $libraryStream = [IO.File]::OpenRead($library)
    try {
        if ((Get-FileHash -InputStream $libraryStream -Algorithm SHA256).Hash -ne 'E21E9F5EB341DB3B7ADBD581C2FD634BF78936C07A0D365AF82FC4514C0D7A18') {
            throw 'The delivery helper differs from the expected implementation.'
        }
        . $library
    } finally { $libraryStream.Dispose() }
    $Delivery = Get-AbsolutePath $Delivery
    $package = Open-OcmiDelivery $Delivery $PSCommandPath
    $entries = $package.entries
    $release = $package.release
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
    $catalog = Read-OcmiAddonCatalog
    foreach ($nativeId in $nativeHomeIds) {
        if ($catalog.ContainsKey($nativeId)) {
            $nativeManifest = $catalog[$nativeId]
            $expectedCheck = if ($nativeId -ceq 'personal-memory') { 'homePersonalEntry' } else { 'directoryBinding' }
            if ($nativeManifest.scope -cne 'home' -or $nativeManifest.checks.Count -ne 1 -or
                $nativeManifest.checks[0] -cne $expectedCheck) {
                throw "The delivery declares an invalid native home add-on: $nativeId."
            }
        }
    }

    if ($Mode -eq 'Catalog') {
        foreach ($manifest in ($catalog.Values | Sort-Object id)) {
            $rows.Add([pscustomobject]@{
                id = $manifest.id; name = $manifest.name; summary = $manifest.summary; version = $manifest.version
                scope = $manifest.scope; compatibility = $manifest.compatibility; dependencies = $manifest.dependencies
            })
        }
        Write-AddonReport 'catalogued'
        exit 0
    }

    $Root = Get-AbsolutePath $Root
    $writing = $Mode -in @('Connect', 'Disconnect', 'Update', 'Migrate')
    if ($Root.Length -le 3 -or (Get-PathKind $Root) -ne 'directory' -or
        (Test-WithinPath $Root $Delivery) -or (Test-WithinPath $Delivery $Root) -or
        (Get-PathKind (Join-Path $Root 'AGENTS.md')) -ne 'file') {
        throw 'Select a directly accessible OCMI root separate from the delivery.'
    }
    if ($Mode -eq 'Migrate') {
        if ($Scope -ne 'Home' -or $Id) { throw 'Migrate selects the native add-ons of one home. Omit Id.' }
    } elseif (($writing -or $Id) -and -not (Test-OcmiAddonId $Id)) { throw 'Select one valid add-on ID.' }
    if ($PSBoundParameters.ContainsKey('BindingPath') -and ($Mode -ne 'Connect' -or -not $BindingPath)) {
        throw 'Use a nonempty BindingPath only when connecting an add-on.'
    }
    foreach ($dependencyId in @($AvailableDependency) + @($UnavailableDependency)) {
        if (-not (Test-OcmiAddonId $dependencyId) -or ($dependencyId -cin $AvailableDependency -and
                $dependencyId -cin $UnavailableDependency)) { throw 'An external dependency observation is invalid or contradictory.' }
    }
    $relativeVersion = 'VERSION.md'
    $relativeStore = 'skills/addons'
    if ($Scope -eq 'Project') {
        $relativeVersion = '.ocmi/system/VERSION.md'
        $relativeStore = '.ocmi/system/skills/addons'
    }
    $store = Join-Path $Root $relativeStore
    if ((Get-PathKind $store) -notin @('missing', 'directory')) { throw "The add-on store has a path conflict: $store." }
    if ($writing) {
        $hashStream = [IO.MemoryStream]::new($encoding.GetBytes($Root.ToUpperInvariant()), $false)
        try { $lockId = Get-StreamHash $hashStream } finally { $hashStream.Dispose() }
        $lockFamily = if ($Scope -eq 'Project') { 'Project' } else { 'Home' }
        $lock = [Threading.Mutex]::new($false, "Global\OCMI-$lockFamily-$lockId")
        try { $locked = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
        if (-not $locked) { throw 'Another OCMI write is active for this root.' }
    }
    $setup = Read-AddonSetup
    $language = $setup.language
    $versionPath = Join-Path $Root $relativeVersion
    $installedVersion = Read-InstalledAddonBaseVersion $versionPath $setup
    foreach ($manifest in $catalog.Values) {
        $minimum = [version] $manifest.compatibility.minimum
        $maximum = $manifest.compatibility.maximumExclusive
        $compatible = $installedVersion -ge $minimum -and ($null -eq $maximum -or $installedVersion -lt [version] $maximum)
        $manifest | Add-Member -NotePropertyName compatible -NotePropertyValue $compatible
    }
    if ($Mode -eq 'Migrate') {
        $source = (Get-ArchiveEntry 'VERSION.md').Open()
        try {
            if ((Get-FileDigest $versionPath) -ne (Get-StreamHash $source)) {
                throw 'Complete the base home setup from this delivery before migrating legacy selections.'
            }
        } finally { $source.Dispose() }
        $guidePath = Join-Path $Root 'instructions/ADDONS.md'
        $guideSource = if ($language -ceq 'ru') { 'locales/ru/docs/ADDONS.md' } else { 'docs/ADDONS.md' }
        $source = (Get-ArchiveEntry $guideSource).Open()
        try {
            if ((Get-PathKind $guidePath) -ne 'file' -or (Get-FileDigest $guidePath) -ne (Get-StreamHash $source)) {
                throw "Complete the base home setup before migrating legacy selections. The installed guide differs from this delivery: $guidePath."
            }
        } finally { $source.Dispose() }
    }

    $ids = @($Id | Where-Object { $_ })
    if ($Mode -eq 'Migrate') {
        $ids = $nativeHomeIds
        Assert-OcmiAddonFields $setup @('schemaVersion', 'language', 'home', 'personal', 'toolData', 'toolDataPath')
        foreach ($nativeId in $ids) {
            if (-not $catalog.ContainsKey($nativeId) -or -not $catalog[$nativeId].compatible) {
                throw "The delivery lacks a compatible native home add-on: $nativeId."
            }
            $existing = Read-AddonSelection (Join-Path $store "$nativeId/selection.json") $nativeId
            if (-not $existing) {
                $choice = Get-LegacyAddonChoice $nativeId
                if ($choice.choice -ceq 'enabled') {
                    $null = Confirm-AddonPlacement $catalog[$nativeId] $choice.bindingPath
                }
            }
        }
    } elseif (-not $Id) {
        $ids = @($catalog.Values | Where-Object scope -CEQ $scopeName | ForEach-Object id)
        if ((Get-PathKind $store) -eq 'directory') {
            $ids += @(foreach ($directory in [IO.Directory]::EnumerateDirectories($store)) {
                $name = [IO.Path]::GetFileName($directory)
                if ((Test-OcmiAddonId $name) -and (Get-PathKind (Join-Path $directory 'selection.json')) -ne 'missing') { $name }
            })
        }
        $ids = @($ids | Sort-Object -Unique)
    }
    foreach ($addonId in $ids) {
        $manifest = $null
        if ($catalog.ContainsKey($addonId) -and $catalog[$addonId].scope -ceq $scopeName) {
            $manifest = $catalog[$addonId]
        }
        $recordPath = Join-Path $store "$addonId/selection.json"
        try {
            $saved = Read-AddonSelection $recordPath $addonId
            if (-not $saved -and -not $manifest) { throw 'This add-on is not available for the selected scope.' }
            $hadSelection = $null -ne $saved
            $legacy = $null
            if (-not $saved -and $manifest -and $scopeName -ceq 'home' -and $addonId -cin $nativeHomeIds) {
                $legacy = Get-LegacyAddonChoice $addonId
            }
            if ($Mode -eq 'Inventory') {
                $selection = 'notConfigured'
                if ($saved) {
                    $selection = if ($saved.enabled) { 'enabled' } else { 'disabled' }
                } elseif ($legacy -and $legacy.choice -cne 'notConfigured') {
                    $selection = 'migrationPending'
                }
                $rows.Add([pscustomobject]@{
                    id = $addonId; selection = $selection; installedVersion = $saved.version
                    availableVersion = $manifest.version; compatible = [bool] $manifest.compatible
                })
                continue
            }
            $components = @()
            $generation = ''
            if ($manifest -and $manifest.compatible -and ($writing -or $saved.enabled)) {
                $components = @(Get-AddonComponents $manifest)
                $generation = Get-AddonGeneration $components
            }
            $operationError = $null
            if ($writing) {
                try {
                    $didChange = Set-AddonSelection $addonId $recordPath $saved $manifest $components $generation $legacy
                    $changed = $changed -or $didChange
                }
                catch { $operationError = $_.Exception.Message }
                $saved = Read-AddonSelection $recordPath $addonId
            }
            $result = Get-AddonResult $addonId $saved $manifest $components $generation $legacy
            if ($operationError) { $result | Add-Member -NotePropertyName operationError -NotePropertyValue $operationError }
            if ($Mode -eq 'Migrate' -and $hadSelection) { $result | Add-Member -NotePropertyName migration -NotePropertyValue 'alreadyRecorded' }
            $rows.Add($result)
        } catch {
            $rows.Add([pscustomobject]@{
                id = $addonId; selection = 'unverified'; detail = $_.Exception.Message
            })
        }
    }
} catch {
    $failure = $_.Exception.Message
} finally {
    if ($locked) { $lock.ReleaseMutex() }
    if ($lock) { $lock.Dispose() }
    if ($package) { $package.zip.Dispose() }
}

$status = 'verified'
$exitCode = 0
if ($failure -or $rows.selection -contains 'unverified' -or ($rows | Where-Object operationError)) {
    $status = 'unverified'
    $exitCode = 2
} elseif ($Mode -eq 'Inventory') {
    $status = 'inventoried'
} elseif ($rows | Where-Object {
    $_.selection -ceq 'migrationPending' -or ($_.migration -cne 'alreadyRecorded' -and
    $_.selection -ceq 'enabled' -and ($_.files.status -cne 'verified' -or
        $_.binding.status -cnotin @('verified', 'notApplicable') -or $_.entry.status -cnotin @('verified', 'notApplicable'))
    )
}) {
    $status = 'incomplete'
    $exitCode = 1
}
Write-AddonReport $status
exit $exitCode
