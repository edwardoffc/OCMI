#Requires -Version 7.0
[CmdletBinding()]
param([string]$HomePath, [string]$ProjectPath, [switch]$CheckContinuation, [string]$QueuePath)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"

# No drive discovery, implicit ownership or installer scan on the lookup path.
$shared = $null
$project = $null
if ($CheckContinuation -and !$ProjectPath) { throw 'Select a project for continuation.' }
if ($ProjectPath) {
    $ProjectPath = Assert-OcmiPath $ProjectPath
    $projectMarker = Assert-OcmiPath "$ProjectPath\.ocmi-operation"
    if (Test-Path -LiteralPath $projectMarker) { throw 'Pending project operation.' }
}
if (!$HomePath) {
    if (!$ProjectPath) { throw 'Select a home or a project.' }
    $root = Assert-OcmiPath -Path $ProjectPath
    $entry = Assert-OcmiPath -Path "$root\AGENTS.md"
    if (![IO.File]::Exists($entry)) { throw 'Missing project entry.' }
    $result = @{ mode = 'local'; project = $root; base = $null; versionStatus = 'unconfirmed'
        versionDetail = 'Missing project record.' }
    $file = Assert-OcmiPath "$root\.ocmi\project.json"
    if ([IO.File]::Exists($file)) {
        $project = Read-OcmiRecord $file project 'projectId language mode release plan exceptions'
        Assert-OcmiId $project.projectId
        if ($project.mode -isnot [string] -or $project.language -isnot [string] -or
            $project.language -cnotin 'en','ru' -or $project.exceptions -isnot [array]) {
            throw 'Invalid project settings.'
        }
        if ($project.plan -is [string]) {
            if ($project.plan -cne '.ocmi/memory/PLAN.md') { throw 'Invalid project plan.' }
        } else {
            Assert-OcmiFields $project.plan 'queueId'
            Assert-OcmiId $project.plan.queueId
        }
        if ($project.mode -ceq 'autonomous') {
            $local = Assert-OcmiPath "$root\.ocmi\system"
            if (Test-Path -LiteralPath (Assert-OcmiPath "$local\.ocmi-operation")) { throw 'Pending managed operation.' }
            $binding = Get-OcmiBinding $local
            Assert-OcmiIdentity $project.release $binding.Settings.release
            Assert-OcmiExceptions $project.exceptions
            if ($project.language -cne $binding.Settings.language -or $project.plan -cne '.ocmi/memory/PLAN.md' -or
                $binding.Machine.projects.Count) {
                throw 'Invalid autonomous project.'
            }
            $result.mode = 'autonomous'
            $result.base = $binding.Layout.Base
            $result.language = $binding.Settings.language
            $result.release = $project.release
            $result.versionStatus = 'verified'
            $result.Remove('versionDetail')
        } elseif ($project.mode -ceq 'connected') {
            $result.versionDetail = 'Select the bound home to verify the project release.'
        } else { throw 'Unsupported project mode.' }
        if ($project.plan -isnot [string] -and $CheckContinuation) { throw 'Shared queue needs the selected home.' }
    }
} else {
    $selected = Assert-OcmiPath $HomePath
    $marker = Assert-OcmiPath "$selected\.ocmi-operation"
    if ([IO.File]::Exists($marker) -or [IO.Directory]::Exists($marker)) { throw 'Pending managed operation.' }
    $binding = Get-OcmiBinding $HomePath $ProjectPath
    $shared = $binding.SharedContinuation
    $result = [ordered]@{
        mode = if ($ProjectPath) { 'connected' } else { 'home' }
        base = $binding.Layout.Base
        language = $binding.Settings.language
        homeId = $binding.Settings.homeId
        release = if ($ProjectPath) { $binding.Project.release } else { $binding.Settings.release }
        versionStatus = 'verified'
    }
}
if ($CheckContinuation) {
    if ($shared) {
        if (!$QueuePath -or (Assert-OcmiPath $QueuePath) -ine $shared) { throw 'Confirm the bound queue path.' }
    } elseif ($QueuePath) { throw 'Unexpected shared path.' }
    $check = & "$PSScriptRoot/Test-OcmiMemoryLink.ps1" -ProjectPath $ProjectPath -SharedContinuation $shared -AsObject
    if ($check.route.status -ne 'verified' -or $check.entry.status -ne 'verified') {
        throw "Continuation requires review. $($check.route.detail) $($check.entry.detail)"
    }
    $result.continuation = $check.route
}
$result | ConvertTo-Json -Compress
