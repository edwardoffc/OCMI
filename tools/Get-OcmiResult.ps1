#Requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $SelectionPath)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false, $true)
$statuses = @('verified', 'incomplete', 'unverified')
$exceptions = [Collections.Generic.List[object]]::new()
$results = [Collections.Generic.List[object]]::new()
$exitCode = 0

function Read-Selection {
    $file = Get-Item -LiteralPath $SelectionPath
    $document = [System.Text.Json.JsonDocument]::Parse([IO.File]::ReadAllText($file.FullName, $encoding))
    try {
        $seen = @{}
        $paths = @('root', 'baseReport', 'addonReport')
        $codes = @('baseExitCode', 'addonExitCode')
        foreach ($item in $document.RootElement.EnumerateArray()) {
            $row = @{}
            foreach ($property in $item.EnumerateObject()) {
                $key = $property.Name
                if ($row.ContainsKey($key)) { throw "Duplicate selection field: $key." }
                if ($key -cin $codes) { $row[$key] = $property.Value.GetInt32() }
                elseif ($key -cin $paths -or $key -ceq 'scope') { $row[$key] = $property.Value.GetString() }
                else { throw "Unknown selection field: $key." }
            }
            if ($row.Count -ne 6 -or $row.scope -cnotin @('home','project')) {
                throw 'Select a scope, root, both Verify reports and both original exit codes.'
            }
            foreach ($key in $paths) {
                if (-not [IO.Path]::IsPathFullyQualified($row[$key])) { throw "Expected an absolute $key path." }
                $row[$key] = [IO.Path]::GetFullPath($row[$key])
            }
            $rootKey = [IO.Path]::TrimEndingDirectorySeparator($row.root)
            if ($seen.ContainsKey($rootKey)) { throw "Duplicate selected root: $rootKey." }
            $seen[$rootKey] = $true
            $row
        }
        if (-not $seen.Count) { throw 'Select at least one root.' }
    } finally { $document.Dispose() }
}

function Add-Exception($Result, $Kind, $Detail, $Code) {
    $exceptions.Add([ordered]@{ root = $Result.root; check = $Kind; detail = $Detail })
    $Result.exitCode = [Math]::Max([int] $Result.exitCode, [int] $Code)
}

function Read-Verification($Row, $Result, $Kind) {
    $path = $Row[$Kind + 'Report']
    $code = $Row[$Kind + 'ExitCode']
    $evidence = [ordered]@{ reportPath = $path; exitCode = $code }
    $Result.evidence[$Kind] = $evidence
    try {
        $summary = & "$PSScriptRoot/Get-OcmiReportSummary.ps1" -ReportPath $path -ExitCode $code -AsObject
        if (-not $? -or $summary -isnot [Collections.IDictionary] -or $summary.exitCode -ne $code -or
            $summary.reportPath -cne $path -or $summary.status -cne $statuses[$code] -or
            $summary.scope -cne $Row.scope -or $summary.changed) { throw 'Unexpected Verify summary.' }
        $target = $summary[$Row.scope]
        if ($Kind -eq 'addon') {
            $target = $summary.root
            if ($summary.filterId -cne '' -or $summary.mode -cne 'Verify') {
                throw 'A full add-on Verify report with an empty filterId is required.'
            }
        } elseif (-not $summary.components -or ($Row.scope -eq 'project' -and
            ($summary.mode -cne 'Verify' -or $null -ne $summary.backup))) {
            throw 'Expected a read-only base verification.'
        }
        if ($target -cne $Row.root) { throw "Report root differs from selection: $target." }
        return $summary
    } catch {
        Add-Exception $Result $Kind $_.Exception.Message 2
        try { $evidence.original = [IO.File]::ReadAllText($path, $encoding) }
        catch { $evidence.readError = $_.Exception.Message }
    }
}

function Get-CheckStatus($Components, $Required) {
    if ($Components.status -ccontains 'unverified') { return 'unverified' }
    if ($Components | Where-Object { $_.status -cne 'verified' }) { return 'incomplete' }
    foreach ($id in $Required) {
        if ($Components.id -cnotcontains $id) { return 'unverified' }
    }
    return 'verified'
}

