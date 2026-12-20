#Requires -Version 7.0
function Get-OcmiMigrationId([string]$Key) { Get-OpId $Key }

function Test-MigrationLegacy($Tool,$Params) {
    # Run the pinned manager and its matching continuation checker in a separate process.
    if ($legacy.release.sha256 -ine '8d38d400f762c22b56632799bc82e204b69566c9975a030cbff8ff796e23b39d') { throw 'Unknown legacy build.' }
    $dir=Assert-OcmiPath "$LegacyDelivery\source\tools"
    foreach ($entry in $legacy.entries.Values | Where-Object FullName -like 'tools/*.ps1') {
        $file=Assert-OcmiPath "$LegacyDelivery\source\$($entry.FullName)"
        $stream=$entry.Open()
        try { if ((Get-FileDigest $file) -ne (Get-StreamHash $stream)) { throw 'The compatibility manager differs.' } }
        finally { $stream.Dispose() }
    }
    $options=@(foreach ($key in $Params.Keys) { "-$key"; $Params[$key] })
    $report=& "$PSHOME\pwsh.exe" -NoProfile -File "$dir\$Tool.ps1" -Delivery $LegacyDelivery -Mode Verify @options | ConvertFrom-Json
    if ($LASTEXITCODE -or $report.status -ne 'verified') { throw "Legacy verification failed for $Tool. Check the original before proceeding." }
}

function Get-MigrationFiles($Top,$Prefix='') {
    foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($Top) | Sort-Object) {
        $path=Assert-OcmiPath $entry
        $name=$Prefix+[IO.Path]::GetFileName($path)
        if ([IO.Directory]::Exists($path)) { Get-MigrationFiles $path "$name/" }
        else { $name }
    }
}

function Get-LegacyMaterial($Personal) {
    $paths=@("$HomePath\LOCAL.md","$HomePath\00_OCMI_Sync\coordinator\STATE.md")
    $dirs=@("$HomePath\skills\addons")
    if ($Personal) { $dirs+="$HomePath\00_OCMI_Sync\personal" }
    foreach ($project in $ProjectPath) {
        $dirs+="$project\.ocmi\system"
        $paths+="$project\.ocmi\memory\STATE.md","$project\.ocmi\memory\PLAN.md"
    }
    foreach ($dir in $dirs) {
        if ([IO.Directory]::Exists((Assert-OcmiPath $dir))) {
            foreach ($file in Get-MigrationFiles $dir) { $paths+="$dir\$file" }
        }
    }
    foreach ($path in $paths) { [ordered]@{path=$path;hash=Get-FileDigest (Assert-OcmiPath $path)} }
}

