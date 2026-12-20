#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [ValidateSet('Status','Enable','Disable','Open','Find','Create','Archive','Restore','Promote','Split','Refresh')]
    [string]$Mode='Status',
    [string]$StorePath,[string]$ItemId,[string]$LinkId,[string]$Kind,[string]$Name,[string[]]$Files
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
. "$PSScriptRoot/OcmiStore.ps1"
. "$PSScriptRoot/OcmiTopics.ps1"

function Set-PersonalStatus($Status) {
    if ($binding.Settings.personal -ceq $Status) { return }
    $binding.Settings.personal=$Status
    Write-OcmiRecord "$HomePath\config\home.json" $binding.Settings
}

function Enable-SelectedStore {
    $place=if ($binding.Machine.store) {$binding.Machine.store.path} elseif ($StorePath) {$StorePath} else {"$HomePath\OCMI Sync"}
    $layout=Resolve-OcmiLayout -HomePath $HomePath -StorePath $place -Personal
    if ($StorePath -and $layout.Store -ine (ConvertTo-OcmiLocalPath $StorePath)) { throw 'Different store already selected.' }
    foreach ($other in @($binding.Layout.Backup,$binding.Layout.ToolData)+@($binding.Machine.projects | ForEach-Object {$_.path})) {
        if (!$other) { continue }
        $a=$other.Normalize()+'\'
        $b=$layout.Store.Normalize()+'\'
        if ($a.StartsWith($b,'OrdinalIgnoreCase') -or $b.StartsWith($a,'OrdinalIgnoreCase')) { throw 'Store boundary conflict.' }
    }
    if (!$binding.Machine.store) {
        if (Test-Path -LiteralPath $layout.Store) { throw 'Use verified attachment for an existing folder.' }
        # Commit the binding with routing off. An interrupted setup requires readback.
        Set-PersonalStatus disabled
        $binding.Machine.store=[ordered]@{storeId=[guid]::NewGuid().ToString();path=$layout.Store}
        Write-OcmiRecord "$HomePath\config\machine.json" $binding.Machine
    }
    $storeId=$binding.Machine.store.storeId
    if (!(Test-Path -LiteralPath $layout.Store)) {
        # Never recreate a missing existing store. Only a recorded, unfinished setup may initialize.
        if (!$firstSetup) { throw 'Bound store is missing. Restore or attach it explicitly.' }
        $stage=Assert-OcmiPath "$($layout.Store).stage-$storeId"
        if (Test-Path -LiteralPath $stage) { throw 'Review incomplete store preparation.' }
        $null=[IO.Directory]::CreateDirectory("$stage\.ocmi")
        foreach ($file in 'AGENTS.md','README.md') {
            [IO.File]::Copy((Assert-OcmiPath "$HomePath\base\templates\store\$file"),"$stage\$file")
        }
        $record=[ordered]@{kind='store';schemaVersion=1;storeId=$storeId;language=$binding.Settings.language
            revision=[guid]::NewGuid().ToString();parents=@();sections=(Get-OcmiSections $binding.Settings.language)
            items=@();deletions=@();wishes=@();references=@()}
        Write-OcmiRecord "$stage\.ocmi\store.json" $record -Create
        $null=Read-OcmiStore $stage $storeId
        [IO.Directory]::Move($stage,$layout.Store)
    }
    $null=Read-OcmiStore $layout.Store $storeId
    foreach ($file in 'AGENTS.md','README.md') {
        if (![IO.File]::Exists((Assert-OcmiPath "$($layout.Store)\$file"))) { throw 'Missing personal entry.' }
    }
    Set-PersonalStatus enabled
}

$HomePath=Assert-OcmiPath $HomePath
$lockKey=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($lockKey))).ToLowerInvariant()
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$hash")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy home.' }
    $binding=Get-OcmiBinding $HomePath
    $firstSetup=$null -eq $binding.Machine.store
    if ($StorePath -and $binding.Machine.store -and
        (ConvertTo-OcmiLocalPath $StorePath) -ine $binding.Machine.store.path) { throw 'Wrong store path.' }
    if ($Mode -eq 'Disable') { Set-PersonalStatus disabled }
    if ($Mode -eq 'Enable') {
        if (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\config\sync.json")) {
            . "$PSScriptRoot/OcmiAvailability.ps1"
            Assert-OcmiLocalContent $binding.Machine.store.path
        }
        Enable-SelectedStore
    }
    if ($Mode -in 'Status','Enable','Disable' -or $binding.Settings.personal -cne 'enabled') {
        [ordered]@{status=$binding.Settings.personal} | ConvertTo-Json -Compress
        return
    }
    if ($Mode -eq 'Refresh') { Assert-OcmiWriter $binding $ItemId } else { Assert-OcmiWriter $binding }
    $root=Assert-OcmiPath $binding.Layout.Store
    $store=Read-OcmiStore $root $binding.Machine.store.storeId
    if ($Mode -eq 'Open') {
        $result=[ordered]@{status='verified';storeId=$store.storeId;language=$store.language;revision=$store.revision
            path=$root;base=$binding.Layout.Base}
    } elseif ($Mode -eq 'Refresh') {
        Assert-OcmiId $ItemId
        $item=$store.items | Where-Object id -CEQ $ItemId
        if (!$item) { throw 'Missing item.' }
        $current=@(Get-OcmiItemFiles "$root\$($item.path)")
        if ((ConvertTo-Json -InputObject $item.files -Compress) -cne (ConvertTo-Json -InputObject $current -Compress)) {
            Save-OcmiStore -Root $root -Store $store -ChangedId $ItemId
        }
        $result=[ordered]@{status='verified';itemId=$item.id;revision=$item.revision}
    } else {
        $options=@{Mode=$Mode;Root=$root;Store=$store;Release=$binding.Settings.release}
        foreach ($key in 'ItemId','Name','LinkId','Kind','Files') {
            if ($PSBoundParameters.ContainsKey($key)) { $options[$key]=$PSBoundParameters[$key] }
        }
        $result=Invoke-OcmiTopic @options
    }
    ConvertTo-Json -InputObject $result -Depth 8 -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
