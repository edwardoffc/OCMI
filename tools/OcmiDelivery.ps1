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
    $document = [System.Text.Json.JsonDocument]::Parse($json)
    try {
        $fields = [ordered]@{}
        foreach ($item in $document.RootElement.EnumerateObject()) {
            if ($fields.Contains($item.Name)) { throw "Duplicate JSON field: $($item.Name)." }
            $fields[$item.Name] = switch ($item.Value.ValueKind) {
                'Number' { $item.Value.GetInt64() }
                'String' { $item.Value.GetString() }
                'True' { $true }
                'False' { $false }
                'Null' { $null }
                default { throw 'A flat JSON object is required.' }
            }
        }
        return [pscustomobject] $fields
    } finally { $document.Dispose() }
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

function Assert-OcmiRevision($Release, $Stream, [string] $VersionText) {
    $fields = @($Release.PSObject.Properties.Name)
    if ($fields.Count -ne 6 -or
        @($fields | Where-Object { $_ -cnotin 'product','version','tag','sourceCommit','sha256','archive' }).Count -or
        $Release.version -cne '0.2.0' -or $Release.tag -cne 'v0.2.0-r2' -or
        $Release.archive -cne 'ocmi-0.2.0-r2.zip' -or
        $VersionText -cnotmatch '(?m)^0\.2\.0 — revision 2 \(v0\.2\.0-r2\) for Windows\.$') {
        throw 'Expected the OCMI 0.2.0 revision 2 release.'
    }
    # git archive writes the 40-byte commit as the ZIP end record comment.
    # This cross-check does not replace independent verification of the tag.
    $tail = [byte[]]::new(62)
    $null = $Stream.Seek(-$tail.Length, [IO.SeekOrigin]::End)
    if ($Stream.Read($tail,0,$tail.Length) -ne $tail.Length -or
        [BitConverter]::ToString($tail,0,4) -cne '50-4B-05-06' -or
        $tail[20] -ne 40 -or $tail[21] -ne 0 -or
        [Text.Encoding]::ASCII.GetString($tail,22,40) -cne $Release.sourceCommit) {
        throw 'The ZIP commit differs from the release identity.'
    }
}

function Open-OcmiDelivery([string] $Delivery, [string] $scriptPath, [switch] $ArchiveOnly) {
    $zip = $null
    $archiveStream = $null
    try {
        $Delivery = Get-AbsolutePath $Delivery
        if ((Get-PathKind $Delivery) -ne 'directory') {
            throw 'Delivery must be an existing directory without redirects.'
        }
        $release = Read-Delivery
        $archiveStream = [IO.File]::OpenRead((Join-Path $Delivery $release.archive))
        if ((Get-StreamHash $archiveStream) -ne $release.sha256) {
            throw 'The ZIP SHA-256 differs from the release identity.'
        }
        $archiveStream.Position = 0
        Add-Type -AssemblyName System.IO.Compression
        $zip = [IO.Compression.ZipArchive]::new($archiveStream, [IO.Compression.ZipArchiveMode]::Read, $false)
        $entries = [Collections.Generic.Dictionary[string, IO.Compression.ZipArchiveEntry]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($entry in $zip.Entries) {
            if ($entries.ContainsKey($entry.FullName)) { throw 'The ZIP has ambiguous entries.' }
            $entries.Add($entry.FullName, $entry)
        }
        $versionText = Read-Text ((Get-ArchiveEntry 'VERSION.md').Open())
        $lines = [regex]::Matches($versionText, '(?m)^(?<version>[0-9]+\.[0-9]+\.[0-9]+)(?:[ \t].*)?$')
        if ($lines.Count -ne 1 -or $lines[0].Groups['version'].Value -cne $release.version) {
            throw 'VERSION.md in the ZIP does not establish the selected release version.'
        }
        if (!$ArchiveOnly -or $release.tag -eq 'v0.2.0-r2' -or
            $release.archive -eq 'ocmi-0.2.0-r2.zip' -or $versionText.Contains('v0.2.0-r2')) {
            Assert-OcmiRevision $release $archiveStream $versionText
        }
        # A previous release is a read-only baseline. Never load its scripts.
        if ($ArchiveOnly) { return [pscustomobject]@{ release = $release; zip = $zip; entries = $entries } }
        foreach ($file in @($scriptPath, (Join-Path ([IO.Path]::GetDirectoryName($scriptPath)) 'OcmiDelivery.ps1'))) {
            $entry = Get-ArchiveEntry ('tools/' + [IO.Path]::GetFileName($file))
            $stream = $entry.Open()
            try {
                if ((Get-PathKind $file) -ne 'file' -or (Get-FileDigest $file) -ne (Get-StreamHash $stream)) {
                    throw 'A running tool differs from the verified archive.'
                }
            } finally { $stream.Dispose() }
        }
        return [pscustomobject]@{ release = $release; zip = $zip; entries = $entries }
    } catch {
        if ($zip) { $zip.Dispose() }
        if ($archiveStream) { $archiveStream.Dispose() }
        throw
    }
}

function Read-QualityComponents {
    $raw = Read-Text ((Get-ArchiveEntry 'quality-components.json').Open())
    if ($raw.TrimStart()[0] -ne '[') { throw 'The quality component list must be an array.' }
    foreach ($row in @($raw | ConvertFrom-Json)) {
        if ($row.target -cnotmatch '^skills/.+' -or -not (Test-RelativePath $row.target) -or $row.mode -cne 'exact' -or
            $row.when -cne 'base') { throw 'Invalid quality component target or mode.' }
        $row
    }
}

function Test-ComponentPath($path) {
    return $path -is [string] -and (Test-RelativePath $path)
}

function Register-Component($row, $ids, $targets, [string] $idPattern) {
    return $row.id -is [string] -and $row.id -match $idPattern -and $ids.Add($row.id) -and
        (Test-ComponentPath $row.target) -and $targets.Add($row.target)
}

function Assert-ComponentSources($row, [string] $invalidPathMessage) {
    foreach ($language in @('en', 'ru')) {
        $source = $row.sources.$language
        if ($invalidPathMessage -and -not (Test-ComponentPath $source)) { throw $invalidPathMessage }
        $null = Get-ArchiveEntry $source
    }
}

function Assert-ComponentTargets($targets, [string] $collisionMessage) {
    foreach ($target in $targets) {
        $ancestor = $target
        while ($ancestor.Contains('/')) {
            $ancestor = $ancestor.Substring(0, $ancestor.LastIndexOf('/'))
            if ($targets.Contains($ancestor)) { throw $collisionMessage }
        }
    }
}
