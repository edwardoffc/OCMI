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

function Get-OcmiPlacementDirectoryKind([string] $path, [string[]] $separateFrom) {
    $path = Get-AbsolutePath $path
    if ($path.Length -le 3) { return 'conflict' }
    foreach ($root in $separateFrom) {
        if (-not $root) { continue }
        $root = Get-AbsolutePath $root
        if ((Test-WithinPath $path $root) -or (Test-WithinPath $root $path)) { return 'conflict' }
    }
    $kind = Get-PathKind $path
    if ($kind -cin @('directory', 'missing')) { return $kind }
    return 'conflict'
}

function Read-OcmiPlacementBlock([string] $text, [string] $name, [switch] $Optional) {
    $markers = [regex]::Matches($text, '(?m)^[ \t]*<!--[ \t]*/?[ \t]*' + $name + '\b')
    if ($Optional -and $markers.Count -eq 0) { return $null }
    $pattern = '(?m)^<!-- ' + $name + ' -->[ \t]*\n[ \t]*\x60{3}json[ \t]*\n(?<json>[\s\S]*?)\n[ \t]*\x60{3}[ \t]*\n<!-- /' + $name + ' -->[ \t]*$'
    $block = [regex]::Match($text, $pattern)
    if ($markers.Count -ne 2 -or -not $block.Success) { throw "A single marked $name record is required." }
    return ConvertFrom-FlatJson $block.Groups['json'].Value
}

function Test-OcmiPlacementRecord($record, [string[]] $fields) {
    $names = @($record.PSObject.Properties.Name)
    return $names.Count -eq $fields.Count -and @($names | Where-Object { $_ -cnotin $fields }).Count -eq 0 -and
        ($record.schemaVersion -is [int] -or $record.schemaVersion -is [long]) -and $record.schemaVersion -eq 1
}

function Read-OcmiHomeSetup([string] $HomePath, [string] $SourcePath = $HomePath) {
    $path = Join-Path $SourcePath 'LOCAL.md'
    if ((Get-PathKind $path) -ne 'file') { throw "A direct local setup record is required at $path." }
    $local = Read-Text ([IO.File]::OpenRead($path))
    $setup = Read-OcmiPlacementBlock $local 'ocmi-home-config'
    $fields = @('schemaVersion', 'language', 'home', 'personal', 'toolData', 'toolDataPath')
    $states = @('enabled', 'declined', 'notConfigured')
    if (-not (Test-OcmiPlacementRecord $setup $fields) -or $setup.home -isnot [string] -or
        (Get-AbsolutePath $setup.home) -ine $HomePath -or $setup.language -isnot [string] -or
        $setup.language -cnotin @('en', 'ru') -or $setup.personal -isnot [string] -or $setup.toolData -isnot [string] -or
        $setup.personal -cnotin $states -or $setup.toolData -cnotin $states -or
        ($null -ne $setup.toolDataPath -and $setup.toolDataPath -isnot [string])) {
        throw "Invalid setup fields, language or home binding in $path."
    }
    $placement = Read-OcmiPlacementBlock $local 'ocmi-placement' -Optional
    if ($placement -and (-not (Test-OcmiPlacementRecord $placement @('schemaVersion', 'backupRoot')) -or
            ($null -ne $placement.backupRoot -and $placement.backupRoot -isnot [string]))) {
        throw "Invalid placement record in $path."
    }
    $backupRoot = if ($null -ne $placement.backupRoot) { Get-AbsolutePath $placement.backupRoot }
    return [pscustomobject]@{ config = $setup; backupRoot = $backupRoot }
}

function Test-OcmiLegacyHome([string] $path) {
    $version = Join-Path $path 'VERSION.md'
    if ((Get-PathKind $version) -ne 'file' -or
        (Get-PathKind (Join-Path $path 'instructions/ADDONS.md')) -ne 'missing') { return $false }
    $lines = [regex]::Matches((Read-Text ([IO.File]::OpenRead($version))), '(?m)^(\d+\.\d+\.\d+)(?:[ \t].*)?$')
    return $lines.Count -eq 1 -and $lines[0].Groups[1].Value -ceq '0.1.5'
}

