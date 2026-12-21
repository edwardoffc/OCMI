#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Install','Verify','Preview','Apply','Resume','Rollback','Retire')] [string]$Mode = 'Verify',
    [Parameter(Mandatory)] [string]$Delivery,
    [Parameter(Mandatory)] [string]$HomePath,
    [Parameter(Mandatory)] [ValidateSet('en','ru')] [string]$Language,
    [switch]$Personal, [string]$StorePath, [string]$ToolDataPath, [string]$BackupRoot,
    [string]$RecoveryPath, [ValidateSet('en','ru')] [string]$FromLanguage,
    [string]$OperationId, [string]$PlanHash, [string]$ApproveLateHash
)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false, $true)
. "$PSScriptRoot/OcmiDelivery.ps1"
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
. "$PSScriptRoot/OcmiStore.ps1"

function Read-ComponentBytes($Name) {
    if ($Name -isnot [string] -or !(Test-RelativePath $Name)) { throw 'Unsafe component name.' }
    $entry = Get-ArchiveEntry $Name
    $stream = $entry.Open()
    $buffer = [IO.MemoryStream]::new()
    try {
        $stream.CopyTo($buffer)
        return ,$buffer.ToArray()
    } finally { $stream.Dispose(); $buffer.Dispose() }
}

function Add-BaseComponent($Files, $Target, $Source) {
    if (!(Test-RelativePath $Target) -or $Files.Contains($Target)) { throw "Invalid or duplicate target $Target." }
    $Files.Add($Target, (Read-ComponentBytes $Source))
}

function Get-BaseFiles {
    $manifest = Read-OcmiJson (Read-ComponentBytes 'base-components.json')
    Assert-OcmiFields $manifest 'kind schemaVersion version tag common localized quality personal'
    if ($manifest.kind -isnot [string] -or $manifest.kind -cne 'base' -or
        $manifest.schemaVersion -isnot [long] -or $manifest.schemaVersion -ne 1 -or
        $manifest.version -isnot [string] -or $manifest.version -cne $identity.version -or $manifest.tag -cne $identity.tag -or
        $manifest.quality -isnot [string] -or $manifest.quality -cne 'quality-components.json') {
        throw 'Incompatible base manifest.'
    }
    $prefix = if ($Language -eq 'ru') { 'locales/ru/' } else { '' }
    foreach ($section in 'common','localized','personal') {
        $map = $manifest[$section]
        if ($map -isnot [Collections.IDictionary]) { throw "Invalid $section components." }
        foreach ($key in $map.Keys) {
            if ($map[$key] -isnot [string]) { throw "Invalid source for $key." }
            if ($section -eq 'personal') {
                if ($key -cnotin 'AGENTS.md','README.md') { throw 'Unknown personal component.' }
                $other = if ($prefix) { '' } else { 'locales/ru/' }
                Add-BaseComponent $homeFiles "base/templates/other/$key" ($other + $map[$key])
                if ($Personal) { Add-BaseComponent $storeFiles $key ($prefix + $map[$key]) }
            } else {
                if ($key -cnotmatch '\A(?:base/.+|AGENTS\.md|README\.md|config/coordinator/STATE\.md)\z') {
                    throw "Unmanaged base target $key."
                }
                $source = if ($section -eq 'common') { $map[$key] } else { $prefix + $map[$key] }
                Add-BaseComponent $homeFiles $key $source
            }
        }
    }
    $quality = Read-OcmiJson (Read-ComponentBytes $manifest.quality)
    if ($quality -isnot [array] -or !$quality.Count) { throw 'Missing quality components.' }
    $ids = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $targets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($row in $quality) {
        Assert-OcmiFields $row 'id target mode when sources'
        Assert-OcmiFields $row.sources 'en ru'
        if (!(Register-Component $row $ids $targets '\A[a-z0-9-]+\z') -or $row.target -cnotmatch '^skills/.+' -or
            $row.mode -isnot [string] -or $row.mode -cne 'exact' -or
            $row.when -isnot [string] -or $row.when -cne 'base') { throw 'Invalid quality component.' }
        # The new entry and update procedure replace the legacy routes.
        if ($row.target -cin 'skills/README.md','skills/ocmi-update/SKILL.md') { continue }
        Add-BaseComponent $homeFiles "base/$($row.target)" $row.sources[$Language]
    }
    foreach ($target in 'AGENTS.md','README.md','config/coordinator/STATE.md','base/VERSION.md','base/LICENSE',
        'base/COORDINATOR.md','base/agent-memory.md','base/skills/README.md','base/skills/ocmi-update/SKILL.md',
        'base/storage.md','base/tools/OcmiToolPlacement.ps1','base/tools/Invoke-OcmiHousekeeping.ps1',
        'base/tools/Resolve-OcmiBase.ps1','base/tools/OcmiPaths.ps1','base/tools/OcmiBinding.ps1') {
        if (!$homeFiles.Contains($target)) { throw "Missing $target." }
    }
    if ($Personal -and $storeFiles.Count -ne 2) { throw 'Missing personal entry.' }
    foreach ($name in 'OcmiPaths.ps1','OcmiBinding.ps1','OcmiStore.ps1','OcmiFolder.ps1') {
        if ((Get-FileDigest "$PSScriptRoot\$name") -ne (Get-ByteHash $homeFiles["base/tools/$name"])) {
            throw "Running $name differs from delivery."
        }
    }
}

