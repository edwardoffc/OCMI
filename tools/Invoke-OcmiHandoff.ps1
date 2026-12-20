#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [ValidateSet('Preview','Select','Prepare','Attach')][string]$Mode='Preview',
    [string]$StorePath,[string]$StoreId,[string]$ApprovedHash,
    [string[]]$Wish=@(),[string[]]$ReferenceId=@(),[switch]$ApproveReferences,[switch]$Reviewed
)
$ErrorActionPreference='Stop'
foreach ($lib in 'OcmiPaths','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiPortable','OcmiHandoff') {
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
    if ($Mode -ne 'Preview') { Assert-OcmiWriter $binding }
    $bound=$binding.Machine.store
    if (!$StorePath) { $StorePath=$bound.path }
    if (!$StorePath) { throw 'Choose an existing folder.' }
    if ($bound -and $binding.Settings.personal -cne 'enabled') { throw 'Personal access disabled.' }
    if (!$bound -and $Mode -notin 'Preview','Attach') { throw 'Select the active workspace.' }
    if ($bound -and $StoreId -and $bound.storeId -cne $StoreId) { throw 'Wrong store ID.' }
    $place=Resolve-OcmiTransferPath $binding $StorePath
    $active=$bound -and $bound.path -ieq $place
    if (!$active -and $Mode -in 'Prepare','Select') { throw 'Use the selected folder.' }
    $expected=if ($bound) { $bound.storeId } else { $StoreId }
    $snap=Get-OcmiSnapshot $place $binding $expected
    $store=$snap.store
    $status='preview'
    if ($Mode -ne 'Preview') {
        if (!$Reviewed -or !$StoreId -or $StoreId -cne $store.storeId -or $snap.hash -cne $ApprovedHash) {
            throw 'Review the inventory and confirm its exact ID and hash.'
        }
        if ((Get-OcmiSnapshot $place $binding $expected).hash -cne $snap.hash) { throw 'Transfer changed.' }
        if ($Mode -eq 'Select') {
            if ($ReferenceId.Count -and !$ApproveReferences) { throw 'References require consent.' }
            foreach ($id in $ReferenceId) {
                if (!($binding.Machine.projects | Where-Object projectId -CEQ $id)) { throw 'Unknown project.' }
            }
            $store.wishes=$Wish
            $store.references=$ReferenceId
            Assert-OcmiStore $store
            if ((Get-OcmiTransferHash $store) -cne (Get-OcmiTransferHash (Read-OcmiStore $place $StoreId))) {
                Save-OcmiStore $place $store @()
                $snap=Get-OcmiSnapshot $place $binding $StoreId
                $store=$snap.store
            }
            $status='selected'
        } else {
            if ($Mode -eq 'Prepare' -and $store.references.Count -and !$ApproveReferences) { throw 'References require consent.' }
            if ($bound -and !$active) {
                $existing=Get-OcmiSnapshot $bound.path $binding $StoreId
                if ($existing.hash -cne $snap.hash) { throw 'Divergence. Reconcile before attachment.' }
            }
            Save-OcmiCommonState $binding $snap
            if (!$bound) {
                # Establish a disabled binding first. Never start work from an incomplete switch.
                $binding.Settings.personal='disabled'
                Write-OcmiRecord "$HomePath\config\home.json" $binding.Settings
                $binding.Machine.store=[ordered]@{storeId=$StoreId;path=$place}
                Write-OcmiRecord "$HomePath\config\machine.json" $binding.Machine
                $checked=Get-OcmiBinding $HomePath
                if ((Get-OcmiSnapshot $place $checked $StoreId).hash -cne $snap.hash) { throw 'Changed after review. Access stays disabled.' }
                $binding.Settings.personal='enabled'
                Write-OcmiRecord "$HomePath\config\home.json" $binding.Settings
            }
            $status=if ($Mode -eq 'Prepare') {'prepared'} else {'attached'}
        }
    }
    $index=Read-OcmiRecord "$HomePath\addons\index.json" library 'homeId entries'
    $missing=@($store.wishes | Where-Object {
        $want=$_
        !($index.entries | Where-Object { $_.id -ceq $want -and !$_.disabled -and $_.defaults[$store.language] })
    })
    $absent=@($store.references | Where-Object {
        $refId=$_
        !($binding.Machine.projects | Where-Object projectId -CEQ $refId)
    })
    [ordered]@{status=$status;storeId=$store.storeId;language=$store.language;revision=$store.revision
        hash=$snap.hash;files=$snap.files;wishes=$store.wishes;missing=$missing;references=$store.references
        unbound=$absent;review=@($snap.files | Where-Object path -match '(?:^|/)(?:AGENTS|SKILL|TOPIC-RULES)\.md$' | ForEach-Object path)
    } | ConvertTo-Json -Depth 8 -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
