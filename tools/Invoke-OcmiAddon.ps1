#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Catalog', 'Inventory', 'List', 'Verify', 'Connect', 'Disconnect', 'Update', 'Migrate')] [string] $Mode = 'List',
    [ValidateSet('Home', 'Project')] [string] $Scope,
    [string] $Root,
    [Parameter(Mandatory)] [string] $Delivery,
    [string] $CatalogDelivery,
    [switch] $Offline,
    [string] $RollbackVersion,
    [string] $Id,
    [string] $BindingPath,
    [string] $LegacyBackup,
    [string] $HomePath,
    [string[]] $AvailableDependency = @(),
    [string[]] $UnavailableDependency = @()
)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false, $true)
$scopeName = if ($Mode -eq 'Catalog') { 'catalog' } else { ([string] $Scope).ToLowerInvariant() }
$rows = [Collections.Generic.List[object]]::new()
$package = $null
$catalogPackage = $null
$catalogStatus = 'unavailable'
$catalogRelease = $null
$lock = $null
$locked = $false
$changed = $false
$failure = $null
$nativeHomeIds = @('personal-memory', 'tooldata')
$personalEntry = '00_OCMI_Sync/personal/AGENTS.md'

function Read-AddonSetup {
    if ($Scope -eq 'Home') {
        return (Read-OcmiHomeSetup $Root).config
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

function Assert-LegacyBackup {
    $originals = Get-AbsolutePath $LegacyBackup
    if ((Get-OcmiPlacementDirectoryKind $originals @($Root, $Delivery)) -ne 'directory' -or
        -not (Test-OcmiLegacyHome $originals)) {
        throw 'Select the separate verified 0.1.5 originals containing VERSION.md and LOCAL.md.'
    }
    $previous = (Read-OcmiHomeSetup $Root $originals).config
    foreach ($field in @('language','personal','toolData','toolDataPath')) {
        if ($previous.$field -cne $setup.$field) { throw "Legacy setup differs from the saved original at $field." }
    }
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
                $digest = Get-FileDigest $path
                if ($null -eq $component.digest) {
                    $component.digest = $digest
                } elseif ($digest -ne $component.digest) {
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

function Test-AddonCompatibility($manifest) {
    $maximum = $manifest.compatibility.maximumExclusive
    return $installedVersion -ge [version] $manifest.compatibility.minimum -and
        ($null -eq $maximum -or $installedVersion -lt [version] $maximum)
}

function Get-AddonComparison($saved, $manifest, $generation) {
    if ($catalogStatus -notin @('available', 'empty')) { return 'unknown' }
    if (-not $manifest) { return 'absent' }
    if (-not $saved.generation) { return 'notInstalled' }
    $direction = ([version] $manifest.version).CompareTo([version] $saved.version)
    if ($direction -lt 0) { return 'older' }
    if ($direction -gt 0) { return 'newer' }
    if ($saved.generation -cne $generation) { return 'differentBytes' }
    return 'equal'
}

function Read-SelectedGeneration($saved, $components, $generation) {
    $state = [pscustomobject]@{ files = New-Check 'notApplicable' '' ''; manifest = $null; compatible = $null }
    if (-not $saved.generation) { return $state }
    $directory = Join-Path $store "$($saved.id)/versions/$($saved.generation)"
    $path = Join-Path $directory 'addon.json'
    try {
        $kind = Get-PathKind $path
        if ($kind -eq 'missing') {
            $state.files = New-Check 'missing' $path 'The selected manifest is absent.'
            return $state
        }
        if ($kind -ne 'file') { throw 'The selected manifest is not a direct file.' }
        $local = Read-OcmiAddonManifest -id $saved.id -installedText (Read-Text ([IO.File]::OpenRead($path)))
        if ($local.scope -cne $scopeName -or $local.version -cne $saved.version) {
            throw 'The installed manifest disagrees with the selected scope or version.'
        }
        # Reconstruct the same ordered identity as Connect, even without a catalog.
        $targets = @('addon.json', 'README.md') + @($local.files | ForEach-Object { "files/$($_.target)" })
        $files = foreach ($target in $targets) { [pscustomobject]@{ target = $target; digest = $null } }
        $state.files = Test-AddonComponents $directory $files
        if ($state.files.status -ceq 'verified' -and (Get-AddonGeneration $files $saved.language) -cne $saved.generation) {
            $state.files = New-Check 'conflict' $directory 'Installed bytes differ from the selected generation.'
        }
        if ($state.files.status -ne 'verified') {
            # Only the identical catalog generation can isolate a changed file by path.
            if ($generation -ceq $saved.generation) {
                $detail = Test-AddonComponents $directory $components
                if ($detail.status -ne 'verified') { $state.files = $detail }
            }
            return $state
        }
        $state.files.detail = 'Installed files match the selected generation.'
        $state.manifest = $local
        $state.compatible = Test-AddonCompatibility $local
    } catch {
        $state.files = New-Check 'conflict' $path $_.Exception.Message
    }
    return $state
}

function Get-AddonBinding($manifest, [string] $path) {
    if ('directoryBinding' -cnotin $manifest.checks) { return New-Check 'notApplicable' '' '' }
    if (-not $path) { return New-Check 'missing' '' 'An approved absolute directory binding is required.' }
    switch (Get-OcmiPlacementDirectoryKind $path @($Root, $Delivery, $CatalogDelivery)) {
        'directory' { return New-Check 'verified' $path 'The recorded directory is directly accessible.' }
        'missing' { return New-Check 'missing' $path 'The recorded directory is absent.' }
        default { return New-Check 'conflict' $path 'The recorded directory is blocked, redirected, unreadable or overlaps the OCMI root or delivery.' }
    }
}

function Get-PersonalAddonSource([string] $template) {
    $path = "templates/$template/AGENTS.md"
    if ($language -ceq 'ru') { $path = 'locales/ru/' + $path }
    # The catalog supplies package data only. Routing templates belong to the base.
    $entries = $package.entries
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

function Write-AddonRecord([string] $path, $selection, $before) {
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

function Set-AddonSelection([string] $addonId, [string] $recordPath, $saved, $manifest, $components, [string] $generation, $legacy, $state, $comparison) {
    if ($Mode -eq 'Disconnect') {
        if ($saved -and $saved.enabled) {
            $before = $saved.PSObject.Copy()
            $saved.enabled = $false
            return Write-AddonRecord $recordPath $saved $before
        }
        return $false
    }
    if ($Mode -eq 'Update' -and (-not $saved -or -not $saved.enabled)) {
        if ($RollbackVersion) { throw 'Update cannot roll back an inactive selection.' }
        return $false
    }
    if ($Mode -eq 'Migrate' -and ($saved -or $legacy.choice -ceq 'notConfigured')) { return $false }
    if (-not $manifest -or -not $manifest.compatible) {
        throw 'The selected add-on is unavailable for this scope or incompatible with the installed OCMI version.'
    }
    if ($saved.generation -and $state.files.status -cne 'verified' -and
        -not ($state.files.status -ceq 'missing' -and $comparison -ceq 'equal')) {
        throw "Restore the selected generation before switching packages. $($state.files.detail) $($state.files.path)"
    }
    if ($comparison -ceq 'differentBytes') {
        throw 'This version has different package bytes. Keep the recorded generation and resolve the reissue.'
    }
    if ($comparison -ceq 'older') {
        if ($RollbackVersion -cne $manifest.version) {
            throw "Downgrade blocked. An explicit rollback to $($manifest.version) is required."
        }
    } elseif ($RollbackVersion) {
        throw 'RollbackVersion must select an older version from this catalog.'
    }
    if ($Mode -eq 'Migrate' -and $legacy.choice -ceq 'declined') {
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($recordPath))
        return Write-AddonRecord $recordPath (New-AddonSelection $addonId $null $null $null $false) $null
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
    $selectionChanged = Write-AddonRecord $recordPath $next $saved
    return $generationInstalled -or $selectionChanged -or [bool] $missingEntry
}

function Get-AddonResult([string] $addonId, $saved, $manifest, $state, $comparison, $legacy) {
    $selection = 'notConfigured'
    $payload = $null
    $description = $state.manifest ?? $manifest
    $binding = New-Check 'notApplicable' '' ''
    $entry = New-Check 'notApplicable' '' ''
    if (-not $saved -and $legacy -and $legacy.choice -cne 'notConfigured') {
        $selection = 'migrationPending'
        if ($legacy.choice -ceq 'enabled' -and $manifest) {
            $binding = Get-AddonBinding $manifest $legacy.bindingPath
            $entry = Get-AddonEntry $manifest
        }
    }
    if ($saved) {
        $selection = Get-OcmiSelectionStatus $saved
        if (-not $saved.enabled -and $saved.bindingPath) {
            $binding = New-Check 'notApplicable' $saved.bindingPath 'The directory binding is retained without probing it.'
        }
        if ($saved.enabled -and $state.manifest) {
            $binding = Get-AddonBinding $state.manifest $saved.bindingPath
            $entry = Get-AddonEntry $state.manifest
            if ($state.compatible -and $binding.status -in @('verified','notApplicable') -and
                $entry.status -in @('verified','notApplicable')) {
                $payload = Join-Path $state.files.path 'files'
            }
        }
    }
    $dependencies = @(foreach ($dependency in $description.dependencies) {
        $status = 'notChecked'
        if ($dependency.id -cin $AvailableDependency) { $status = 'available' }
        if ($dependency.id -cin $UnavailableDependency) { $status = 'unavailable' }
        $observation = if ($status -ne 'notChecked') { 'caller' } else { 'none' }
        [pscustomobject]@{ id = $dependency.id; kind = $dependency.kind; status = $status; observation = $observation }
    })
    return [pscustomobject]@{
        id = $addonId; name = $description.name; summary = $description.summary; selection = $selection
        legacyChoice = $legacy.choice
        installedVersion = $saved.version; availableVersion = $manifest.version; compatible = $manifest.compatible
        installedCompatible = $state.compatible; comparison = $comparison
        workflowPath = $payload; files = $state.files; binding = $binding; entry = $entry; dependencies = $dependencies
    }
}

function Write-AddonReport([string] $status) {
    $reportedRoot = if ($Mode -eq 'Catalog') { '' } else { $Root }
    $result = [ordered]@{
        status = $status; scope = $scopeName; root = $reportedRoot; mode = $Mode; version = $release.version
        catalogStatus = $catalogStatus; catalogCommit = $catalogRelease.sourceCommit; catalogSHA256 = $catalogRelease.sha256
        sourceCommit = $release.sourceCommit; changed = $changed; addons = $rows.ToArray(); error = $failure
    }
    if ($Mode -eq 'Verify') { $result.filterId = [string] $Id }
    $json = $result | ConvertTo-Json -Depth 8
    [regex]::Replace($json, '[^\x00-\x7f]', { param($match) '\u{0:x4}' -f [int][char]$match.Value })
}

try {
    $writing = $Mode -in @('Connect', 'Disconnect', 'Update', 'Migrate')
    if ($Offline -and ($writing -or $Mode -eq 'Catalog' -or $PSBoundParameters.ContainsKey('CatalogDelivery'))) {
        throw 'Offline is only for local Inventory, List or Verify without CatalogDelivery.'
    }
    if ($PSBoundParameters.ContainsKey('CatalogDelivery') -and (-not $CatalogDelivery -or $Mode -eq 'Migrate')) {
        throw 'Provide a catalog delivery only outside migration.'
    }
    if ($PSBoundParameters.ContainsKey('RollbackVersion') -and ($Mode -notin @('Connect','Update') -or -not $RollbackVersion)) {
        throw 'Select a rollback version only for Connect or Update.'
    }
    if ($PSBoundParameters.ContainsKey('LegacyBackup') -and ($Mode -ne 'Migrate' -or -not $LegacyBackup)) {
        throw 'Use LegacyBackup only for the first migration from 0.1.5.'
    }
    if ($PSBoundParameters.ContainsKey('HomePath') -and ($Scope -ne 'Project' -or -not $HomePath)) {
        throw 'Use HomePath only with the selected project.'
    }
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
        if ((Get-FileHash -InputStream $libraryStream -Algorithm SHA256).Hash -ne '42FF426F96595AC7499CE1FBF494E30071B2CA287913C4355902958E8B036BA7') {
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
    if ($RollbackVersion) { $null = Get-OcmiAddonVersion $RollbackVersion }
    if ($Mode -ne 'Catalog') { $Root = Get-AbsolutePath $Root }
    if ($CatalogDelivery) {
        $CatalogDelivery = Get-AbsolutePath $CatalogDelivery
        if ($Mode -ne 'Catalog' -and ((Test-WithinPath $Root $CatalogDelivery) -or (Test-WithinPath $CatalogDelivery $Root))) {
            throw 'Select a catalog delivery separate from the selected root.'
        }
    } else { $CatalogDelivery = $Delivery }
    $catalog = @{}
    if ($Offline) {
        $catalogStatus = 'offline'
    } else {
        try {
            $catalogRelease = $release
            if ($CatalogDelivery -ine $Delivery) {
                $catalogRelease = $null
                # Verify the second extraction against its ZIP, but never execute its tools.
                $catalogTool = Join-Path $CatalogDelivery 'source/tools/Invoke-OcmiAddon.ps1'
                $catalogPackage = Open-OcmiDelivery $CatalogDelivery $catalogTool
                $entries = $catalogPackage.entries
                $catalogRelease = $catalogPackage.release
            }
            $catalogStatus = 'invalid'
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
            $catalogStatus = if ($catalog.Count) { 'available' } else { 'empty' }
        } catch {
            # A bad catalog must never yield a partial set of trusted write targets.
            $catalog = @{}
            $failure = $_.Exception.Message
            if ($Mode -eq 'Catalog') { throw }
            $writing = $false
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
        Resolve-OcmiBackupPlacement $HomePath $Root $Delivery -ScopeOnly
        if ($catalogPackage) { Resolve-OcmiBackupPlacement $HomePath $Root $CatalogDelivery -ScopeOnly }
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
        $compatible = Test-AddonCompatibility $manifest
        $manifest | Add-Member -NotePropertyName compatible -NotePropertyValue $compatible
    }
    if ($Mode -eq 'Migrate' -and $writing) {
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
    $migrating = @{}
    if ($Mode -eq 'Migrate' -and $writing) {
        $ids = $nativeHomeIds
        if ($LegacyBackup) { Assert-LegacyBackup }
        foreach ($nativeId in $ids) {
            if (-not $catalog.ContainsKey($nativeId) -or -not $catalog[$nativeId].compatible) {
                throw "The delivery lacks a compatible native home add-on: $nativeId."
            }
            $choice = Get-OcmiHomeChoice $Root $setup $nativeId -ImportLegacy:([bool] $LegacyBackup)
            $migrating[$nativeId] = $choice
            if ($choice.status -ceq 'enabled') {
                $null = Confirm-AddonPlacement $catalog[$nativeId] $choice.bindingPath
            }
        }
    } elseif (-not $Id) {
        $ids = @($catalog.Values | Where-Object scope -CEQ $scopeName | ForEach-Object id)
        if ($Scope -eq 'Home') {
            if ($setup.personal -cne 'notConfigured') { $ids += 'personal-memory' }
            if ($setup.toolData -cne 'notConfigured') { $ids += 'tooldata' }
        }
        if ((Get-PathKind $store) -eq 'directory') {
            $ids += @(foreach ($directory in [IO.Directory]::EnumerateDirectories($store)) {
                $name = [IO.Path]::GetFileName($directory)
                if (Test-OcmiAddonId $name) { $name }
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
            $legacy = $null
            if ($scopeName -ceq 'home' -and $addonId -cin $nativeHomeIds) {
                $choice = if ($Mode -eq 'Migrate' -and $writing) { $migrating[$addonId] }
                          else { Get-OcmiHomeChoice $Root $setup $addonId }
                $saved = $choice.record
                if (-not $saved) {
                    $legacy = [pscustomobject]@{ choice = $choice.status; bindingPath = $choice.bindingPath }
                    if ($choice.pending -and $writing -and $Mode -ne 'Migrate') {
                        throw 'Finish the preserving migration before changing the legacy choice.'
                    }
                }
            } else {
                $saved = Read-OcmiSelection $recordPath $addonId $scopeName $language
                if (-not $saved -and (Get-PathKind (Join-Path $store $addonId)) -ne 'missing') {
                    throw "Missing selection at $recordPath. Restore the recorded choice before continuing."
                }
            }
            if (-not $saved -and -not $manifest -and -not $legacy) { throw 'This add-on is not available for the selected scope.' }
            $hadSelection = $null -ne $saved
            $components = @()
            $generation = ''
            if ($manifest -and ($writing -or $saved.generation)) {
                $components = @(Get-AddonComponents $manifest)
                $generation = Get-AddonGeneration $components $language
            }
            $comparison = Get-AddonComparison $saved $manifest $generation
            if ($Mode -eq 'Inventory') {
                $selection = 'notConfigured'
                if ($saved) {
                    $selection = Get-OcmiSelectionStatus $saved
                } elseif ($legacy -and $legacy.choice -cne 'notConfigured') {
                    $selection = 'migrationPending'
                }
                $rows.Add([pscustomobject]@{
                    id = $addonId; selection = $selection; installedVersion = $saved.version
                    availableVersion = $manifest.version; compatible = $manifest.compatible; comparison = $comparison
                })
                continue
            }
            $state = Read-SelectedGeneration $saved $components $generation
            $operationError = $null
            if ($writing) {
                try {
                    $didChange = Set-AddonSelection $addonId $recordPath $saved $manifest $components $generation $legacy $state $comparison
                    $changed = $changed -or $didChange
                }
                catch { $operationError = $_.Exception.Message }
                $saved = Read-OcmiSelection $recordPath $addonId $scopeName $language
                $state = Read-SelectedGeneration $saved $components $generation
                $comparison = Get-AddonComparison $saved $manifest $generation
            }
            $result = Get-AddonResult $addonId $saved $manifest $state $comparison $legacy
            if ($operationError) { $result | Add-Member -NotePropertyName operationError -NotePropertyValue $operationError }
            if ($Mode -eq 'Migrate' -and $hadSelection) { $result | Add-Member -NotePropertyName migration -NotePropertyValue 'alreadyRecorded' }
            $rows.Add($result)
        } catch {
            $rows.Add([pscustomobject]@{
                id = $addonId; selection = 'unverified'; detail = $_.Exception.Message
            })
        }
    }
    if ($writing -and $Mode -eq 'Migrate' -and $LegacyBackup -and ($migrating.Values | Where-Object pending) -and
        $rows.selection -notcontains 'unverified' -and -not ($rows | Where-Object operationError)) {
        # Keep proof of the one-time import outside both package directories. No choices or paths are copied.
        $null = Write-AddonRecord (Join-Path $store 'legacy-imported.json') ([ordered]@{ schemaVersion = 1 }) $null
        $changed = $true
    }
} catch {
    $failure = $_.Exception.Message
} finally {
    if ($locked) { $lock.ReleaseMutex() }
    if ($lock) { $lock.Dispose() }
    if ($catalogPackage) { $catalogPackage.zip.Dispose() }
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
    $_.selection -ceq 'enabled' -and ($_.files.status -cne 'verified' -or -not $_.installedCompatible -or
        $_.binding.status -cnotin @('verified', 'notApplicable') -or $_.entry.status -cnotin @('verified', 'notApplicable'))
    )
}) {
    $status = 'incomplete'
    $exitCode = 1
}
Write-AddonReport $status
exit $exitCode
