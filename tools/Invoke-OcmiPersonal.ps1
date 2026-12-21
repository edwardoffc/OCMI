#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [ValidateSet('Status','Enable','Disable','Open','Find','Create','Archive','Restore','Promote','Split','Refresh','Scan')]
    [string]$Mode='Status',
    [string]$StorePath,[string]$ItemId,[string]$LinkId,[string]$Kind,[string]$Name,[string[]]$Files,
    [hashtable]$Moves=@{},[string[]]$Forget=@(),[string]$ApprovedHash,[switch]$Rebuild,
    [switch]$ClientReady,[switch]$SoleWriter,[string]$LinkFile
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
. "$PSScriptRoot/OcmiStore.ps1"
. "$PSScriptRoot/OcmiTopics.ps1"
. "$PSScriptRoot/OcmiFactPolicy.ps1"
. "$PSScriptRoot/OcmiHandoff.ps1"
if (($Rebuild -or $Moves.Count -or $Forget.Count -or $ApprovedHash) -and ($Mode -notin 'Scan','Refresh' -or $ItemId)) {
    throw 'Use whole-folder Scan or Refresh for reviewed decisions.'
}

if ($LinkFile -and $Mode -ne 'Scan') { throw 'Choose one Markdown file during Scan.' }

function Set-PersonalStatus($Status) {
    if ($binding.Settings.personal -ceq $Status) { return }
    $binding.Settings.personal=$Status
    Write-OcmiRecord "$HomePath\config\home.json" $binding.Settings
}

function Enable-SelectedStore {
    $place=if ($binding.Machine.store) {$binding.Machine.store.path} elseif ($StorePath) {$StorePath} else {"$HomePath\00_OCMI Sync"}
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
        $sections=Get-OcmiSections $binding.Settings.language
        foreach ($name in $sections.Values) { $null=[IO.Directory]::CreateDirectory("$stage\$name") }
        $record=[ordered]@{kind='store';schemaVersion=2;loose=@();folders=@($sections.Values);storeId=$storeId;language=$binding.Settings.language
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
    $whole=$Mode -eq 'Scan' -or ($Mode -eq 'Refresh' -and !$ItemId)
    if ($whole -and [IO.File]::Exists((Assert-OcmiPath "$HomePath\config\sync.json"))) {
        if (!$SoleWriter -or !$ClientReady -or ($Mode -eq 'Refresh' -and !$ApprovedHash)) {
            throw 'Confirm client readiness, sole writer and the Scan hash before updating shared files.'
        }
        Assert-OcmiWriter $binding -ReviewFolder
    } elseif ($Mode -eq 'Refresh') { Assert-OcmiWriter $binding $ItemId } else { Assert-OcmiWriter $binding }
    $root=Assert-OcmiPath $binding.Layout.Store
    $missing=$false
    $baseline=(Get-FileHash -LiteralPath (Assert-OcmiPath "$root\.ocmi\store.json")).Hash
    $store=Read-OcmiStore $root $binding.Machine.store.storeId -Rebuild:$Rebuild -Missing ([ref]$missing)
    $type=if ($store.language -ceq $binding.Settings.language) {'store'} else {'other'}
    foreach ($file in 'AGENTS.md','README.md') {
        $entry=Assert-OcmiPath "$root\$file"
        $template=Assert-OcmiPath "$HomePath\base\templates\$type\$file"
        if ((Get-FileHash -LiteralPath $entry).Hash -cne (Get-FileHash -LiteralPath $template).Hash) { throw 'Review the changed personal entry.' }
    }
    if ($Mode -eq 'Open') {
        $result=[ordered]@{status='verified';storeId=$store.storeId;language=$store.language;revision=$store.revision
            path=$root;base=$binding.Layout.Base;index=(Get-OcmiIndexStatus $root $store)}
    } elseif ($whole) {
        $result=Invoke-OcmiIndexReview $root $binding $store $Mode $Moves $Forget $ApprovedHash $missing $baseline $LinkFile
    } elseif ($Mode -eq 'Refresh') {
        Assert-OcmiId $ItemId
        $item=$store.items | Where-Object id -CEQ $ItemId
        if (!$item) { throw 'Missing item.' }
        $current=@(Get-OcmiItemFiles "$root\$($item.path)")
        if ('.ocmi/facts.json' -cin $item.files.path -and '.ocmi/facts.json' -cnotin $current.path) {
            throw 'Recover verified facts before refreshing.'
        }
        $before=$item.files
        $item.files=$current
        $headers=foreach ($file in 'AGENTS.md','README.md') {
            @{path=$file;sha256=(Get-FileHash -LiteralPath "$root\$file").Hash}
        }
        Assert-OcmiRoles $root $binding $store $headers
        if (!(Test-OcmiFileRows $before $current) -or
            !(Test-OcmiDirectoryList $store.folders (Get-OcmiFolderTree $root -MetadataOnly).folders)) {
            Save-OcmiStore -Root $root -Store $store -ChangedId $ItemId
        }
        $result=[ordered]@{status='verified';itemId=$item.id;revision=$item.revision}
    } else {
        $options=@{Mode=$Mode;Root=$root;Store=$store;Release=$binding.Settings.release}
        foreach ($key in 'ItemId','Name','LinkId','Kind','Files') {
            if ($PSBoundParameters.ContainsKey($key)) { $options[$key]=$PSBoundParameters[$key] }
        }
        $result=Invoke-OcmiTopic @options
        if ($Mode -eq 'Find') { $result|Add-Member -NotePropertyName index -NotePropertyValue (Get-OcmiIndexStatus $root $store) }
    }
    ConvertTo-Json -InputObject $result -Depth 8 -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
