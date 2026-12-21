#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [ValidateSet('Preview','Acquire','Release','Wait','Status')][string]$Mode='Status',
    [switch]$ClientReady,[switch]$SoleWriter,[string]$ApprovedHash
)
$ErrorActionPreference='Stop'
foreach ($lib in 'OcmiPaths','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiAvailability','OcmiPortable','OcmiHandoff') {
    . "$PSScriptRoot/$lib.ps1"
}
$HomePath=Assert-OcmiPath $HomePath
$key=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
$token=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$token")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy home.' }
    $binding=Get-OcmiBinding $HomePath
    $bound=$binding.Machine.store
    if (!$bound -or $binding.Settings.personal -cne 'enabled') { throw 'Enable a verified personal folder first.' }
    if ($bound.path -ieq "$HomePath\00_OCMI Sync") { throw 'Choose an external folder.' }
    $state=Assert-OcmiPath "$HomePath\config\sync.json"
    $old=$null
    if ([IO.File]::Exists($state)) {
        $old=Read-OcmiRecord $state sync 'homeId storeId revision hash writer'
        if ($old.homeId -cne $binding.Settings.homeId -or $old.storeId -cne $bound.storeId -or $old.writer -isnot [bool]) {
            throw 'Unknown sync binding.'
        }
    }
    $permit=[ordered]@{kind='sync';schemaVersion=1;homeId=$binding.Settings.homeId;storeId=$bound.storeId
        revision=$null;hash=$null;writer=$false}
    if ($Mode -eq 'Status') {
        [ordered]@{externalClient='Files can sync before OCMI runs. Keep local-only data outside the client folder.';registered=[bool]$old;writer=[bool]$old.writer;lastHash=$old.hash} | ConvertTo-Json -Compress
        return
    }
    if ($Mode -ne 'Wait') {
        if (!$ClientReady) { throw 'Wait for the client to finish and confirm availability.' }
        Assert-OcmiLocalContent $bound.path
        $path=Resolve-OcmiTransferPath $binding $bound.path
        $snap=Get-OcmiSnapshot $path $binding $bound.storeId
        Assert-OcmiLocalContent $path
        if ((Get-OcmiSnapshot $path $binding $bound.storeId).hash -cne $snap.hash) { throw 'Unstable delivery.' }
        if ($Mode -eq 'Preview') {
            [ordered]@{storeId=$bound.storeId;revision=$snap.store.revision;hash=$snap.hash;files=$snap.files} | ConvertTo-Json -Depth 5 -Compress
            return
        }
        if ($ApprovedHash -cne $snap.hash) { throw 'Review the exact stable delivery.' }
        if ($Mode -eq 'Acquire' -and !$SoleWriter) { throw 'Confirm that the previous writer released the folder.' }
        $permit.hash=$snap.hash
        $permit.revision=$snap.store.revision
        $permit.writer=$Mode -eq 'Acquire'
    }
    if (!$old -or (Get-OcmiTransferHash $permit) -cne (Get-OcmiTransferHash $old)) {
        Write-OcmiRecord $state $permit
    }
    $permit | ConvertTo-Json -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
