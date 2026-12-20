#Requires -Version 7.0
# Catalogs are open, verified 0.1.7 deliveries owned by the caller. Legacy
# selections identify bytes, but do not record which archive supplied them.
function Get-OcmiLegacyPackages($Catalogs) {
    $packages = @{}
    foreach ($catalog in $Catalogs) {
        if ($catalog.release.version -cne '0.1.7') { throw 'Expected a 0.1.7 package catalog.' }
        $entries = $catalog.entries
        $source = [ordered]@{}
        foreach ($key in 'archive','sha256','sourceCommit','version') { $source[$key] = $catalog.release.$key }
        foreach ($manifest in (Read-OcmiAddonCatalog).Values) {
            if ($manifest.scope -cne 'project') { continue }
            foreach ($lang in 'en','ru') {
                $components = @(Get-OcmiCatalogComponents $manifest $lang)
                $generation = Get-AddonGeneration $components $lang
                $key = "$($manifest.id)/$generation"
                if (!$packages.ContainsKey($key)) {
                    $packages[$key] = @{
                        manifest=$manifest; language=$lang; generation=$generation
                        entries=$entries; source=$source; components=$components
                    }
                }
            }
        }
    }
    return $packages
}

function Assert-OcmiLegacyPackageBytes($Directory,$Package) {
    $folders = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $files = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $null = $folders.Add($Directory)
    foreach ($part in $Package.components) {
        $path = Assert-OcmiPath "$Directory\$($part.target)"
        if ((Get-FileDigest $path) -cne $part.digest) { throw "Different bytes for the same version at $path." }
        $null = $files.Add($path)
        $parent = [IO.Path]::GetDirectoryName($path)
        while ($folders.Add($parent)) { $parent = [IO.Path]::GetDirectoryName($parent) }
    }
    foreach ($folder in $folders) {
        foreach ($child in [IO.Directory]::EnumerateFileSystemEntries($folder)) {
            if (!$folders.Contains($child) -and !$files.Contains($child)) { throw "Unexpected legacy package entry at $child." }
        }
    }
}

function Read-OcmiLegacyPackages($Project,$Language,$Packages) {
    $store = Assert-OcmiPath "$Project\.ocmi\system\skills\addons"
    if ((Get-PathKind $store) -eq 'missing') { return }
    foreach ($child in [IO.Directory]::GetFileSystemEntries($store) | Sort-Object -CaseSensitive) {
        $folder = Assert-OcmiPath $child
        $id = [IO.Path]::GetFileName($folder)
        if (!(Test-OcmiAddonId $id)) { throw "Unexpected legacy add-on at $folder." }
        foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($folder)) {
            if ([IO.Path]::GetFileName($entry) -cnotin 'selection.json','versions') {
                throw "Unexpected entry at $entry."
            }
        }
        $choice = Read-OcmiSelection (Assert-OcmiPath "$folder\selection.json") $id project $Language
        if (!$choice -or $null -ne $choice.bindingPath) { throw "Missing or unsupported selection at $folder." }
        $versions = Assert-OcmiPath "$folder\versions"
        $selected = $null
        foreach ($versionPath in [IO.Directory]::EnumerateFileSystemEntries($versions)) {
            $directory = Assert-OcmiPath $versionPath
            $gen = [IO.Path]::GetFileName($directory)
            $pkg = $Packages["$id/$gen"]
            if (!$pkg -or $gen -cne $pkg.generation) {
                throw "Unknown generation or different bytes for the same version at $directory. Supply the exact verified catalog."
            }
            Assert-OcmiLegacyPackageBytes $directory $pkg
            if ($choice.generation -ceq $gen) { $selected = $pkg }
        }
        if (!$selected) { throw "Missing selected generation at $folder." }
        $manifest = $selected.manifest
        $compat = $manifest.compatibility
        if ($selected.language -cne $choice.language -or $manifest.version -cne $choice.version -or
            $manifest.checks.Count -or 'SKILL.md' -cnotin @($manifest.files | ForEach-Object { $_.target }) -or
            [version]$compat.minimum -gt [version]'0.1.7' -or
            ($compat.maximumExclusive -and [version]$compat.maximumExclusive -le [version]'0.2.0')) {
            throw "Incompatible or inconsistent legacy selection at $folder."
        }
        [ordered]@{
            project=$Project; id=$id; path="$versions\$($choice.generation)"; generation=$choice.generation
            language=$choice.language; version=$choice.version; enabled=$choice.enabled; archive=$selected.source.archive
        }
    }
}