function Set-BaseResult($Result, $Base) {
    $Result.selectedDelivery = [ordered]@{
        version = $Base.version; sourceCommit = $Base.sourceCommit; sha256 = $Base.archiveSHA256
    }
    $Result.recordedRelease = $Base.recordedRelease
    if ($Result.scope -eq 'home') {
        $identity = @('version','home-release')
        $route = @('coordinator-state')
        $required = @('delivery','home-layout','home-entry','local-setup')
    } else {
        $identity = @('project-version','installation','project-version-label')
        $route = @('project-entry-links','continuation-route')
        $required = @('project-entry')
    }
    $ignored = $identity + $route + @('personal','personal-entry','personal-choice','toolData','continuation','STATE','PLAN')
    $files = @($Base.components | Where-Object {
        $_.id -cnotin $ignored -and $_.id -notmatch '-(generation|selection)$'
    })
    $Result.baseFiles = Get-CheckStatus $files $required
    $Result.installedIdentity = Get-CheckStatus @($Base.components | Where-Object { $_.id -cin $identity }) $identity
    if (-not $Base.recordedRelease -or -not $Base.archiveSHA256) { $Result.installedIdentity = 'unverified' }
    $continuation = Get-CheckStatus @($Base.components | Where-Object { $_.id -cin ($route + 'continuation') }) $route
    $Result.continuation = [ordered]@{ status = $continuation; route = $Base.continuation }
    if ($Result.scope -eq 'project' -and $null -eq $Base.continuation) { $Result.continuation.status = 'unverified' }
    if ($Result.continuation.status -ne 'verified') { $Result.continuation.readiness = 'blocked' }
    elseif ($Result.scope -eq 'home') { $Result.continuation.readiness = 'readback' }
    else { $Result.continuation.readiness = $Base.continuation.readiness }
    if ($Base.exitCode) {
        $issues = @($Base.components | Where-Object { $_.status -cnotin @('verified','declined','disabled','notConfigured') })
        Add-Exception $Result 'base' $issues $Base.exitCode
    } elseif ('verified' -cne $Result.baseFiles -or 'verified' -cne $Result.installedIdentity -or
        'verified' -cne $Result.continuation.status) {
        Add-Exception $Result 'base' 'Required component or continuation evidence is missing.' 2
    }
}

function Set-AddonResult($Result, $Addon) {
    $Result.addons = $Addon.status
    $Result.enabled = @($Addon.addons | Where-Object selection -CEQ 'enabled')
    $Result.dependencies = @(foreach ($row in $Result.enabled) {
        foreach ($dependency in $row.dependencies) {
            [ordered]@{ addon = $row.id; kind = $dependency.kind; id = $dependency.id
                status = $dependency.status; observation = $dependency.observation; liveAccess = 'notChecked' }
        }
    })
    if ($Addon.exitCode) {
        $issues = @($Addon.addons | Where-Object {
            $_.selection -cin @('migrationPending','unverified') -or $_.operationError -or
            ($_.selection -ceq 'enabled' -and ($_.files.status -cne 'verified' -or -not $_.installedCompatible -or
             $_.binding.status -cnotin @('verified','notApplicable') -or $_.entry.status -cnotin @('verified','notApplicable')))
        })
        Add-Exception $Result 'addon' ([ordered]@{ error = $Addon.error; issues = $issues }) $Addon.exitCode
    }
}

try {
    $selection = @(Read-Selection)
    foreach ($row in $selection) {
        $result = [ordered]@{
            scope = $row.scope; root = $row.root; exitCode = 0; status = 'unverified'
            baseFiles = 'unverified'; installedIdentity = 'unverified'; continuation = @{ status = 'unverified'; readiness = 'blocked' }
            addons = 'unverified'; enabled = $null; runtime = 'notChecked'; dependencies = $null; evidence = [ordered]@{}
        }
        $results.Add($result)
        $base = Read-Verification $row $result 'base'
        $addon = Read-Verification $row $result 'addon'
        if ($base) { Set-BaseResult $result $base }
        if ($addon) { Set-AddonResult $result $addon }
        if ($base -and $addon -and ($base.version -cne $addon.version -or $base.sourceCommit -cne $addon.sourceCommit)) {
            Add-Exception $result 'delivery' 'Base and add-on delivery identities differ.' 2
        }
        $result.status = $statuses[$result.exitCode]
        $exitCode = [Math]::Max($exitCode, $result.exitCode)
    }
} catch {
    $exceptions.Add([ordered]@{ check = 'selection'; detail = $_.Exception.Message })
    $exitCode = 2
}
[ordered]@{ status = $statuses[$exitCode]; exceptions = $exceptions; roots = $results } |
    ConvertTo-Json -Depth 14 -EscapeHandling EscapeNonAscii
exit $exitCode
