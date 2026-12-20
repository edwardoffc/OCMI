#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][string]$ProjectPath,
    [Parameter(Mandatory)][ValidateSet('Register','Rebind','SetOverview')][string]$Mode,
    [Parameter(Mandatory)][string]$ProjectId,
    [string]$PreviousPath,
    [switch]$Overview,
    [string]$QueuePath
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"

function Assert-RegistryIdle($Root) {
    $marker = Assert-OcmiPath "$Root\.ocmi-operation"
    if ([IO.File]::Exists($marker) -or [IO.Directory]::Exists($marker)) { throw 'Pending managed operation.' }
}

function Set-RegistryQueue($Machine, $Project, $Path) {
    $owner = "$Path\.ocmi\memory"
    if ($Project.plan -is [string]) {
        if ($QueuePath) { throw 'Local project cannot select a shared queue.' }
    } else {
        if (!$QueuePath) { throw 'Select the agreed shared PLAN.md explicitly.' }
        $queue = Assert-OcmiPath $QueuePath
        if ($queue.Normalize().StartsWith($Path.Normalize() + '\','OrdinalIgnoreCase')) {
            throw 'Shared queue must be outside the project.'
        }
        foreach ($name in 'STATE.md','PLAN.md') {
            $local = Assert-OcmiPath "$owner\$name"
            if ([IO.File]::Exists($local) -or [IO.Directory]::Exists($local)) { throw 'Competing local continuation.' }
        }
        $owner = [IO.Path]::GetDirectoryName($queue)
        $existing = $Machine.queues | Where-Object { $_.queueId -eq $Project.plan.queueId }
        if (!$existing) {
            $Machine.queues += [ordered]@{ queueId = $Project.plan.queueId; path = $queue }
        } elseif ($existing.queueId -cne $Project.plan.queueId -or !$existing.path.Equals($queue,'OrdinalIgnoreCase')) {
            throw 'Shared queue binding differs. Reconcile its consumers first.'
        }
    }
    foreach ($name in 'STATE.md','PLAN.md') {
        $file = Assert-OcmiPath "$owner\$name"
        if (![IO.File]::Exists($file)) { throw "Missing continuation file $name." }
    }
}

function Get-RegistryUpdate {
    Assert-RegistryIdle $layout.Home
    $binding = Get-OcmiBinding $layout.Home
    $machine = $binding.Machine
    $row = $machine.projects | Where-Object { $_.projectId -eq $ProjectId }
    if ($Mode -eq 'SetOverview') {
        # Revocation needs only the device record, even for an offline volume.
        if (!$row -or $row.projectId -cne $ProjectId -or
            !$row.path.Equals($registeredPath,'OrdinalIgnoreCase')) {
            throw 'Expected the registered project ID and path.'
        }
        if ($Overview) {
            $verified = Get-OcmiBinding $layout.Home $row.path
            if ($verified.Project.projectId -cne $ProjectId) { throw 'Project binding changed.' }
        }
        if ($row.overview -eq [bool]$Overview) { return }
        $row.overview = [bool]$Overview
        return ConvertTo-Json -InputObject $machine -Depth 12 -Compress
    }
    Assert-RegistryIdle $layout.Project
    if ($Mode -eq 'Register') {
        if ($PreviousPath -or $row) { throw 'For a registered ID use Rebind with the prior path.' }
        $machine.projects += [ordered]@{ projectId = $ProjectId; path = $layout.Project; overview = [bool]$Overview }
    } else {
        if (!$row -or $row.projectId -cne $ProjectId -or !$PreviousPath -or
            !$row.path.Equals((ConvertTo-OcmiLocalPath $PreviousPath),'OrdinalIgnoreCase') -or
            $row.path.Equals($layout.Project,'OrdinalIgnoreCase')) { throw 'Expected the registered ID and prior path.' }
        # Only inspect the explicitly confirmed prior location. A namesake may now live there.
        $old = Assert-OcmiPath $PreviousPath
        Assert-RegistryIdle $old
        if ([IO.Directory]::Exists($old)) {
            $prior = Read-OcmiRecord "$old\.ocmi\project.json" project 'projectId language mode release plan exceptions'
            Assert-OcmiId $prior.projectId
            if ($prior.projectId -eq $ProjectId) { throw 'Duplicate project identity at the prior location.' }
        }
        $row.path = $layout.Project
        if ($changeOverview) { $row.overview = [bool]$Overview }
    }
    Assert-OcmiRegistry $machine $binding.Layout
    $project = Read-OcmiConnectedProject $layout.Project $ProjectId $binding.Settings
    Set-RegistryQueue $machine $project $layout.Project
    Assert-OcmiRegistry $machine $binding.Layout
    return ConvertTo-Json -InputObject $machine -Depth 12 -Compress
}

Assert-OcmiId $ProjectId
$changeOverview = $PSBoundParameters.ContainsKey('Overview')
if ($Mode -eq 'SetOverview') {
    if (!$changeOverview -or $PSBoundParameters.ContainsKey('PreviousPath') -or $PSBoundParameters.ContainsKey('QueuePath')) {
        throw 'Specify -Overview:$true or -Overview:$false without PreviousPath or QueuePath.'
    }
    $registeredPath = ConvertTo-OcmiLocalPath $ProjectPath
    $layout = Resolve-OcmiLayout -HomePath $HomePath
} else {
    $layout = Resolve-OcmiLayout -HomePath $HomePath -ProjectPath $ProjectPath
}
# Share the home lock with managed installation and recovery.
$identity = (Get-OcmiPathInfo $layout.Home).Identity.ToUpperInvariant()
$lockId = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($identity))) -Algorithm SHA256).Hash.ToLowerInvariant()
$mutex = [Threading.Mutex]::new($false,"Global\OCMI-$lockId")
$locked = $false
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { throw 'Another operation owns this home.' }
    $target = Assert-OcmiPath "$($layout.Config)\machine.json"
    $before = (Get-FileHash -LiteralPath $target).Hash
    $json = Get-RegistryUpdate
    if (!$json) {
        $current = Get-OcmiBinding $layout.Home
        if ((Get-FileHash -LiteralPath $target).Hash -ne $before) { throw 'Registry input changed.' }
        $current.Machine.projects | Where-Object { $_.projectId -ceq $ProjectId } | ConvertTo-Json -Compress
        return
    }
    $stage = Assert-OcmiPath "$target.$([guid]::NewGuid()).new"
    $stream = [IO.File]::Open($stage,'CreateNew','Write','None')
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($json)
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush($true)
    } finally { $stream.Dispose() }
    if ((Get-RegistryUpdate) -cne $json -or (Get-FileHash -LiteralPath $target).Hash -ne $before -or
        [IO.File]::ReadAllText((Assert-OcmiPath $stage)) -cne $json) {
        throw "Registry input changed. Review $stage."
    }
    [IO.File]::Move($stage,$target,$true)
    $result = Get-OcmiBinding $layout.Home $layout.Project
    $updated = $result.Machine.projects | Where-Object { $_.projectId -ceq $ProjectId }
    if ($Mode -eq 'SetOverview' -and (!$updated -or !$updated.path.Equals($registeredPath,'OrdinalIgnoreCase') -or
        $updated.overview -ne [bool]$Overview)) { throw 'Check the saved overview permission.' }
    $updated | ConvertTo-Json -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
