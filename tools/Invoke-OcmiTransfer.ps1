#Requires -Version 7.0
# This command performs only local filesystem copies. No credentials, provider or network client.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [ValidateSet('Preview','Export','Revoke','ClientInfo')][string]$Mode='Preview',
    [string]$Destination,
    [string[]]$Include=@('.'), [string[]]$Exclude=@(),
    [string[]]$Sensitive=@(), [string[]]$AllowSensitive=@(),
    [ValidateSet('Once','UntilRevoked','Until')][string]$Duration='Once',
    [string]$ExpiresUtc, [string]$ApprovedHash,
    [switch]$Reviewed, [switch]$Reuse, [switch]$ShowNames, [switch]$NoSave
)
$ErrorActionPreference='Stop'
$notice='An external client can send files, including secrets, before OCMI runs. OCMI cannot filter that client. Use a private local path outside its scope for excluded files.'
if ($Mode -eq 'ClientInfo') {
    [ordered]@{status='information';externalClient=$notice;upload=$false} | ConvertTo-Json -Compress
    return
}
if ($NoSave) { '{"status":"skip"}'; return }
foreach ($lib in 'OcmiPaths','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiPortable','OcmiHandoff') {
    . "$PSScriptRoot/$lib.ps1"
}

# Exact slash-separated names, no wildcard expansion or probes of user-supplied selectors.
function Test-Selected([string]$Name, [string[]]$Rules) {
    foreach ($rule in $Rules) {
        if ($rule -ceq '.' -or $Name.Equals($rule,'Ordinal') -or $Name.StartsWith($rule+'/','Ordinal')) {
            return $true
        }
    }
    return $false
}

function Get-Selection($Snapshot) {
    $everything=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $null=$everything.Add('.')
    foreach ($folder in $Snapshot.store.folders) { $null=$everything.Add($folder) }
    foreach ($f in $Snapshot.files) { $null=$everything.Add($f.path) }
    if (!$Include.Count) { throw 'Choose a scope.' }
    foreach ($rule in @($Include)+@($Exclude)+@($Sensitive)+@($AllowSensitive)) {
        if (!$everything.Contains($rule)) { throw 'Unknown transfer selection. Use exact relative names from this snapshot.' }
    }

    $reasons=[ordered]@{outsideScope=0;localOnly=0;needsConsent=0;control=0}
    $names=[ordered]@{}
    $selected=[Collections.Generic.List[object]]::new()
    $dirs=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $full=$true
    # Decide from owners' labels and common sensitive names only. Do not open user files to classify them.
    $hint='(?:^|[/._ -])(?:\.env|\.ssh|\.gnupg|\.aws|\.kube|\.netrc|\.npmrc|\.pypirc|credentials?|secrets?|passwords?|tokens?|id_[^/]+|(?:api|private)[-_ ]?keys?|парол[^/]*|секрет[^/]*|ключи)(?:$|[./_ -])|\.(?:pem|key|pfx|p12|kdbx?|ovpn)$'
    foreach ($entry in $everything) {
        if ($entry -eq '.') { continue }
        $reason=if (Test-Selected $entry $Exclude) { 'localOnly' }
            elseif (!(Test-Selected $entry $Include)) { 'outsideScope' }
            elseif (($entry -match $hint -or (Test-Selected $entry $Sensitive)) -and
                    !(Test-Selected $entry $AllowSensitive)) { 'needsConsent' }
            else { 'include' }
        $names[$entry]=$reason
        if ($reason -ne 'include') { $full=$false; $reasons[$reason]++ }
    }

    # Only a complete snapshot may carry a store ID, managed records, or reconciliation history.
    foreach ($entry in $everything) {
        if ($entry -eq '.' -or $names[$entry] -ne 'include') { continue }
        if (!$full -and ($entry -ceq 'README.md' -or $entry -match '(^|/)(?:\.ocmi(/|$)|AGENTS\.md$)')) {
            $names[$entry]='control'
            $reasons.control++
        }
    }
    foreach ($f in $Snapshot.files) {
        if ($names[$f.path] -eq 'include') { $selected.Add($f) }
    }
    foreach ($folder in $Snapshot.store.folders) {
        if ($names[$folder] -eq 'include') { $null=$dirs.Add($folder) }
    }
    # Add necessary ancestors, including .ocmi for a complete export.
    foreach ($path in @($dirs)+@($selected | ForEach-Object path)) {
        $p=$path
        while ($p.Contains('/')) {
            $p=$p.Substring(0,$p.LastIndexOf('/'))
            if ($names.Contains($p) -and $names[$p] -notin 'include','ancestor') {
                $reasons[$names[$p]]--
                $names[$p]='ancestor'
            }
            $null=$dirs.Add($p)
        }
    }
    $folders=[string[]]@($dirs)
    [array]::Sort($folders,[StringComparer]::Ordinal)
    return [ordered]@{full=$full;files=$selected.ToArray();folders=$folders;names=$names;excluded=$reasons}
}

