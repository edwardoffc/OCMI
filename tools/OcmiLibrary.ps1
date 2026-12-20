# The caller verifies the delivery and owns selection. Keep the 0.1.7 identity
# independent of the release containing the package and of installed.json.
function Get-OcmiPackageSources($Manifest, $Language) {
    if (-not (Test-OcmiAddonId $Manifest.id) -or $Language -isnot [string] -or $Language -cnotin 'en','ru') {
        throw 'Invalid package ID or language.'
    }
    $sources = [ordered]@{
        'addon.json' = "addons/$($Manifest.id)/addon.json"
        'README.md' = "addons/$($Manifest.id)/README.md"
    }
    foreach ($file in $Manifest.files) { $sources["files/$($file.target)"] = $file.sources.$Language }
    return $sources
}

function Get-OcmiCatalogComponents($Manifest, $Language) {
    $sources = Get-OcmiPackageSources $Manifest $Language
    foreach ($item in $sources.GetEnumerator()) {
        $entry = Get-ArchiveEntry $item.Value
        $stream = $entry.Open()
        try { $digest = Get-StreamHash $stream } finally { $stream.Dispose() }
        [pscustomobject]@{ target = $item.Key; digest = $digest; entry = $entry; bytes = $entry.Length }
    }
}

function Get-OcmiCatalogGeneration($Manifest, $Language) {
    return Get-AddonGeneration @(Get-OcmiCatalogComponents $Manifest $Language) $Language
}

function New-OcmiPackageRecord($Manifest, $Language, $Generation, $Source, $Components) {
    Assert-OcmiFields $Source 'archive sha256 version sourceCommit'
    $null = Get-OcmiAddonVersion $Source.version
    if ($Source.archive -isnot [string] -or $Source.archive.Contains('/') -or
        $Source.archive -notmatch '\.zip\z' -or -not (Test-RelativePath $Source.archive) -or
        $Source.sha256 -isnot [string] -or $Source.sha256 -notmatch '\A[0-9a-f]{64}\z' -or
        $Source.sourceCommit -isnot [string] -or $Source.sourceCommit -notmatch '\A[0-9a-f]{40}\z') {
        throw 'Invalid package source.'
    }
    $inventory = foreach ($component in $Components) {
        [ordered]@{ path = $component.target; bytes = $component.bytes; sha256 = $component.digest.ToLowerInvariant() }
    }
    return [ordered]@{
        kind = 'package'; schemaVersion = 1
        id = $Manifest.id; version = $Manifest.version; language = $Language; generation = $Generation
        source = $Source; scope = $Manifest.scope; compatibility = $Manifest.compatibility
        dependencies = $Manifest.dependencies; files = @($inventory)
    }
}

function Read-OcmiPackageDirectory($Directory, $Id, $Generation, $Language) {
    $record = Read-OcmiRecord "$Directory\installed.json" package 'id version language generation source scope compatibility dependencies files'
    $path = Assert-OcmiPath "$Directory\addon.json"
    $manifest = Read-OcmiAddonManifest -id $Id -installedText (Read-Text ([IO.File]::OpenRead($path)))
    $sources = Get-OcmiPackageSources $manifest $Language
    $directories = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $files = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $null = $directories.Add($Directory)
    $null = $files.Add("$Directory\installed.json")
    $components = foreach ($target in $sources.Keys) {
        $path = Assert-OcmiPath "$Directory\$target"
        $null = $files.Add($path)
        $parent = [IO.Path]::GetDirectoryName($path)
        while ($directories.Add($parent)) { $parent = [IO.Path]::GetDirectoryName($parent) }
        [pscustomobject]@{
            target = $target; digest = Get-FileDigest $path; bytes = [IO.FileInfo]::new($path).Length
        }
    }
    foreach ($folder in $directories) {
        foreach ($child in [IO.Directory]::EnumerateFileSystemEntries($folder)) {
            if (-not $directories.Contains($child) -and -not $files.Contains($child)) {
                throw "Unexpected package entry: $child."
            }
        }
    }
    if ((Get-AddonGeneration $components $Language) -cne $Generation) { throw "Package bytes changed: $Directory." }
    $expected = New-OcmiPackageRecord $manifest $Language $Generation $record.source $components
    foreach ($key in $expected.Keys) {
        $actual = ConvertTo-Json -InputObject $record[$key] -Depth 10 -Compress
        if (-not $actual.Equals((ConvertTo-Json -InputObject $expected[$key] -Depth 10 -Compress), [StringComparison]::Ordinal)) {
            throw "Package record mismatch in $key at $Directory."
        }
    }
    return $record
}

function Test-OcmiGeneration($Root, $Id, $Generation, $Language) {
    if (-not (Test-OcmiAddonId $Id) -or $Generation -isnot [string] -or $Generation -cnotmatch '\A[0-9a-f]{64}\z') {
        throw 'Invalid package identity.'
    }
    $directory = Assert-OcmiPath "$Root\$Id\$Generation"
    return Read-OcmiPackageDirectory $directory $Id $Generation $Language
}

function Install-OcmiGeneration($Root, $Manifest, $Language, $Source) {
    $components = @(Get-OcmiCatalogComponents $Manifest $Language)
    $generation = Get-AddonGeneration $components $Language
    $record = New-OcmiPackageRecord $Manifest $Language $generation $Source $components
    $store = Assert-OcmiPath "$Root\$($Manifest.id)"
    $destination = Assert-OcmiPath "$store\$generation"
    if ((Get-PathKind $destination) -ne 'missing') {
        return Test-OcmiGeneration $Root $Manifest.id $generation $Language
    }

    # An interrupted stage is never selectable. Preserve it for recovery.
    $stage = Assert-OcmiPath "$store\.stage-$([guid]::NewGuid())"
    if ((Get-PathKind $stage) -ne 'missing') { throw "Occupied staging path: $stage." }
    foreach ($component in $components) {
        $path = Assert-OcmiPath "$stage\$($component.target)"
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        [IO.Compression.ZipFileExtensions]::ExtractToFile($component.entry, $path, $false)
    }
    $output = [IO.File]::Open((Assert-OcmiPath "$stage\installed.json"), 'CreateNew', 'Write', 'None')
    try {
        $bytes = $encoding.GetBytes((ConvertTo-Json -InputObject $record -Depth 10))
        $output.Write($bytes, 0, $bytes.Length)
    } finally { $output.Dispose() }
    $null = Read-OcmiPackageDirectory $stage $Manifest.id $generation $Language
    [IO.Directory]::Move($stage, $destination)
    return Test-OcmiGeneration $Root $Manifest.id $generation $Language
}
