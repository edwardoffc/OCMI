#Requires -Version 7.0
# Offline list and verification. Catalogs supply data only.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [ValidateSet('Catalog','List','Connect','Update','Rollback','Disable','Enable','Verify',
        'Pin','OptOut','Decline','Inherit')][string]$Mode='List',
    [string]$Id, [string]$CatalogDelivery, [string]$ProjectPath, [string]$PersonalItemId,
    [string]$Version, [ValidateSet('en','ru')][string]$Language,
    [string[]]$AvailableProvider=@(),[switch]$Brief
)
$ErrorActionPreference='Stop'
$encoding=[Text.UTF8Encoding]::new($false,$true)
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
. "$PSScriptRoot/OcmiDelivery.ps1"
. "$PSScriptRoot/OcmiAddonManifest.ps1"
. "$PSScriptRoot/OcmiLibrary.ps1"
. "$PSScriptRoot/OcmiStore.ps1"

function Assert-CompatiblePackage($PackageInfo) {
    if ($PackageInfo.scope -cne 'project' -or $PackageInfo.checks.Count -or
        'SKILL.md' -cnotin @($PackageInfo.files | ForEach-Object { $_.target }) -or
        [version]$installedVersion -lt [version]$PackageInfo.compatibility.minimum -or
        ($PackageInfo.compatibility.maximumExclusive -and
            [version]$installedVersion -ge [version]$PackageInfo.compatibility.maximumExclusive)) {
        throw 'Incompatible package or unsupported scope.'
    }
}
function Save-Selection($Path,$Object,$OldHash) {
    $json=ConvertTo-Json -InputObject $Object -Depth 12 -Compress
    if ([IO.File]::ReadAllText($Path) -ceq $json) { return }
    $stage=Assert-OcmiPath "$Path.$([guid]::NewGuid()).new"
    $file=[IO.File]::Open($stage,'CreateNew','Write','None')
    try { $file.Write($encoding.GetBytes($json)); $file.Flush($true) } finally { $file.Dispose() }
    if ((Get-FileHash -LiteralPath (Assert-OcmiPath $Path)).Hash -ne $OldHash -or
        [IO.File]::ReadAllText((Assert-OcmiPath $stage)) -cne $json -or
        (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) {
        throw "Selection changed during update. Review $stage."
    }
    [IO.File]::Move($stage,$Path,$true)
}
function Get-EffectiveAddon($Item,[bool]$Inspect) {
    $local = $exceptions | Where-Object id -CEQ $Item.id
    $key = $Item.defaults[$Language]
    $origin = 'default'
    if ($local) {
        $origin = $local.mode
        if ($local.mode -eq 'pinned') { $key=$local.generation }
    }
    $g = $Item.generations | Where-Object generation -CEQ $key
    $result=[ordered]@{id=$Item.id;language=$Language;source=$origin;generation=$key
        version=$g.version;summary=$g.summary;status='available';workflowPath=$null}
    if ($Item.disabled) { $result.status='globallyDisabled' }
    elseif ($origin -in 'declined','disabled') { $result.status=$origin }
    elseif (!$g -or $g.language -cne $Language) { $result.status='unavailable' }
    elseif ($Inspect) {
        try {
            $file=Assert-OcmiPath "$root\$($Item.id)\$key\installed.json"
            if ((Get-FileDigest $file) -ine $g.recordHash) { throw 'Changed installation record.' }
            $pkg=Test-OcmiGeneration -Root $root -Id $Item.id -Generation $key -Language $Language
            $text=[IO.File]::ReadAllText((Assert-OcmiPath "$root\$($Item.id)\$key\addon.json"),$encoding)
            $m=Read-OcmiAddonManifest -id $Item.id -installedText $text
            Assert-CompatiblePackage $m
            if ($g.version -cne $pkg.version -or $m.summary -cne $g.summary) { throw 'Index mismatch.' }
            $result.catalog=$pkg.source
            $result.missingProviders=@($m.dependencies | Where-Object { $_.id -cnotin $AvailableProvider } | ForEach-Object { $_.id })
            $result.status='verified'
            $result.workflowPath=Assert-OcmiPath "$root\$($Item.id)\$key\files\SKILL.md"
        } catch { $result.status='unverified'; $result.detail=$_.Exception.Message }
    }
    [pscustomobject]$result
}

if (($Id -or $Mode -notin 'List','Catalog','Verify') -and !(Test-OcmiAddonId $Id)) { throw 'Expected an add-on ID.' }
if ($Brief -and $Mode -ne 'List') { throw 'Brief is for discovery only.' }
$isCatalog=$Mode -in 'Catalog','Connect','Update','Rollback'
$isProjectChange=$Mode -in 'Pin','OptOut','Decline','Inherit'
if ($isCatalog -ne [bool]$CatalogDelivery) { throw 'Supply a verified catalog only for catalog operations.' }
if ($isProjectChange -and !$ProjectPath -and !$PersonalItemId) { throw 'Select a project for an exception.' }
if ($PersonalItemId -and ($ProjectPath -or $isCatalog -or $Mode -in 'Disable','Enable')) { throw 'Select either a personal item or an external project.' }
if ($ProjectPath -and !$isProjectChange -and $Mode -notin 'List','Verify') { throw 'Choose home scope for library changes.' }
if (($Mode -in 'Rollback','Pin') -ne [bool]$Version) { throw 'Supply an exact version only for Pin or Rollback.' }
if ($Version) { $null=Get-OcmiAddonVersion $Version }
$HomePath=Assert-OcmiPath $HomePath
$lockKey=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($encoding.GetBytes($lockKey))).ToLowerInvariant()
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$hash")
$locked=$false
$archive=$null
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy home.' }
    if ($ProjectPath) {
        $receipt=Assert-OcmiPath "$ProjectPath\.ocmi\project.json"
        $receiptHash=(Get-FileHash -LiteralPath $receipt).Hash
    }
    $binding=Get-OcmiBinding $HomePath $ProjectPath
    if ($PersonalItemId) {
        Assert-OcmiId $PersonalItemId
        if ($binding.Settings.personal -cne 'enabled') { throw 'Personal route disabled.' }
        Assert-OcmiWriter $binding
        $storeRoot=Assert-OcmiPath $binding.Layout.Store
        $store=Read-OcmiStore $storeRoot $binding.Machine.store.storeId
        $selected=$store.items | Where-Object id -CEQ $PersonalItemId
        if (!$selected -or $selected.path.StartsWith($store.sections.archive+'/')) { throw 'Choose an active item.' }
        if ($selected.kind -eq 'project') {
            $location=Assert-OcmiPath "$storeRoot\$($selected.path)"
            $receipt=Assert-OcmiPath "$location\.ocmi\project.json"
            $receiptHash=(Get-FileHash -LiteralPath $receipt).Hash
            $context=@{release=$binding.Settings.release;language=$store.language}
            $binding.Project=Read-OcmiConnectedProject $location $PersonalItemId $context -AllowOriginal
        } elseif ($isProjectChange) { throw 'Topic inherits the home selection.' }
        if ($Language -and $Language -ine $store.language) { throw 'Use the personal language.' }
        $Language=$store.language
    }
    if (!$Language) { $Language=$binding.Settings.language }
    $Language=$Language.ToLowerInvariant()
    if ($ProjectPath -and $Language -cne $binding.Project.language) { throw 'Use the project language.' }
    $exceptions=$binding.Project.exceptions
    $installedVersion=$binding.Settings.release.version
    $root=Assert-OcmiPath "$HomePath\addons"
    $path=Assert-OcmiPath "$root\index.json"
    $before=(Get-FileHash -LiteralPath $path).Hash
    $index=Read-OcmiRecord $path library 'homeId entries'
    Assert-OcmiLibraryIndex $index $binding.Settings.homeId
    $item=$index.entries | Where-Object id -CEQ $Id
    if ($isCatalog) {
        $archive=Open-OcmiDelivery (Assert-OcmiPath $CatalogDelivery) $PSCommandPath -ArchiveOnly
        $entries=$archive.entries
        $catalog=Read-OcmiAddonCatalog
        if ($Mode -eq 'Catalog') {
            $rows=@($catalog.Values | Where-Object { $_.scope -eq 'project' -and (!$Id -or $_.id -ceq $Id) } |
                Select-Object id,version,summary,compatibility,dependencies)
            ConvertTo-Json -InputObject $rows -Depth 6 -Compress
            return
        }
        $manifest=$catalog[$Id]
        if (!$manifest) { throw 'Package missing from catalog.' }
        Assert-CompatiblePackage $manifest
        if (!$item) {
            $item=[ordered]@{id=$Id;disabled=$false;defaults=[ordered]@{en=$null;ru=$null};generations=@()}
            $index.entries += $item
        }
        $old=$item.generations | Where-Object generation -CEQ $item.defaults[$Language]
        if ($Mode -ne 'Connect' -and !$old) { throw 'Connect a compatible package first.' }
        if ($Mode -eq 'Rollback') {
            if ($Version -cne $manifest.version -or [version]$Version -ge [version]$old.version) { throw 'Expected an exact earlier version.' }
        } elseif ($old -and [version]$manifest.version -lt [version]$old.version) { throw 'Use explicit Rollback.' }
        $gen=Get-OcmiCatalogGeneration -Manifest $manifest -Language $Language
        $same=$item.generations | Where-Object { $_.language -ceq $Language -and $_.version -ceq $manifest.version }
        if ($same -and $same.generation -cne $gen) { throw 'Different bytes for the same version.' }
        $src=[ordered]@{}
        foreach ($key in 'archive','sha256','sourceCommit','version') { $src[$key]=$archive.release.$key }
        $pkg=Install-OcmiGeneration -Root $root -Manifest $manifest -Language $Language -Source $src
        if ($pkg.generation -cne $gen) { throw 'Installed identity mismatch.' }
        $recordHash=(Get-FileDigest (Assert-OcmiPath "$root\$Id\$gen\installed.json")).ToLowerInvariant()
        if ($same -and $same.recordHash -cne $recordHash) { throw 'Changed installation record.' }
        if (!$same) {
            $item.generations += [ordered]@{generation=$gen;language=$Language;version=$manifest.version
                summary=$manifest.summary;recordHash=$recordHash}
        }
        $item.defaults[$Language]=$gen
    } elseif ($Id -and !$item) { throw 'Unknown add-on.' }
    if ($Mode -in 'Enable','Disable') { $item.disabled=($Mode -eq 'Disable') }
    if ($isProjectChange) {
        $exceptions=@($exceptions | Where-Object id -CNE $Id)
        if ($Mode -ne 'Inherit') {
            $pin=$null
            if ($Mode -eq 'Pin') {
                $pin=($item.generations | Where-Object {$_.language -ceq $Language -and $_.version -ceq $Version}).generation
                if (!$pin) { throw 'Version not installed for this language.' }
            }
            if ($Mode -eq 'Pin') {
                $candidate=$item.generations | Where-Object generation -CEQ $pin
                if ((Get-FileDigest (Assert-OcmiPath "$root\$Id\$pin\installed.json")) -ine $candidate.recordHash) {
                    throw 'Changed installation record.'
                }
                $null=Test-OcmiGeneration -Root $root -Id $Id -Generation $pin -Language $Language
            }
            $policy=@{Pin='pinned';OptOut='disabled';Decline='declined'}
            $exceptions += [ordered]@{id=$Id;mode=$policy[$Mode];generation=$pin}
        }
        Assert-OcmiExceptions $exceptions
        $binding.Project.exceptions=$exceptions
        Save-Selection $receipt $binding.Project $receiptHash
        if ($PersonalItemId -and (Get-FileHash -LiteralPath $receipt).Hash -ne $receiptHash) {
            Save-OcmiStore -Root $storeRoot -Store $store -ChangedId $PersonalItemId
        }
    } elseif ($Mode -notin 'List','Verify') {
        Assert-OcmiLibraryIndex $index $binding.Settings.homeId
        Save-Selection $path $index $before
    }
    $rows=@(foreach ($row in $index.entries) {
        if (!$Id -or $row.id -ceq $Id) { Get-EffectiveAddon $row ($Mode -ne 'List') }
    })
    if ($Brief) { $rows=@($rows | Select-Object id,version,status,source,summary) }
    ConvertTo-Json -InputObject $rows -Depth 8 -Compress
} finally {
    if ($archive) { $archive.zip.Dispose() }
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