function Get-Endpoint($Path) {
    $place=Resolve-OcmiTransferPath $binding $Path
    $target=Get-OcmiPathInfo $place
    foreach ($root in $binding.Layout.Home,$binding.Layout.Store) {
        $src=(Get-OcmiPathInfo $root).Identity+'\'
        $dest=$target.Identity+'\'
        if ($dest.StartsWith($src,'OrdinalIgnoreCase') -or $src.StartsWith($dest,'OrdinalIgnoreCase')) {
            throw 'Overlapping paths.'
        }
    }
    if (Test-Path -LiteralPath $place) { throw 'Occupied destination.' }
    $parent=Assert-OcmiPath ([IO.Path]::GetDirectoryName($place))
    $parentId=[Ocmi.WindowsPathInspection]::InspectTarget($parent,$true,$true)
    return [ordered]@{path=$target.Path;identity=$target.Identity;parentId=$parentId}
}

function New-PrivateStage($Path) {
    if (Test-Path -LiteralPath $Path) { throw 'Stage in use.' }
    $security=[Security.AccessControl.DirectorySecurity]::new()
    $security.SetAccessRuleProtection($true,$false)
    foreach ($id in $owner,[Security.Principal.SecurityIdentifier]::new('S-1-5-18')) {
        $security.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
            $id,'FullControl','ContainerInherit,ObjectInherit','None','Allow'))
    }
    $dir=[IO.DirectoryInfo]::new($Path)
    [IO.FileSystemAclExtensions]::Create($dir,$security)
    $acl=[IO.FileSystemAclExtensions]::GetAccessControl($dir)
    $rules=$acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])
    if (!$acl.AreAccessRulesProtected -or $rules.Count -ne 2 -or
        @($rules | Where-Object { $_.IdentityReference.Value -notin $owner.Value,'S-1-5-18' }).Count) {
        throw 'Private directory required.'
    }
}

function Copy-Selected($Root,$Stage,$Plan) {
    foreach ($folder in $Plan.folders) {
        $null=[IO.Directory]::CreateDirectory((Assert-OcmiPath "$Stage\$folder"))
    }
    foreach ($f in $Plan.files) {
        $from=Assert-OcmiPath "$Root\$($f.path)"
        $to=Assert-OcmiPath "$Stage\$($f.path)"
        $inputStream=[IO.File]::Open($from,'Open','Read','Read')
        try {
            if ($inputStream.Length -ne $f.bytes -or
                [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($inputStream)) -ine $f.sha256) {
                throw 'Changed file.'
            }
            $inputStream.Position=0
            $outputStream=[IO.File]::Open($to,'CreateNew','Write','None')
            try { $inputStream.CopyTo($outputStream); $outputStream.Flush($true) } finally { $outputStream.Dispose() }
        } finally { $inputStream.Dispose() }
    }
}