function Read-OcmiSelection([string] $path, [string] $id, [string] $scopeName, [string] $language) {
    $kind = Get-PathKind $path
    if ($kind -eq 'missing') { return $null }
    if ($kind -ne 'file') { throw "The selection is blocked, redirected or unreadable at $path." }
    $record = ConvertFrom-FlatJson (Read-Text ([IO.File]::OpenRead($path)))
    $fields = @('schemaVersion', 'id', 'scope', 'enabled', 'version', 'language', 'generation', 'bindingPath')
    if (-not (Test-OcmiPlacementRecord $record $fields) -or $record.id -isnot [string] -or $record.id -cne $id -or
        $record.scope -isnot [string] -or $record.scope -cne $scopeName -or $record.enabled -isnot [bool] -or
        $record.language -isnot [string] -or $record.language -cnotin @('en', 'ru') -or
        ($record.enabled -and $record.language -cne $language)) {
        throw "Invalid selection fields, scope or language at $path."
    }
    if ($null -eq $record.version -and $null -eq $record.generation -and $null -eq $record.bindingPath -and
        -not $record.enabled -and $scopeName -ceq 'home' -and $id -cin @('personal-memory','tooldata')) {
        return $record
    }
    $parsed = $null
    if ($record.version -isnot [string] -or $record.version -cnotmatch '\A(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\z' -or
        -not [version]::TryParse($record.version, [ref] $parsed) -or $record.generation -isnot [string] -or
        $record.generation -cnotmatch '\A[0-9a-f]{64}\z') {
        throw "Invalid selection version or generation at $path."
    }
    if (($id -ceq 'tooldata' -and $null -eq $record.bindingPath) -or
        ($null -ne $record.bindingPath -and ($id -ceq 'personal-memory' -or $record.bindingPath -isnot [string] -or
            (Get-AbsolutePath $record.bindingPath) -cne $record.bindingPath))) {
        throw "Invalid directory binding at $path."
    }
    return $record
}

function Get-OcmiSelectionStatus($record) {
    if (-not $record) { return 'notConfigured' }
    if ($record.enabled) { return 'enabled' }
    if ($null -eq $record.generation) { return 'declined' }
    return 'disabled'
}

function Get-OcmiHomeChoice([string] $HomePath, $setup, [string] $id, [switch] $ImportLegacy) {
    $directory = Join-Path $HomePath "skills/addons/$id"
    $path = Join-Path $directory 'selection.json'
    $saved = Read-OcmiSelection $path $id 'home' $setup.language
    $status = Get-OcmiSelectionStatus $saved
    $binding = $saved.bindingPath
    $pending = $false
    if (-not $saved) {
        # A selection can disappear after Disconnect. Never infer consent from an old LOCAL field.
        if ((Get-PathKind $directory) -ne 'missing') {
            throw "Missing selection at $path. Restore the recorded choice before continuing."
        }
        $status = if ($id -ceq 'personal-memory') { $setup.personal } else { $setup.toolData }
        $pending = $status -cne 'notConfigured'
        if ($pending -and (Get-PathKind (Join-Path $HomePath 'skills/addons/legacy-imported.json')) -ne 'missing') {
            throw "Legacy migration already recorded. Restore the missing selection at $path."
        }
        if ($pending -and -not $ImportLegacy -and -not (Test-OcmiLegacyHome $HomePath)) {
            throw "Missing selection at $path. Restore it or supply the verified 0.1.5 originals for first migration."
        }
        if ($id -ceq 'tooldata') {
            if ($status -ceq 'enabled') { $binding = Get-AbsolutePath $setup.toolDataPath }
            elseif ($null -ne $setup.toolDataPath) { throw 'Inactive legacy ToolData must have a null binding.' }
        }
    }
    return [pscustomobject]@{
        path = $path; status = $status; record = $saved; bindingPath = $binding; pending = $pending
    }
}