function Get-ByteHash([byte[]]$Bytes) {
    $stream = [IO.MemoryStream]::new($Bytes)
    try { return (Get-StreamHash $stream).ToLowerInvariant() } finally { $stream.Dispose() }
}

function Get-BaseHash {
    [string[]]$names = @($homeFiles.Keys | Where-Object { $_.StartsWith('base/') })
    [array]::Sort($names, [StringComparer]::Ordinal)
    $inventory = foreach ($name in $names) {
        "$(Get-ByteHash $homeFiles[$name])  $($name.Substring(5))`n"
    }
    return Get-ByteHash $encoding.GetBytes(($inventory -join ''))
}

function Add-Record($Files, $Name, $Value) {
    $Files.Add($Name, $encoding.GetBytes(($Value | ConvertTo-Json -Depth 10) + "`n"))
}

function New-BaseRecords($id = [guid]::NewGuid().ToString(),
        $storeId = [guid]::NewGuid().ToString(), $revision = [guid]::NewGuid().ToString()) {
    $store = $null
    if ($Personal) {
        $store = [ordered]@{ storeId = $storeId; path = $layout.Store }
        Add-Record $storeFiles '.ocmi/store.json' ([ordered]@{
            kind = 'store'; schemaVersion = 2; loose = @(); folders = @($sections.Values); storeId = $store.storeId; language = $Language
            revision = $revision; parents = @(); sections = $sections
            items = @(); deletions = @(); wishes = @(); references = @()
        })
    }
    Add-Record $homeFiles 'config/home.json' ([ordered]@{
        kind = 'home'; schemaVersion = 1; homeId = $id; language = $Language
        release = $identity; baseHash = $baseHash
        personal = if ($Personal) { 'enabled' } else { 'unset' }
        toolData = if ($layout.ToolData) { 'enabled' } else { 'unset' }
    })
    Add-Record $homeFiles 'config/machine.json' ([ordered]@{
        kind = 'machine'; schemaVersion = 1; homeId = $id; homePath = $layout.Home
        store = $store; toolDataPath = $layout.ToolData; backupRoot = $layout.Backup
        projects = @(); queues = @()
    })
    Add-Record $homeFiles 'addons/index.json' ([ordered]@{
        kind = 'library'; schemaVersion = 1; homeId = $id; entries = @()
    })
}

function Assert-EmptyList($Value) {
    if ($Value -isnot [array] -or $Value.Count) { throw 'Unsupported non-empty registry or format.' }
}

function Assert-InstalledRecords {
    $binding = Get-OcmiBinding $layout.Home
    $settings = $binding.Settings
    Assert-OcmiIdentity $settings.release $identity
    if ($settings.language -cne $Language -or $settings.baseHash -cne $baseHash) { throw 'Wrong language or base hash.' }
    foreach ($key in 'Store','ToolData','Backup') {
        if (![string]::Equals($binding.Layout.$key, $layout.$key, 'OrdinalIgnoreCase')) {
            throw "Selected $key differs from device binding."
        }
    }
    $index = Read-OcmiRecord "$($layout.Addons)\index.json" library 'homeId entries'
    Assert-OcmiId $index.homeId
    if ($index.homeId -cne $settings.homeId) { throw 'Wrong library owner.' }
    Assert-OcmiLibraryIndex $index $settings.homeId
    if ($Personal) {
        $store = Read-OcmiStore $layout.Store $binding.Machine.store.storeId
        Assert-OcmiId $store.storeId
        Assert-OcmiId $store.revision
        if ($store.storeId -cne $binding.Machine.store.storeId) { throw 'Wrong store binding.' }
        Assert-OcmiStore $store
        if ($store.language -cne $Language) {
            foreach ($key in 'AGENTS.md','README.md') { $storeFiles[$key]=$homeFiles["base/templates/other/$key"] }
        }
    }
}

