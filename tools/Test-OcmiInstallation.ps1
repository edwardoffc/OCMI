#Requires -Version 7.0
# Run from trusted delivery tools. Installed files and packages are data only.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][string]$Delivery,
    [Parameter(Mandatory)][ValidateSet('en','ru')][string]$Language,
    [switch]$Personal, [string]$StorePath, [string]$ToolDataPath, [string]$BackupRoot,
    [switch]$Full
)
$ErrorActionPreference='Stop'
$encoding=[Text.UTF8Encoding]::new($false,$true)
$checks=[Collections.Generic.List[object]]::new()

function Add-Check($Id, $Reason=$null) {
    $state=if ($Reason) { 'failed' } else { 'verified' }
    $checks.Add([ordered]@{id=$Id;status=$state;reason=$Reason})
}

function Assert-RegisteredChildren($Directory, [string[]]$Names) {
    $expected=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($name in $Names) { $null=$expected.Add($name) }
    foreach ($path in [IO.Directory]::EnumerateFileSystemEntries((Assert-OcmiPath $Directory))) {
        if (!$expected.Remove([IO.Path]::GetFileName($path))) { throw 'Unexpected entry.' }
    }
    if ($expected.Count) { throw 'Missing entry.' }
}

function Test-RegisteredPackage($Item,$Generation) {
    $key=$Generation.generation
    $id="package/$($Item.id)/$key"
    $directory="$root\$($Item.id)\$key"
    $reason='recordHash'
    try {
        $record=Assert-OcmiPath "$directory\installed.json"
        if ((Get-FileDigest $record) -ine $Generation.recordHash) { throw 'Record changed.' }
        $reason='packageContents'
        $package=Test-OcmiGeneration $root $Item.id $key $Generation.language
        $text=[IO.File]::ReadAllText((Assert-OcmiPath "$directory\addon.json"),$encoding)
        $manifest=Read-OcmiAddonManifest -id $Item.id -installedText $text
        $reason='indexMetadata'
        if ($package.version -cne $Generation.version -or $manifest.summary -cne $Generation.summary) {
            throw 'Index mismatch.'
        }
        $reason='compatibility'
        $version=[version]$binding.Settings.release.version
        if ($manifest.scope -cne 'project' -or $manifest.checks.Count -or
            'SKILL.md' -cnotin @($manifest.files | ForEach-Object target) -or
            $version -lt [version]$manifest.compatibility.minimum -or
            ($manifest.compatibility.maximumExclusive -and $version -ge [version]$manifest.compatibility.maximumExclusive)) {
            throw 'Unsupported package.'
        }
        Add-Check $id
    } catch { Add-Check $id $reason }
}

function Assert-ProjectPins($Project) {
    foreach ($exception in $Project.exceptions) {
        if ($exception.mode -ceq 'pinned' -and
            $generations["$($exception.id)/$($exception.generation)"] -cne $Project.language) {
            throw 'Unresolved pin.'
        }
    }
}

$locked=$false
$mutex=$null
$status='unverified'
$stage='tools'
try {
    foreach ($tool in 'OcmiPaths','OcmiBinding','OcmiDelivery','OcmiAddonManifest','OcmiLibrary') {
        . "$PSScriptRoot/$tool.ps1"
    }
    $stage='homeLock'
    $lockKey=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
    $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($encoding.GetBytes($lockKey))).ToLowerInvariant()
    $mutex=[Threading.Mutex]::new($false,"Global\OCMI-$hash")
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked) { throw 'Busy home.' }

    $stage='base'
    $options=@{HomePath=$HomePath;Delivery=$Delivery;Language=$Language;Personal=$Personal
        StorePath=$StorePath;ToolDataPath=$ToolDataPath;BackupRoot=$BackupRoot}
    $base=& "$PSScriptRoot/Invoke-OcmiBase.ps1" -Mode Verify @options | ConvertFrom-Json
    if ($base.status -cne 'verified' -or @($base).Count -ne 1) { throw 'Base not verified.' }
    Add-Check 'base'
    $stage='library'
    $binding=Get-OcmiBinding $HomePath
    $root=Assert-OcmiPath $binding.Layout.Addons
    $indexPath=Assert-OcmiPath "$root\index.json"
    $before=Get-FileDigest $indexPath
    $index=Read-OcmiRecord $indexPath library 'homeId entries'
    Assert-OcmiLibraryIndex $index $binding.Settings.homeId
    $generations=@{}
    $names=@('index.json')+@($index.entries | ForEach-Object id)
    try {
        Assert-RegisteredChildren $root $names
        Add-Check 'library'
    } catch { Add-Check 'library' 'libraryInventory' }
    foreach ($item in $index.entries) {
        try { Assert-RegisteredChildren "$root\$($item.id)" $item.generations.generation }
        catch { Add-Check "package/$($item.id)" 'generationInventory' }
        foreach ($generation in $item.generations) {
            $generations["$($item.id)/$($generation.generation)"]=$generation.language
            Test-RegisteredPackage $item $generation
        }
    }
    foreach ($row in $binding.Machine.projects) {
        $id="project/$($row.projectId)"
        try {
            $connected=Get-OcmiBinding $HomePath $row.path
            if ($connected.Project.projectId -cne $row.projectId) { throw 'Binding changed.' }
            Assert-ProjectPins $connected.Project
            Add-Check $id
        } catch { Add-Check $id 'projectBinding' }
    }
    if ($Personal) {
        $stage='personal'
        foreach ($tool in 'OcmiStore','OcmiAvailability','OcmiPortable','OcmiHandoff','OcmiFactPolicy') {
            . "$PSScriptRoot/$tool.ps1"
        }
        try {
            $storeRoot=(Resolve-OcmiLayout -HomePath $HomePath -Personal -StorePath $StorePath).Store
            if ($storeRoot -ine $binding.Layout.Store) { throw 'Store changed.' }
            Assert-OcmiLocalContent $storeRoot
            $snapshot=Get-OcmiSnapshot $storeRoot $binding $binding.Machine.store.storeId
            $context=@{release=$binding.Settings.release;language=$snapshot.store.language}
            foreach ($item in $snapshot.store.items) {
                if ($item.kind -ceq 'project') {
                    Assert-ProjectPins (Read-OcmiConnectedProject "$storeRoot\$($item.path)" $item.id $context -AllowOriginal)
                }
            }
            Add-Check 'personal'
        } catch { Add-Check 'personal' 'personalSnapshot' }
    }
    $stage='indexStability'
    if ((Get-FileDigest (Assert-OcmiPath $indexPath)) -cne $before) { throw 'Index changed.' }
    $status=if ($checks.Where({$_.reason}).Count) { 'incomplete' } else { 'verified' }
} catch {
    Add-Check $stage 'verificationUnavailable'
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    if ($mutex) { $mutex.Dispose() }
}
$result=[ordered]@{status=$status;count=$checks.Count;failures=@(
    foreach ($check in $checks) {
        if ($check.reason) { [ordered]@{id=$check.id;reason=$check.reason} }
    }
)}
if ($Full) { $result.components=$checks }
ConvertTo-Json -InputObject $result -Depth 5 -Compress