function New-MigrationStage {
    $setup=Read-OcmiHomeSetup $HomePath
    $lang=$setup.config.language
    $personal=Get-OcmiHomeChoice $HomePath $setup.config 'personal-memory'
    $tools=Get-OcmiHomeChoice $HomePath $setup.config 'tooldata'
    if ($personal.pending -or $tools.pending) { throw 'Restore missing 0.1.7 selections.' }
    $enabled=$personal.status -eq 'enabled'
    $td=if ($tools.status -eq 'enabled') { Assert-OcmiPath $tools.bindingPath }
    $null=Resolve-OcmiLayout -HomePath $HomePath -ToolDataPath $td -Personal:$enabled -BackupRoot $setup.backupRoot
    foreach ($name in 'base','config','addons','OCMI Sync') {
        if (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\$name")) { throw "Occupied migration destination $name." }
    }
    Test-MigrationLegacy Test-OcmiHome @{HomePath=$HomePath}
    $people="$HomePath\00_OCMI_Sync\personal"
    $private=@()
    if ($enabled -and [IO.Directory]::Exists((Assert-OcmiPath "$people\10-projects"))) {
        $private=@([IO.Directory]::EnumerateDirectories("$people\10-projects") | Sort-Object | ForEach-Object { Assert-OcmiPath $_ })
    }
    foreach ($p in $ProjectPath) {
        if (Test-Path -LiteralPath (Assert-OcmiPath "$p\.ocmi\project.json")) { throw 'Existing project ID.' }
        Test-MigrationLegacy Invoke-OcmiProject @{ProjectPath=$p;Language=$lang}
    }
    $guard=Get-OcmiTransferHash @(Get-LegacyMaterial $enabled)
    $house="$stage\home"
    $null=[IO.Directory]::CreateDirectory($stage)
    $null=& "$PSScriptRoot\Invoke-OcmiBase.ps1" -Mode Install -Delivery $Delivery -HomePath $house -Language $lang -Personal:$enabled
    $binding=Get-OcmiBinding $house
    $local=$binding.Settings
    $machine=$binding.Machine
    $homeId=Get-OcmiMigrationId 'home'
    $local.homeId=$homeId
    $machine.homeId=$homeId
    $machine.homePath=$HomePath
    $machine.backupRoot=$setup.backupRoot
    $machine.toolDataPath=$td
    foreach ($pair in @(@('personal',$personal),@('toolData',$tools))) {
        $local[$pair[0]]=switch ($pair[1].status) { enabled {'enabled'} notConfigured {'unset'} default {'disabled'} }
    }
    $index=Read-OcmiRecord "$house\addons\index.json" library 'homeId entries'
    $index.homeId=$homeId
    Write-OcmiRecord "$house\addons\index.json" $index
    $all=@($ProjectPath)+$private
    $library=Convert-OcmiLegacyLibrary $all $house $homeId $lang $catalogs
    foreach ($decline in $Declined) {
        if ($decline -cnotmatch '^([0-9]+):([a-z][a-z0-9-]*)$' -or [int]$Matches[1] -ge $ProjectPath.Count) { throw 'Use project index and add-on ID.' }
        $p=$ProjectPath[[int]$Matches[1]]
        $pkg=$Matches[2]
        if ($library.exceptions[$p] | Where-Object id -EQ $pkg) { throw 'Explicit choice already exists.' }
        $library.exceptions[$p]+=[ordered]@{id=$pkg;mode='declined';generation=$null}
        $library.inherited=@($library.inherited | Where-Object { $_.project -cne $p -or $_.id -cne $pkg })
    }
    $converted=$null
    if ($enabled) {
        $where="$house\OCMI Sync"
        $machine.store.path="$HomePath\OCMI Sync"
        $machine.store.storeId=Get-OcmiMigrationId 'store'
        $manifest=Read-OcmiStore $where
        $manifest.storeId=$machine.store.storeId
        $manifest.revision=Get-OcmiMigrationId 'initial'
        Write-OcmiRecord "$where\.ocmi\store.json" $manifest
        $converted=Convert-OcmiLegacyPersonal $people $where $lang $local.release $library.exceptions
        $null=Get-OcmiSnapshot $where $binding $manifest.storeId
    }
    $prefix=if ($lang -eq 'ru') { 'locales/ru/' } else { '' }
    $projectRule=Read-Text ($package.entries[$prefix+'templates/base/project.md'].Open())
    $projectRule=$projectRule.Replace('{{queue}}','[STATE](.ocmi/memory/STATE.md) · [PLAN](.ocmi/memory/PLAN.md)').TrimEnd()
    $i=0
    foreach ($p in $ProjectPath) {
        $id=Get-OcmiMigrationId "project|$p"
        $machine.projects+=[ordered]@{projectId=$id;path=$p;overview=$false}
        $dest="$stage\project$i"
        $null=[IO.Directory]::CreateDirectory("$dest\.ocmi")
        $entry=[IO.File]::ReadAllText((Assert-OcmiPath "$p\AGENTS.md"),$encoding)
        $managed=[regex]::Matches($entry,'(?s)<!-- ocmi-project -->.*?<!-- /ocmi-project -->')
        if ($managed.Count -ne 1) { throw 'Ambiguous project entry.' }
        [IO.File]::WriteAllText("$dest\AGENTS.md",$entry.Replace($managed[0].Value,$projectRule),$encoding)
        Write-OcmiRecord "$dest\.ocmi\project.json" ([ordered]@{kind='project';schemaVersion=1;projectId=$id
            mode='connected';language=$lang;release=$local.release;plan='.ocmi/memory/PLAN.md';exceptions=$library.exceptions[$p]}) -Create
        $null=Read-OcmiConnectedProject $dest $id $local
        $i++
    }
    Assert-OcmiRegistry $machine @{Home=$HomePath;ToolData=$td;Backup=$machine.backupRoot}
    Write-OcmiRecord "$house\config\home.json" $local
    Write-OcmiRecord "$house\config\machine.json" $machine
    $note=[IO.File]::ReadAllText("$HomePath\LOCAL.md",$encoding)
    $note=$note -replace '(?s)<!-- (ocmi-home-config|ocmi-home-release|ocmi-placement) -->.*?<!-- /\1 -->',''
    [IO.File]::WriteAllText("$house\config\notes.md",$note,$encoding)
    [IO.File]::Copy("$HomePath\00_OCMI_Sync\coordinator\STATE.md","$house\config\coordinator\STATE.md",$true)
    $entry=Read-Text ([IO.File]::OpenRead("$HomePath\AGENTS.md"))
    $original=(Read-Text ($legacy.entries[$prefix+'templates/home/AGENTS.md'].Open())).TrimEnd("`n")
    if (!$entry.StartsWith($original,'Ordinal')) { throw 'Cannot separate local home rules.' }
    $extra=$entry.Substring($original.Length).Trim()
    if ($extra) { [IO.File]::AppendAllText("$house\AGENTS.md","`n`n$extra`n",$encoding) }
    $dirs=@{}
    $rows=@(foreach ($area in @('home')+@(for ($i=0;$i -lt $ProjectPath.Count;$i++) { "project$i" })) {
        $target=$roots[$area]
        foreach ($name in Get-MigrationFiles "$stage\$area") {
            $path=Assert-OcmiPath "$target\$name"
            $from=Get-OpFile $path -Writing
            $after=Get-OpFile "$stage\$area\$name"
            $after.rights=if ($from.present) {$from.rights} else {'inherit'}
            $parent=[IO.Path]::GetDirectoryName($path)
            while (![IO.Directory]::Exists($parent)) {
                $dirs[$parent]=$true
                $parent=[IO.Path]::GetDirectoryName($parent)
            }
            $group=if ($area -ne 'home') {$area} elseif ($name.StartsWith('addons/')) {'packages'}
                elseif ($name.StartsWith('OCMI Sync/')) {'personal'} else {'home'}
            [ordered]@{area=$area;path=$name;phase=$group;before=$from;after=$after;restore="$($from.sha256).bin"}
        }
    })
    if ((Get-OcmiTransferHash @(Get-LegacyMaterial $enabled)) -cne $guard) { throw 'Legacy inputs changed.' }
    [ordered]@{operationId=$OperationId;language=$lang;personal=$personal.status;toolData=$tools.status
        delivery=$package.release.sha256;legacy=$legacy.release.sha256;guards=$guard;projects=$machine.projects
        choices=$library;personalMap=$converted;rows=$rows;create=@($dirs.Keys | Sort-Object Length -Descending)}
}