function Assert-Files($Root, $Files, [switch]$Installed) {
    foreach ($name in $Files.Keys) {
        $path = Assert-OcmiPath -Path ([IO.Path]::Combine($Root, $name))
        if (![IO.File]::Exists($path)) { throw "Missing $name." }
        if ($Installed -and $name -eq 'config/coordinator/STATE.md') { continue }
        if ($Installed -and $name -ceq 'AGENTS.md' -and $Root -ceq $layout.Home) {
            $managed=$encoding.GetString($Files[$name]).TrimEnd()
            if ([IO.File]::ReadAllText($path,$encoding).StartsWith($managed+"`n",[StringComparison]::Ordinal)) { continue }
        }
        if ((Get-FileDigest $path) -ne (Get-ByteHash $Files[$name])) { throw "Changed $name." }
    }
}

function Assert-BaseTree([string]$Directory, [string]$Prefix = 'base/') {
    foreach ($child in [IO.Directory]::EnumerateFileSystemEntries($Directory)) {
        $path = Assert-OcmiPath -Path $child
        $name = $Prefix + [IO.Path]::GetFileName($path)
        if ([IO.Directory]::Exists($path)) {
            if (!($homeFiles.Keys.Where({ $_.StartsWith("$name/", [StringComparison]::Ordinal) }, 'First'))) {
                throw "Unknown directory $name."
            }
            Assert-BaseTree $path "$name/"
        } elseif ($name -cnotin $homeFiles.Keys) { throw "Unknown file $name." }
    }
}

function Assert-Vacant($Path) {
    $null = Assert-OcmiPath -Path $Path
    if ([IO.File]::Exists($Path) -or ([IO.Directory]::Exists($Path) -and
        [IO.Directory]::GetFileSystemEntries($Path).Length)) {
        throw 'A fresh installation needs an absent or empty destination. Preserve the existing entry.'
    }
}

function Write-Stage($Stage, $Files) {
    if ((Get-PathKind $Stage) -ne 'missing') { throw 'Staging path is occupied.' }
    foreach ($name in $Files.Keys) {
        $path = Assert-OcmiPath -Path ([IO.Path]::Combine($Stage, $name))
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        $null = Assert-OcmiPath -Path $path
        $stream = [IO.File]::Open($path, 'CreateNew', 'Write', 'None')
        try { $stream.Write($Files[$name], 0, $Files[$name].Length) } finally { $stream.Dispose() }
    }
    Assert-Files $Stage $Files
}

function Assert-StageDestination($Stage, $Destination) {
    $null = Assert-OcmiPath -Path $Stage
    if ([IO.Path]::GetDirectoryName($Stage) -ieq $Destination) {
        $entries=[IO.Directory]::GetFileSystemEntries((Assert-OcmiPath $Destination))
        if ($entries.Count -ne 1 -or $entries[0] -ine $Stage) { throw 'Destination changed while staging.' }
    } else { Assert-Vacant $Destination }
}

function Publish-Stage($Stage, $Destination) {
    Assert-StageDestination $Stage $Destination
    if (![IO.Directory]::Exists($Destination)) {
        [IO.Directory]::Move($Stage, $Destination)
        return
    }
    # Preserve an explicitly selected empty directory, including its ACL.
    foreach ($source in [IO.Directory]::GetFileSystemEntries($Stage)) {
        $name = [IO.Path]::GetFileName($source)
        if ($name -eq 'AGENTS.md') { continue }
        $target = Assert-OcmiPath -Path "$Destination\$name"
        if ([IO.Directory]::Exists($source)) { [IO.Directory]::Move($source, $target) }
        else { [IO.File]::Move($source, $target) }
    }
    [IO.File]::Move("$Stage\AGENTS.md", "$Destination\AGENTS.md")
    [IO.Directory]::Delete($Stage, $false)
}