function Resolve-OcmiBackupPlacement([string] $HomePath, [string] $ProjectPath, [string] $Delivery,
    [string] $BackupPath, [string] $OperationId, [switch] $AllowProjectRetry, [switch] $ScopeOnly, [switch] $AllowHomeRetry) {
    if ($OperationId -and ($OperationId -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_-]{0,99}\z' -or
            -not (Test-RelativePath $OperationId))) { throw 'OperationId must be a single safe identifier.' }
    if ($Delivery) {
        $Delivery = Get-AbsolutePath $Delivery
        if ((Get-OcmiPlacementDirectoryKind $Delivery) -ne 'directory') { throw 'Select a direct delivery directory.' }
    }
    $personal = $toolData = $settings = $null
    if ($HomePath) {
        $HomePath = Get-AbsolutePath $HomePath
        if ((Get-OcmiPlacementDirectoryKind $HomePath @($Delivery)) -ne 'directory') {
            throw 'Select an existing home separate from the delivery.'
        }
        $settings = Read-OcmiHomeSetup $HomePath
        $personal = Get-OcmiHomeChoice $HomePath $settings.config 'personal-memory'
        $toolData = Get-OcmiHomeChoice $HomePath $settings.config 'tooldata'
    }
    if ($ProjectPath) {
        $ProjectPath = Get-AbsolutePath $ProjectPath
        if ((Get-OcmiPlacementDirectoryKind $ProjectPath @($Delivery)) -ne 'directory') {
            throw 'Select an existing project separate from the delivery.'
        }
        if ($ProjectPath -match '\\00_OCMI_Sync\\personal(?:\\|$)' -or
            ($HomePath -and (Test-WithinPath $ProjectPath $HomePath))) {
            if (-not $HomePath -or $personal.status -cne 'enabled' -or $personal.pending -or
                [IO.Path]::GetDirectoryName($ProjectPath) -ine (Join-Path $HomePath '00_OCMI_Sync/personal/10-projects')) {
                throw 'A personal project requires its selected home, enabled personal memory and a direct child of 10-projects.'
            }
        } elseif ($HomePath -and (Test-WithinPath $HomePath $ProjectPath)) {
            throw 'The selected project contains the home.'
        }
    }
    if ($ScopeOnly) { return }
    $separateFrom = @($HomePath, $ProjectPath, $Delivery)
    $result = [pscustomobject]@{
        status = 'needsBackupLocation'; home = $HomePath; project = $ProjectPath; toolDataPath = $null
        backupRoot = $null; backupPath = $null; backupSource = $null
        personal = $personal.status; toolData = $toolData.status; language = $settings.config.language
        migrationPending = [bool] ($personal.pending -or $toolData.pending)
    }
    if ($BackupPath) {
        $result.backupPath = Get-AbsolutePath $BackupPath
        $result.backupRoot = [IO.Path]::GetDirectoryName($result.backupPath)
        $result.backupSource = 'explicit'
    } elseif ($HomePath) {
        if ($settings.backupRoot) {
            $result.backupRoot = $settings.backupRoot
            $result.backupSource = 'configured'
            if ((Get-OcmiPlacementDirectoryKind $result.backupRoot $separateFrom) -ne 'directory') {
                throw 'The configured backup root must be an existing directory separate from home, project and delivery.'
            }
        } else {
            if ($toolData.status -ceq 'enabled') { $result.toolDataPath = $toolData.bindingPath }
            if (-not $result.toolDataPath) { return $result }
            if ((Get-OcmiPlacementDirectoryKind $result.toolDataPath $separateFrom) -ne 'directory') {
                throw 'The recorded ToolData binding must be an existing directory separate from home, project and delivery.'
            }
            $result.backupRoot = Join-Path $result.toolDataPath 'OCMI_Backups'
            $result.backupSource = 'tooldata'
            if ((Get-OcmiPlacementDirectoryKind $result.backupRoot $separateFrom) -notin @('directory', 'missing')) {
                throw 'The ToolData backup root is blocked, redirected or overlaps a selected root.'
            }
        }
        if ($OperationId) {
            $scope = 'home'
            if ($ProjectPath) {
                $stream = [IO.MemoryStream]::new($encoding.GetBytes($ProjectPath.ToUpperInvariant()), $false)
                try { $key = (Get-StreamHash $stream).Substring(0, 16) } finally { $stream.Dispose() }
                $scope = 'projects/' + [IO.Path]::GetFileName($ProjectPath) + '-' + $key
            }
            $result.backupPath = Join-Path (Join-Path $result.backupRoot $scope) $OperationId
        }
    } else { return $result }
    if ($result.backupPath) {
        $kind = Get-OcmiPlacementDirectoryKind $result.backupPath $separateFrom
        if ($kind -eq 'conflict' -or ($result.backupSource -eq 'explicit' -and
            (Get-PathKind $result.backupRoot) -ne 'directory')) {
            throw 'Select a direct backup directory with an existing parent separate from home, project and delivery.'
        }
        if ($kind -eq 'directory' -and -not ((($AllowProjectRetry -and $ProjectPath) -or ($AllowHomeRetry -and $HomePath -and -not $ProjectPath)) -and
            (Get-PathKind (Join-Path $result.backupPath 'recovery.json')) -eq 'file')) {
            throw 'The operation directory is occupied. Use a new destination or resume through the matching updater.'
        }
    }
    $result.status = 'resolved'
    return $result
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