function Assert-Export($Root,$Plan,$Snapshot) {
    if ($Plan.full) {
        $readback=Get-OcmiSnapshot $Root $binding $Snapshot.store.storeId
        if ($readback.hash -cne $Snapshot.hash) { throw 'Different store.' }
        return
    }
    $expected=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    foreach ($f in $Plan.files) { $expected.Add($f.path,$f) }
    foreach ($d in $Plan.folders) { $expected.Add($d,$null) }
    $pending=[Collections.Generic.Stack[string]]::new()
    $pending.Push($Root)
    while ($pending.Count) {
        foreach ($path in [IO.Directory]::EnumerateFileSystemEntries($pending.Pop())) {
            $file=Assert-OcmiPath $path
            $name=[IO.Path]::GetRelativePath($Root,$file).Replace('\','/')
            if (!$expected.ContainsKey($name)) { throw 'Extra path.' }
            $f=$expected[$name]
            if ($null -eq $f) {
                if (![IO.Directory]::Exists($file)) { throw 'Missing directory.' }
                $pending.Push($file)
            } elseif ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ine $f.sha256) {
                throw 'Different data.'
            }
            $null=$expected.Remove($name)
        }
    }
    if ($expected.Count) { throw 'Incomplete copy.' }
}

function Test-Expiry {
    if ($Duration -eq 'Until') {
        if ($ExpiresUtc -cnotmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$') { return $false }
        return [DateTimeOffset]::Parse($ExpiresUtc,[Globalization.CultureInfo]::InvariantCulture) -gt [DateTimeOffset]::UtcNow
    }
    return !$ExpiresUtc
}

$locked=$false
$mutex=$null
$phase='Check the verified home and operation status.'
$stageId=$null
try {
    $HomePath=Assert-OcmiPath $HomePath
    $key=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
    $token=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
    $mutex=[Threading.Mutex]::new($false,"Global\OCMI-$token")
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy.' }
    $binding=Get-OcmiBinding $HomePath
    $owner=[Security.Principal.WindowsIdentity]::GetCurrent().User
    $phase='Specify an absolute destination below an existing local parent directory.'
    $Destination=ConvertTo-OcmiLocalPath $Destination
    # Keep only a local generation and a scoped digest. Revoke works after the target goes offline.
    $slot=Get-OcmiTransferHash $Destination.Normalize().ToUpperInvariant()
    $recordPath=Assert-OcmiPath "$HomePath\config\transfer-$slot.json"
    $next=[ordered]@{kind='transfer';schemaVersion=1;epoch=[guid]::NewGuid().ToString();grant=$null}
    if ($Mode -eq 'Revoke') {
        Write-OcmiRecord $recordPath $next
        '{"status":"revoked","existingCopiesRemoved":false}'
        return
    }
    $phase='Enable the selected personal store before transfer.'
    if ($binding.Settings.personal -cne 'enabled' -or !$binding.Machine.store) { throw 'Disabled.' }
    $phase='Review the destination. It must be vacant, local and separate from the home, store, backups and projects.'
    $endpoint=Get-Endpoint $Destination
    $phase='Review the local transfer decision or revoke it.'
    $prior=$null
    if ([IO.File]::Exists($recordPath)) {
        $prior=Read-OcmiRecord $recordPath transfer 'epoch grant'
        Assert-OcmiId $prior.epoch
        if ($null -ne $prior.grant -and ($prior.grant -isnot [string] -or $prior.grant -cnotmatch '\A[0-9a-f]{64}\z')) {
            throw 'Invalid permission.'
        }
    }
    $phase='Use Once, UntilRevoked or Until with a future UTC time in yyyy-MM-ddTHH:mm:ssZ format.'
    if (!(Test-Expiry)) { throw 'Invalid duration.' }
    $phase='Verify the local inventory and refresh outside edits before transfer.'
    $root=Resolve-OcmiTransferPath $binding $binding.Machine.store.path
    $snapshot=Get-OcmiSnapshot $root $binding $binding.Machine.store.storeId
    if ($snapshot.store.schemaVersion -ne 2) { throw 'Revision required.' }
    $phase='Review exact scope, excluded paths and sensitive selections.'
    $selection=Get-Selection $snapshot
    $scope=[ordered]@{
        owner=$owner.Value;home=$binding.Settings.homeId;store=$snapshot.store.storeId
        source=$root;target=$endpoint;duration=$Duration;until=$ExpiresUtc
        include=$Include;exclude=$Exclude;sensitive=$Sensitive;allowed=$AllowSensitive
        full=$selection.full;folders=$selection.folders;files=@($selection.files | ForEach-Object path)
    }
    $grant=Get-OcmiTransferHash $scope
    $canReuse=$Duration -ne 'Once' -and $prior.grant -ceq $grant
    $hash=Get-OcmiTransferHash ([ordered]@{scope=$grant;snapshot=$snapshot.hash;epoch=$prior.epoch})
    $report=[ordered]@{status='preview';hash=$hash;completeStore=$selection.full;reusable=$canReuse
        files=$selection.files.Count;folders=$selection.folders.Count;excluded=$selection.excluded;externalClient=$notice}
    if ($Mode -eq 'Preview') {
        if ($ShowNames) { $report.paths=$selection.names }
        $report | ConvertTo-Json -Depth 5 -Compress
        return
    }
    $phase='Review the current preview and exact hash or supply a valid saved choice.'
    if ($Reuse) {
        if (!$canReuse -or $Reviewed -or $ApprovedHash) { throw 'No reusable grant.' }
    } elseif (!$Reviewed -or $ApprovedHash -cne $hash) { throw 'Stale or missing approval.' }
    if (!$selection.files.Count -and !$selection.folders.Count) { throw 'Nothing selected.' }

    $phase='The source or destination changed. Review again.'
    Assert-OcmiWriter $binding
    if ((Get-OcmiTransferHash (Get-Endpoint $Destination)) -cne (Get-OcmiTransferHash $endpoint) -or
        (Get-OcmiSnapshot $root $binding $snapshot.store.storeId).hash -cne $snapshot.hash) { throw 'Changed.' }
    if (!(Test-Expiry)) { throw 'Expired.' }
    $stageId='.ocmi-export-'+[guid]::NewGuid().ToString('N')
    $stage=Assert-OcmiPath ([IO.Path]::Combine([IO.Path]::GetDirectoryName($Destination),$stageId))
    $phase='Transfer incomplete. Inspect the private stage beside the requested destination.'
    New-PrivateStage $stage
    Copy-Selected $root $stage $selection
    Assert-Export $stage $selection $snapshot
    if ((Get-OcmiSnapshot $root $binding $snapshot.store.storeId).hash -cne $snapshot.hash -or
        (Get-OcmiTransferHash (Get-Endpoint $Destination)) -cne (Get-OcmiTransferHash $endpoint) -or
        !(Test-Expiry)) { throw 'Late change.' }
    # Consume the approval before publishing the verified folder. Never merge or overwrite.
    Write-OcmiRecord $recordPath $next
    [IO.Directory]::Move($stage,$Destination)
    $stageId=$null
    $phase='Check the resulting destination before using it.'
    Assert-Export (Assert-OcmiPath $Destination) $selection $snapshot
    if ($Duration -ne 'Once' -and (Test-Expiry)) {
        # A failed move or readback must never leave a reusable grant.
        $phase='The copy passed verification but permission could not be saved. Review again before reuse.'
        $next.grant=$grant
        Write-OcmiRecord $recordPath $next
    }
    $report.status='verified'
    $report.reusable=$null -ne $next.grant
    $report | ConvertTo-Json -Depth 5 -Compress
} catch {
    # Do not echo filenames, user content or provider exceptions.
    if ($stageId) { throw "$phase $stageId" }
    throw $phase
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    if ($null -ne $mutex) { $mutex.Dispose() }
}