function Install-FreshBase {
    Assert-Vacant $layout.Home
    if ($Personal) { Assert-Vacant $layout.Store }
    New-BaseRecords
    $suffix = '.stage-' + [guid]::NewGuid().ToString('N')
    # Inherit the chosen directory's ACL before writing a single staged file.
    $stage = if ([IO.Directory]::Exists($layout.Home)) { "$($layout.Home)\$suffix" } else { $layout.Home + $suffix }
    $nested = $Personal -and $layout.Store.Equals("$($layout.Home)\00_OCMI Sync", 'OrdinalIgnoreCase')
    $storeStage = if ($nested) { "$stage\00_OCMI Sync" } elseif ($Personal -and [IO.Directory]::Exists($layout.Store)) { "$($layout.Store)\$suffix" } else { $layout.Store + $suffix }
    Write-Stage $stage $homeFiles
    if ($Personal) {
        Write-Stage $storeStage $storeFiles
        foreach ($name in $sections.Values) { $null=[IO.Directory]::CreateDirectory("$storeStage\$name") }
    }
    Assert-BaseTree "$stage\base"
    # Confirm the staged entry can resolve all of its local destinations.
    foreach ($page in 'AGENTS.md','README.md','base/COORDINATOR.md','base/skills/README.md') {
        $path = "$stage\$page"
        $text = $encoding.GetString($homeFiles[$page])
        foreach ($match in [regex]::Matches($text, '\]\((?!https?://|#)([^)#]+)(?:#[^)]*)?\)')) {
            $target = [IO.Path]::GetFullPath([IO.Path]::Combine([IO.Path]::GetDirectoryName($path), $match.Groups[1].Value))
            if (!(Test-WithinPath $target $stage) -or (Get-PathKind $target) -ne 'file') {
                throw "Broken local reference in $page."
            }
        }
    }
    Assert-StageDestination $stage $layout.Home
    if ($Personal -and !$nested) { Publish-Stage $storeStage $layout.Store }
    Publish-Stage $stage $layout.Home
}

$Language = $Language.ToLowerInvariant()
$layout = Resolve-OcmiLayout -HomePath $HomePath -SourcePath $Delivery -Personal:$Personal `
    -StorePath $StorePath -ToolDataPath $ToolDataPath -BackupRoot $BackupRoot
$sections = Get-OcmiSections $Language
$package = Open-OcmiDelivery $Delivery $PSCommandPath
try {
    $entries = $package.entries
    $release = $package.release
    if ($release.version -cne '0.2.0' -or $release.tag -cne 'v0.2.0-r2') { throw 'This entry requires OCMI 0.2.0.' }
    $identity = [ordered]@{
        version = $release.version; tag = $release.tag
        sourceCommit = $release.sourceCommit.ToLowerInvariant(); sha256 = $release.sha256.ToLowerInvariant()
    }
    $homeFiles = [ordered]@{}
    $storeFiles = [ordered]@{}
    Get-BaseFiles
    $baseHash = Get-BaseHash
    if ($Mode -notin 'Install','Verify') {
        foreach ($tool in 'OcmiSpace.ps1','OcmiOperation.ps1') {
            $source = Assert-OcmiPath "$PSScriptRoot\$tool"
            if ((Get-FileDigest $source) -ne (Get-ByteHash (Read-ComponentBytes "tools/$tool"))) {
                throw "Running $tool differs from delivery."
            }
            . $source
        }
        Invoke-OcmiOperation | ConvertTo-Json -Depth 20 -Compress
        return
    }
    if ($RecoveryPath -or $FromLanguage -or $OperationId -or $PlanHash -or $ApproveLateHash) {
        throw 'Use managed parameters only with a managed operation.'
    }
    if ((Get-PathKind "$($layout.Home)\.ocmi-operation") -ne 'missing') { throw 'Pending managed operation.' }
    $created = $false
    if ($Mode -eq 'Install' -and (Get-PathKind "$($layout.Config)\home.json") -eq 'missing') {
        Install-FreshBase
        $created = $true
    }
    Assert-InstalledRecords
    Assert-Files $layout.Home $homeFiles -Installed
    Assert-BaseTree $layout.Base
    if ($Personal) { Assert-Files $layout.Store $storeFiles -Installed }
    [ordered]@{
        status = 'verified'; created = $created; language = $Language
        baseHash = $baseHash; personal = [bool]$Personal
    } | ConvertTo-Json -Compress
} finally { $package.zip.Dispose() }
