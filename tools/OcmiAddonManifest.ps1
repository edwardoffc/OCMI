function Convert-OcmiAddonJsonElement([System.Text.Json.JsonElement] $element) {
    switch ($element.ValueKind) {
        'Object' {
            $fields = [ordered]@{}
            $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            foreach ($property in $element.EnumerateObject()) {
                if (-not $names.Add($property.Name)) { throw "Duplicate JSON field: $($property.Name)." }
                $fields[$property.Name] = Convert-OcmiAddonJsonElement $property.Value
            }
            return [pscustomobject] $fields
        }
        'Array' {
            $items = [Collections.Generic.List[object]]::new()
            foreach ($value in $element.EnumerateArray()) {
                $items.Add((Convert-OcmiAddonJsonElement $value))
            }
            return ,$items.ToArray()
        }
        'String' { return $element.GetString() }
        'Number' {
            [long] $integer = 0
            if ($element.TryGetInt64([ref] $integer)) { return $integer }
            return $element.GetDouble()
        }
        'True' { return $true }
        'False' { return $false }
        'Null' { return $null }
    }
}

function ConvertFrom-OcmiAddonJson([string] $json) {
    $document = [System.Text.Json.JsonDocument]::Parse($json)
    try {
        if ($document.RootElement.ValueKind -ne 'Object') { throw 'A JSON object is required.' }
        return Convert-OcmiAddonJsonElement $document.RootElement
    } finally { $document.Dispose() }
}

function Assert-OcmiAddonFields($object, [string[]] $fields) {
    if ($object -isnot [pscustomobject]) { throw 'A JSON object is required.' }
    $names = @($object.PSObject.Properties.Name)
    if ($names.Count -ne $fields.Count -or @($names | Where-Object { $_ -cnotin $fields }).Count) {
        throw "Expected these JSON fields: $($fields -join ', ')."
    }
}

function Test-OcmiAddonId($id) {
    return $id -is [string] -and $id.Length -le 64 -and
        $id -cmatch '\A[a-z][a-z0-9]*(?:-[a-z0-9]+)*\z' -and (Test-RelativePath $id)
}

function Get-OcmiAddonVersion($value) {
    $version = $null
    if ($value -isnot [string] -or $value -notmatch '\A(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\z' -or
        -not [version]::TryParse($value, [ref] $version)) {
        throw 'A canonical X.Y.Z version is required.'
    }
    return $version
}

function Read-OcmiAddonManifest([string] $archivePath, [string] $id, [string] $installedText) {
    $installed = $PSBoundParameters.ContainsKey('installedText')
    if (-not $installed) { $installedText = Read-Text ((Get-ArchiveEntry $archivePath).Open()) }
    $manifest = ConvertFrom-OcmiAddonJson $installedText
    Assert-OcmiAddonFields $manifest @('schemaVersion', 'id', 'name', 'summary', 'version', 'scope', 'compatibility', 'dependencies', 'files', 'checks')
    if ($manifest.schemaVersion -isnot [long] -or $manifest.schemaVersion -ne 1 -or
        $manifest.id -isnot [string] -or $manifest.id -cne $id -or
        $manifest.name -isnot [string] -or [string]::IsNullOrWhiteSpace($manifest.name) -or
        $manifest.summary -isnot [string] -or [string]::IsNullOrWhiteSpace($manifest.summary) -or
        $manifest.scope -isnot [string] -or $manifest.scope -cnotin @('home', 'project') -or
        $manifest.dependencies -isnot [array] -or $manifest.files -isnot [array] -or $manifest.checks -isnot [array]) {
        throw 'Invalid schema version, identity, scope, or component list.'
    }
    $null = Get-OcmiAddonVersion $manifest.version
    Assert-OcmiAddonFields $manifest.compatibility @('minimum', 'maximumExclusive')
    $minimum = Get-OcmiAddonVersion $manifest.compatibility.minimum
    $maximum = $null
    if ($null -ne $manifest.compatibility.maximumExclusive) {
        $maximum = Get-OcmiAddonVersion $manifest.compatibility.maximumExclusive
        if ($maximum -le $minimum) { throw 'The exclusive maximum must exceed the minimum OCMI version.' }
    }

    $dependencyIds = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($dependency in $manifest.dependencies) {
        Assert-OcmiAddonFields $dependency @('id', 'kind')
        if (-not (Test-OcmiAddonId $dependency.id) -or -not $dependencyIds.Add($dependency.id) -or
            $dependency.kind -isnot [string] -or $dependency.kind -cnotin @('plugin', 'tool')) {
            throw 'Invalid or duplicate external dependency.'
        }
    }

    $targets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $sourcePrefix = "addons/$id/files/"
    foreach ($file in $manifest.files) {
        Assert-OcmiAddonFields $file @('target', 'sources')
        Assert-OcmiAddonFields $file.sources @('en', 'ru')
        if (-not (Test-ComponentPath $file.target) -or -not $targets.Add($file.target)) {
            throw 'Unsafe or duplicate add-on file target.'
        }
        foreach ($language in @('en', 'ru')) {
            $source = $file.sources.$language
            if (-not (Test-ComponentPath $source) -or -not $source.StartsWith($sourcePrefix, 'Ordinal')) {
                throw 'Add-on sources must stay within their own delivery files directory.'
            }
            if (-not $installed) { $null = Get-ArchiveEntry $source }
        }
    }
    Assert-ComponentTargets $targets 'Add-on targets have a file and directory collision.'

    $checks = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($check in $manifest.checks) {
        if ($check -isnot [string] -or $check -cnotin @('directoryBinding', 'homePersonalEntry') -or
            ($check -ceq 'homePersonalEntry' -and $manifest.scope -cne 'home') -or -not $checks.Add($check)) {
            throw 'Unsupported or duplicate add-on check for this scope.'
        }
    }
    if (-not $installed) { $null = Get-ArchiveEntry "addons/$id/README.md" }
    return $manifest
}

function Get-AddonGeneration($components, [string] $language) {
    $identity = [ordered]@{
        language = $language
        files = @($components | Select-Object target, digest)
    } | ConvertTo-Json -Depth 4 -Compress
    $stream = [IO.MemoryStream]::new($encoding.GetBytes($identity), $false)
    try { return (Get-StreamHash $stream).ToLowerInvariant() } finally { $stream.Dispose() }
}

function Read-OcmiAddonCatalog {
    $catalog = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($archivePath in $entries.Keys) {
        if ($archivePath -notmatch '\Aaddons[/\\]' -or $archivePath -notmatch '[/\\]addon\.json[/\\]?\z' -or
            $archivePath -cmatch '\Aaddons/[^/]+/files/') { continue }
        $location = [regex]::Match($archivePath, '\Aaddons/(?<id>[^/]+)/addon\.json\z')
        $id = $location.Groups['id'].Value
        if (-not $location.Success -or -not (Test-OcmiAddonId $id)) {
            throw "Invalid add-on manifest location: $archivePath."
        }
        try {
            $catalog.Add($id, (Read-OcmiAddonManifest $archivePath $id))
        } catch {
            throw "Invalid add-on manifest at ${archivePath}: $($_.Exception.Message)"
        }
    }
    return ,$catalog
}
