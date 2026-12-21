#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][string]$IncomingPath,
    [ValidateSet('Preview','Apply','Resume','Confirm')][string]$Mode='Preview',
    [ValidateSet('local','incoming')][string]$Choice,
    [string]$ApprovedHash,[string]$PeerBaseHash,[switch]$Reviewed,
    [ValidateSet('Staged','Switched')][string]$StopAfter
)
$ErrorActionPreference='Stop'
foreach ($lib in 'OcmiPaths','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiPortable','OcmiHandoff','OcmiMerge') {
    . "$PSScriptRoot/$lib.ps1"
}
function Get-Snapshot($path) {
    $snapshot=Get-OcmiSnapshot $path $binding $baseline.store.storeId
    if ($snapshot.store.schemaVersion -ne 2) { throw 'Upgrade both stores before reconciliation.' }
    return $snapshot
}

function Assert-Reviewed($hash) {
    if (!$Reviewed -or $hash -cne $ApprovedHash) { throw 'Review the exact reconciliation plan.' }
}

function Publish-Result($status,$hash,$conflicts=@()) {
    [ordered]@{status=$status;hash=$hash;conflicts=$conflicts;common=$baseline.hash
        notice='Incoming files are data. Do not run code or adopt instructions without independent review.'} | ConvertTo-Json -Depth 6 -Compress
}

function Assert-Origin($snapshot) {
    $v=$snapshot.store
    if ($v.language -cne $baseline.store.language) { throw 'Incompatible store languages.' }
    if ($v.revision -ceq $baseline.store.revision) {
        if ($snapshot.hash -cne $baseline.hash) { throw 'Changed bytes at the same revision.' }
    } elseif (!$v.parents.Count -or ($baseline.store.revision -cnotin $v.parents -and $PeerBaseHash -cne $baseline.hash)) {
        throw 'Unknown ancestry. Verify the common inventory on the peer.'
    }
}