function Convert-OcmiLegacyLibrary($Projects,$Destination,$HomeId,$Language,$Catalogs) {
    $encoding = [Text.UTF8Encoding]::new($false,$true)
    Assert-OcmiId $HomeId
    if ($Language -cnotin 'en','ru') { throw 'Invalid legacy project language.' }
    $root = Assert-OcmiPath "$Destination\addons"
    $path = Assert-OcmiPath "$root\index.json"
    $before = Get-FileDigest $path
    $index = Read-OcmiRecord $path library 'homeId entries'
    Assert-OcmiLibraryIndex $index $HomeId
    $children = [IO.Directory]::GetFileSystemEntries($root)
    if ($index.entries.Count -or $children.Count -ne 1 -or $children[0] -cne $path) {
        throw 'Expected a fresh, empty staged library.'
    }
    $packages = Get-OcmiLegacyPackages $Catalogs
    $exceptions = [ordered]@{}
    $sources = @(foreach ($project in $Projects) {
        $exceptions.Add($project,@())
        Read-OcmiLegacyPackages $project $Language $packages
    })

    # Resolve all collisions before staging. A disabled copy alone cannot
    # establish a new default for previously unconfigured projects.
    $items = [ordered]@{}
    $versions = @{}
    $defaults = @{}
    foreach ($row in $sources) {
        $pair = "$($row.id)/$($row.language)"
        $key = "$pair/$($row.version)"
        if ($versions.ContainsKey($key) -and $versions[$key].generation -cne $row.generation) {
            throw "Different bytes for the same version $key at $($versions[$key].path) and $($row.path)."
        }
        $versions[$key] = $row
        if (!$items.Contains($row.id)) {
            $items[$row.id] = [ordered]@{id=$row.id; disabled=$false; defaults=[ordered]@{en=$null;ru=$null}; generations=@()}
        }
        if ($row.enabled -and (!$defaults[$pair] -or [version]$row.version -gt [version]$defaults[$pair].version)) {
            $defaults[$pair] = $row
            $items[$row.id].defaults[$row.language] = $row.generation
        }
    }
    $inherited = @(foreach ($project in $Projects) {
        foreach ($item in $items.Values) {
            $row = $sources | Where-Object { $_.project -ceq $project -and $_.id -ceq $item.id }
            $default = $defaults["$($item.id)/$Language"]
            if (!$row) {
                if ($default) {
                    [ordered]@{project=$project; id=$item.id; language=$Language; generation=$default.generation; version=$default.version}
                }
            } elseif (!$row.enabled) {
                $exceptions[$project] += [ordered]@{id=$item.id; mode='disabled'; generation=$null}
            } elseif ($row.generation -cne $default.generation) {
                $exceptions[$project] += [ordered]@{id=$item.id; mode='pinned'; generation=$row.generation}
            }
        }
        Assert-OcmiExceptions $exceptions[$project]
    })
    foreach ($key in ($versions.Keys | Sort-Object)) {
        $row = $versions[$key]
        $pkg = $packages["$($row.id)/$($row.generation)"]
        $entries = $pkg.entries
        $record = Install-OcmiGeneration $root $pkg.manifest $row.language $pkg.source
        if ($record.generation -cne $row.generation) { throw 'Staged generation differs from legacy selection.' }
        $file = Assert-OcmiPath "$root\$($row.id)\$($row.generation)\installed.json"
        $items[$row.id].generations += [ordered]@{
            generation=$row.generation; version=$row.version; language=$row.language
            summary=$pkg.manifest.summary; recordHash=(Get-FileDigest $file).ToLowerInvariant()
        }
    }
    $index.entries = @($items.Values)
    Assert-OcmiLibraryIndex $index $HomeId
    if ((Get-FileDigest (Assert-OcmiPath $path)) -cne $before) { throw 'Staged library changed.' }
    if ($index.entries.Count) { Write-OcmiRecord $path $index }
    return [ordered]@{exceptions=$exceptions; inherited=$inherited; sources=$sources}
}
