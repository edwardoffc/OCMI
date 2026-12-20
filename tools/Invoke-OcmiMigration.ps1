#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Prepare','Preview','Apply','Resume','Rollback','Verify')][string]$Mode,
    [Parameter(Mandatory)][string]$HomePath,[Parameter(Mandatory)][string[]]$ProjectPath,
    [Parameter(Mandatory)][string]$RecoveryPath,[Parameter(Mandatory)][string]$Delivery,
    [Parameter(Mandatory)][string]$LegacyDelivery,[string[]]$CatalogDelivery=@(),
    [Parameter(Mandatory)][string]$OperationId,[string]$PlanHash,[string[]]$Declined=@(),
    [string]$StopBefore,[string]$StopAfter
)
$ErrorActionPreference='Stop'
$encoding=[Text.UTF8Encoding]::new($false,$true)
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiDelivery.ps1"
function Get-ByteHash([byte[]]$Bytes) { [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant() }

function Get-MigrationTarget($row) {
    if (!(Test-RelativePath $row.path) -or $row.area -cnotmatch '^(home|project[0-9]+)$' -or !$roots[$row.area]) { throw 'Invalid migration path.' }
    Assert-OcmiPath "$($roots[$row.area])\$($row.path)"
}

function Assert-MigrationInputs {
    if ((Get-OcmiTransferHash @(Get-LegacyMaterial ($plan.personal -eq 'enabled'))) -cne $plan.guards) {
        throw 'Legacy sources changed. Reconcile late changes.'
    }
}

function Assert-MigrationFiles($state) {
    foreach ($row in $plan.rows) {
        $path=Get-MigrationTarget $row
        $seen=Get-OpFile $path
        if (($state -ne 'after' -and (Test-OpState $seen $row.before)) -or
            ($state -ne 'before' -and (Test-OpState $seen $row.after))) { continue }
        throw "Late edit or missing file at $path. Preserve it and reconcile."
    }
}

function Invoke-MigrationRow($row,$undo) {
    $path=Get-MigrationTarget $row
    $old=Get-OpFile $path -Writing
    $target=if ($undo) {$row.before} else {$row.after}
    $from=if ($undo) {$row.after} else {$row.before}
    if (Test-OpState $old $target) { return }
    if (!(Test-OpState $old $from)) { throw 'Late edit before switch.' }
    $temp=Assert-OcmiPath "$path.$OperationId.switch"
    if ($target.present) {
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        $blob=if ($undo) {"$vault\$($row.restore)"} else {"$stage\$($row.area)\$($row.path)"}
        Assert-OpBlob $blob $target.sha256
        if (![IO.File]::Exists($temp)) { Write-OpFile $temp ([IO.File]::ReadAllBytes($blob)) }
        Assert-OpBlob $temp $target.sha256
        if ($old.present -and (Get-OpAcl $temp) -cne $target.rights) {
            $acl=[Security.AccessControl.FileSecurity]::new()
            $acl.SetSecurityDescriptorSddlForm($target.rights,'Access')
            [IO.FileSystemAclExtensions]::SetAccessControl([IO.FileInfo]::new($temp),$acl)
        }
        [IO.File]::SetLastWriteTimeUtc($temp,[datetime]::new($target.ticks,[DateTimeKind]::Utc))
        [IO.File]::SetAttributes($temp,$target.attributes)
        if (!(Test-OpState (Get-OpFile $temp) $target)) { throw 'Staged metadata mismatch.' }
    }
    if (!(Test-OpState (Get-OpFile $path -Writing) $old)) { throw 'Concurrent edit before switch.' }
    if ($target.present) { [IO.File]::Move($temp,$path,[bool]$old.present) }
    else { [IO.File]::Delete($path) }
    if (!(Test-OpState (Get-OpFile $path) $target)) { throw 'Switch readback failed.' }
}

function Set-MigrationMarker($remove) {
    foreach ($location in @($HomePath)+$ProjectPath) {
        $file=Assert-OcmiPath "$location\.ocmi-operation"
        if (Test-Path -LiteralPath $file) {
            if (![IO.File]::Exists($file) -or [IO.File]::ReadAllText($file) -cne $OperationId) { throw 'Foreign operation.' }
            if ($remove) { [IO.File]::Delete($file) }
        } elseif (!$remove) { Write-OpFile $file $encoding.GetBytes($OperationId) }
    }
}

function Invoke-MigrationPhase($phase,$undo) {
    if ($StopBefore -ceq $phase) { throw "Interrupted before $phase." }
    if ($phase -eq 'checkpoint') {
        if (!$undo) {
            foreach ($row in $plan.rows) {
                if (!$row.before.present) { continue }
                $path=Get-MigrationTarget $row
                $copy=Assert-OcmiPath "$vault\$($row.restore)"
                if (![IO.File]::Exists($copy)) {
                    if (!(Test-OpState (Get-OpFile $path -Writing) $row.before)) { throw 'Lost original.' }
                    Write-OpFile $copy ([IO.File]::ReadAllBytes($path))
                }
            }
        }
        Assert-OpOriginals $record
        Set-MigrationMarker $false
    } elseif ($phase -eq 'cleanup') {
        Assert-MigrationFiles ($undo ? 'before' : 'after')
        if ($undo) {
            foreach ($dir in $plan.create) {
                $path=Assert-OcmiPath $dir
                if ([IO.Directory]::Exists($path)) {
                    if ([IO.Directory]::GetFileSystemEntries($path).Count) { throw 'Preserve unexpected content on rollback.' }
                    [IO.Directory]::Delete($path,$false)
                }
            }
        }
        Set-MigrationMarker $true
    } else {
        foreach ($row in $plan.rows) {
            if ($row.phase -ceq $phase) { Invoke-MigrationRow $row $undo }
        }
        if (!$undo -and $phase.StartsWith('project')) {
            $p=$roots[$phase]
            $row=$plan.projects | Where-Object path -CEQ $p
            $null=Read-OcmiConnectedProject $p $row.projectId (Get-OcmiBinding $HomePath).Settings
        }
    }
    if ($StopAfter -ceq $phase) { throw "Interrupted after $phase." }
}

$package=Open-OcmiDelivery $Delivery $PSCommandPath
$catalogs=@()
$locks=[Collections.Generic.List[Threading.Mutex]]::new()
try {
    if ($package.release.version -cne '0.2.0') { throw 'Wrong migration delivery.' }
    foreach ($lib in 'OcmiPaths','OcmiSpace','OcmiOperation','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiPortable',
        'OcmiHandoff','OcmiAddonManifest','OcmiLibrary','OcmiLegacyLibrary','OcmiLegacyPersonal','OcmiMigrationPlan','Invoke-OcmiBase') {
        $script=Assert-OcmiPath "$PSScriptRoot\$lib.ps1"
        $stream=$package.entries["tools/$lib.ps1"].Open()
        try { if ((Get-FileDigest $script) -ne (Get-StreamHash $stream)) { throw "Unverified $lib." } }
        finally { $stream.Dispose() }
        if ($lib -ne 'Invoke-OcmiBase') { . $script }
    }
    Assert-OcmiId $OperationId
    $layout=Resolve-OcmiLayout -HomePath $HomePath -BackupRoot $RecoveryPath -SourcePath $Delivery
    $HomePath=$layout.Home
    $vault=Assert-OcmiPath "$($layout.Backup)\migration-$OperationId"
    $stage=Assert-OcmiPath "$vault\stage"
    $journal=Assert-OcmiPath "$vault\operation.json"
    $owner=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $roots=[ordered]@{home=$HomePath;recovery=$vault}
    $reserved=@($HomePath,$layout.Backup,$Delivery,$LegacyDelivery)+$CatalogDelivery
    for ($i=0;$i -lt $ProjectPath.Count;$i++) {
        $p=Assert-OcmiPath $ProjectPath[$i]
        foreach ($other in $reserved) {
            $prefix=(Assert-OcmiPath $other)+'\'
            if (($p+'\').StartsWith($prefix,'OrdinalIgnoreCase') -or $prefix.StartsWith($p+'\','OrdinalIgnoreCase')) { throw 'Overlapping roots.' }
        }
        $ProjectPath[$i]=$p
        $reserved+=$p
        $roots["project$i"]=$p
    }
    foreach ($dir in @($HomePath,$vault)+$ProjectPath | Sort-Object) {
        $key=Get-OpDigest (Get-OcmiPathInfo $dir).Identity.ToUpperInvariant()
        $mutex=[Threading.Mutex]::new($false,"Global\OCMI-$key")
        try { $held=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held=$true }
        if (!$held) { $mutex.Dispose(); throw 'Concurrent operation.' }
        $locks.Add($mutex)
        $marker=Assert-OcmiPath "$dir\.ocmi-operation"
        if ((Test-Path -LiteralPath $marker) -and [IO.File]::ReadAllText($marker) -cne $OperationId) { throw 'Foreign operation.' }
    }
    $legacy=Open-OcmiDelivery $LegacyDelivery $PSCommandPath -ArchiveOnly
    $catalogs+=$legacy
    if ($legacy.release.version -cne '0.1.7') { throw 'Expected legacy 0.1.7.' }
    if (![IO.File]::Exists($journal)) {
        if ($Mode -ne 'Prepare' -or (Test-Path -LiteralPath $vault)) { throw 'Prepare once in a new operation folder.' }
        foreach ($catalog in $CatalogDelivery) { $catalogs+=Open-OcmiDelivery $catalog $PSCommandPath -ArchiveOnly }
        $plan=New-MigrationStage
        $PlanHash=Get-OpPlanHash $plan
        $record=New-OpJournal
        Save-OpJournal
    } else {
        $record=Read-OpJournal $journal
        $plan=$record.plan
        if ((Get-OcmiTransferHash $record.roots) -cne (Get-OcmiTransferHash $roots) -or $plan.delivery -cne $package.release.sha256 -or
            $plan.legacy -cne $legacy.release.sha256 -or $record.operationId -cne $OperationId) { throw 'Different migration inputs.' }
    }
    $undo=$Mode -eq 'Rollback'
    Assert-MigrationInputs
    $costs=@(foreach ($row in $plan.rows) {
        $path=Get-MigrationTarget $row
        @{path=$path;bytes=$row.after.bytes;phase='all';category='installation'}
        if ($row.before.present) { @{path=$vault;bytes=$row.before.bytes;phase='all';category='checkpoint'} }
        if (!$undo) { Assert-OpBlob "$stage\$($row.area)\$($row.path)" $row.after.sha256 }
    })
    $costs+=@{path=$vault;bytes=2*[IO.FileInfo]::new($journal).Length+65536;phase='all';category='journal'}
    $space=@(Get-OcmiSpace $costs)
    $state=switch ($record.status) { 'verified' {'after'} 'preparing' {'before'} 'reversed' {'before'} default {'either'} }
    Assert-MigrationFiles $state
    if ($Mode -in 'Prepare','Preview','Verify') {
        [ordered]@{status=$record.status;planHash=$record.planHash;space=$space;plan=$plan} | ConvertTo-Json -Compress -Depth 24
        return
    }
    if ($record.planHash -cne $PlanHash) { throw 'Confirm the exact migration plan.' }
    if (($undo -and $record.status -eq 'reversed') -or (!$undo -and $record.status -eq 'verified')) {
        [ordered]@{status=$record.status;changed=0} | ConvertTo-Json -Compress
        return
    }
    if ($record.status -eq 'reversing' -and !$undo) { throw 'Finish rollback before retrying.' }
    if ($record.status -notin 'preparing','reversed','checkpoint') { Assert-OpOriginals $record }
    if ($record.status -in 'preparing','reversed') { $record.status='checkpoint'; Save-OpJournal }
    if ($undo -and $record.status -eq 'checkpoint') {
        Assert-MigrationFiles 'before'
        Set-MigrationMarker $true
        $record.status='reversed'
    } else {
        Invoke-MigrationPhase checkpoint $undo
        $record.status=$undo ? 'reversing' : 'applying'
        Save-OpJournal
        $phases=@('home','packages','personal')+@(for ($i=0;$i -lt $ProjectPath.Count;$i++) { "project$i" })
        if ($undo) { [array]::Reverse($phases) }
        foreach ($phase in $phases) { Invoke-MigrationPhase $phase $undo }
        Invoke-MigrationPhase cleanup $undo
        $record.status=$undo ? 'reversed' : 'verified'
    }
    foreach ($step in $record.steps) { $step.intent=$undo ? 'rollback' : 'apply'; $step.status='verified' }
    Save-OpJournal
    [ordered]@{status=$record.status;changed=$plan.rows.Count;originals=$record.originals.Count} | ConvertTo-Json -Compress
} finally {
    foreach ($lock in $locks) { $lock.ReleaseMutex(); $lock.Dispose() }
    foreach ($c in $catalogs) { $c.zip.Dispose() }
    $package.zip.Dispose()
}