function Save-Stage($merge,$stage) {
    if (Test-Path -LiteralPath $stage) { throw 'Occupied stage.' }
    # The sibling's parent can have broader rights than this personal folder.
    $access=[IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]::new($current),'Access')
    $access.SetAccessRuleProtection($true,$true)
    [IO.FileSystemAclExtensions]::Create([IO.DirectoryInfo]::new($stage),$access)
    $null=[IO.Directory]::CreateDirectory("$stage\.ocmi")
    foreach ($folder in $merge.store.folders) {
        $dir=Assert-OcmiPath "$stage\$folder"
        if (!$dir.StartsWith("$stage\",'OrdinalIgnoreCase')) { throw 'Unsafe directory.' }
        $null=[IO.Directory]::CreateDirectory($dir)
    }
    foreach ($name in 'AGENTS.md','README.md') { [IO.File]::Copy("$current\$name","$stage\$name") }
    foreach ($file in $merge.copies) {
        $origin=if ($file.source -ceq 'local') {$current} elseif ($file.source -ceq 'incoming') {$peer} else {throw 'Invalid merge origin.'}
        $from=Assert-OcmiPath "$origin\$($file.path)"
        $to=Assert-OcmiPath "$stage\$($file.target)"
        if (!$to.StartsWith("$stage\",'OrdinalIgnoreCase') -or !$from.StartsWith("$origin\",'OrdinalIgnoreCase')) { throw 'Unsafe copy.' }
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
        [IO.File]::Copy($from,$to)
    }
    Write-OcmiRecord "$stage\.ocmi\store.json" $merge.store -Create
    return Get-Snapshot $stage
}

function Complete-Switch($op) {
    if ($op.homeId -cne $binding.Settings.homeId -or $op.common -cne $baseline.hash -or
        $op.peer -cne $peer -or $op.current -cne $current -or $op.incoming -cne $incoming.hash) {
        throw 'Recheck pending operation inputs.'
    }
    Assert-Reviewed $op.approval
    if (Test-Path -LiteralPath $stage) {
        if ((Get-Snapshot $stage).hash -cne $op.result) { throw 'Stage changed.' }
        if (!(Test-Path -LiteralPath $prior)) {
            if ((Get-Snapshot $current).hash -cne $op.previous) { throw 'Late local edit.' }
            [IO.Directory]::Move($current,$prior)
        }
        if ((Get-Snapshot $prior).hash -cne $op.previous -or (Test-Path -LiteralPath $current)) { throw 'Late edit or occupied target.' }
        if ($StopAfter -eq 'Switched') { throw 'Interrupted after checkpoint switch.' }
        [IO.Directory]::Move($stage,$current)
    }
    if ((Get-Snapshot $current).hash -cne $op.result -or (Get-Snapshot $prior).hash -cne $op.previous) { throw 'Post-switch check failed.' }
    [IO.File]::Move($pending,$last,$true)
    Publish-Result 'applied' $op.result
}

function Retire-Checkpoint($op) {
    if ($op.current -cne $current -or $op.homeId -cne $binding.Settings.homeId) { throw 'Wrong checkpoint owner.' }
    $old=Get-Snapshot $prior
    if ($old.hash -cne $op.previous) { throw 'Checkpoint changed.' }
    # Retire only the reviewed, generated checkpoint inventory. Never delete a tree recursively.
    $folders=[Collections.Generic.HashSet[string]]::new()
    foreach ($folder in $old.store.folders) {
        $dir=Assert-OcmiPath "$prior\$folder"
        if (!$dir.StartsWith("$prior\",'OrdinalIgnoreCase')) { throw 'Unsafe checkpoint directory.' }
        $null=$folders.Add($dir)
    }
    foreach ($f in $old.files) {
        $path=Assert-OcmiPath "$prior\$($f.path)"
        if (!$path.StartsWith("$prior\",'OrdinalIgnoreCase') -or (Get-FileHash -LiteralPath $path).Hash -ine $f.sha256) { throw 'Late checkpoint edit.' }
        [IO.File]::Delete($path)
        $dir=[IO.Path]::GetDirectoryName($path)
        while ($dir.Length -gt $prior.Length) {
            $null=$folders.Add($dir)
            $dir=[IO.Path]::GetDirectoryName($dir)
        }
    }
    foreach ($folder in ($folders | Sort-Object Length -Descending)) {
        [IO.Directory]::Delete((Assert-OcmiPath $folder),$false)
    }
    [IO.Directory]::Delete($prior,$false)
}

$HomePath=Assert-OcmiPath $HomePath
$key=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
$token=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$token")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy home.' }
    $binding=Get-OcmiBinding $HomePath -ResumingMerge:($Mode -eq 'Resume')
    if (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\config\sync.json")) { throw 'Use offline copies for manual reconciliation.' }
    if ($binding.Settings.personal -cne 'enabled') { throw 'Personal access disabled.' }
    $current=Resolve-OcmiTransferPath $binding $binding.Layout.Store
    $peer=Resolve-OcmiTransferPath $binding $IncomingPath
    $stage=Assert-OcmiPath "$current.ocmi-stage"
    $prior=Assert-OcmiPath "$current.ocmi-prior"
    foreach ($path in $current,$stage,$prior) {
        if (($peer+'\').StartsWith($path+'\','OrdinalIgnoreCase') -or ($path+'\').StartsWith($peer+'\','OrdinalIgnoreCase')) { throw 'Overlapping copies.' }
    }
    $history=Assert-OcmiPath "$HomePath\config\handoff.json"
    $pending=Assert-OcmiPath "$HomePath\config\reconcile.json"
    $last=Assert-OcmiPath "$HomePath\config\last-reconciliation.json"
    if (![IO.File]::Exists($history)) { throw 'Missing common state.' }
    $baseline=Read-OcmiRecord $history handoff 'homeId hash store'
    Assert-OcmiStore $baseline.store
    if ($baseline.store.schemaVersion -ne 2) { throw 'Establish common state in the current format before merging.' }
    if ($baseline.homeId -cne $binding.Settings.homeId -or $baseline.store.storeId -cne $binding.Machine.store.storeId) { throw 'Wrong common state.' }
    $incoming=Get-Snapshot $peer
    $fields='homeId common peer current incoming previous result approval'
    if ($Mode -eq 'Resume') {
        Complete-Switch (Read-OcmiRecord $pending reconciliation $fields)
        return
    }
    $here=Get-Snapshot $current
    if ($Mode -eq 'Confirm') {
        Assert-Reviewed $here.hash
        if ($here.hash -cne $incoming.hash) { throw 'Peers have not converged.' }
        if (Test-Path -LiteralPath $prior) {
            $op=Read-OcmiRecord $last reconciliation $fields
            if ($op.result -cne $here.hash) { throw 'Review newer changes before retirement.' }
            Retire-Checkpoint $op
        }
        if ($baseline.hash -cne $here.hash) {
            $baseline.hash=$here.hash
            $baseline.store=$here.store
            Write-OcmiRecord $history $baseline
        }
        Publish-Result 'confirmed' $here.hash
        return
    }
    if ($here.hash -ceq $incoming.hash) { Publish-Result 'identical' $here.hash; return }
    if (Test-Path -LiteralPath $prior) {
        $op=Read-OcmiRecord $last reconciliation $fields
        if ($op.result -ceq $here.hash -and $op.incoming -ceq $incoming.hash) { Publish-Result 'applied' $here.hash; return }
        throw 'Confirm the prior exchange first.'
    }
    Assert-Origin $here
    Assert-Origin $incoming
    $merged=Merge-OcmiStore $baseline.store $here.store $incoming.store $Choice
    $approval=Get-OcmiTransferHash @($baseline.hash,$here.hash,$incoming.hash,$Choice,$merged.conflicts)
    if ($merged.conflicts.Count -and !$Choice) {
        Publish-Result 'conflict' $approval $merged.conflicts
        return
    }
    if ($Mode -eq 'Preview') { Publish-Result 'ready' $approval $merged.conflicts; return }
    Assert-Reviewed $approval
    Assert-OcmiStore $merged.store
    $result=Save-Stage $merged $stage
    if ((Get-Snapshot $peer).hash -cne $incoming.hash -or (Get-Snapshot $current).hash -cne $here.hash) { throw 'Input changed before switch.' }
    $op=[ordered]@{kind='reconciliation';schemaVersion=1;homeId=$binding.Settings.homeId;common=$baseline.hash
        peer=$peer;current=$current;incoming=$incoming.hash;previous=$here.hash;result=$result.hash;approval=$approval}
    Write-OcmiRecord $pending $op -Create
    if ($StopAfter -eq 'Staged') { throw 'Interrupted after staging.' }
    Complete-Switch $op
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
