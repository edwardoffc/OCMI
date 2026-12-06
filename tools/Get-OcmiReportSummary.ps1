#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $ReportPath,
    [Parameter(Mandatory)] [ValidateRange(0, 2)] [int] $ExitCode
)

$ErrorActionPreference = 'Stop'

function ConvertFrom-ReportJson([System.Text.Json.JsonElement] $Element) {
    switch ($Element.ValueKind) {
        'Object' {
            $object = [ordered]@{}
            foreach ($property in $Element.EnumerateObject()) {
                if ($object.Contains($property.Name)) { throw 'A report contains duplicate JSON fields.' }
                $object[$property.Name] = ConvertFrom-ReportJson $property.Value
            }
            return $object
        }
        'Array' {
            $items = @(foreach ($item in $Element.EnumerateArray()) { ConvertFrom-ReportJson $item })
            return ,$items
        }
        'String' { return $Element.GetString() }
        'Number' { return $Element.GetInt64() }
        'True' { return $true }
        'False' { return $false }
        'Null' { return $null }
    }
}

function Assert-ReportFields($Object, [hashtable] $Fields, [hashtable] $Optional = @{}) {
    if ($Object -isnot [System.Collections.IDictionary] -or
        @($Object.PSBase.Keys | Where-Object { $_ -cnotin $Fields.Keys -and $_ -cnotin $Optional.Keys }).Count -gt 0) {
        throw 'The report has an unexpected object or field.'
    }
    foreach ($field in $Fields.Keys) {
        if (-not $Object.Contains($field)) { throw "The report is missing the '$field' field." }
    }
    foreach ($field in $Object.PSBase.Keys) {
        $types = $Fields[$field] ?? $Optional[$field]
        $value = $Object[$field]
        $type = if ($null -eq $value) { 'Null' } else { $value.GetType().Name }
        if ($type -notin $types) { throw "The report has an invalid '$field' field type." }
    }
}

function Get-StatusCounts([array] $Rows, [string] $Field) {
    $counts = [ordered]@{}
    foreach ($group in ($Rows | Group-Object -Property { $_[$Field] })) {
        $counts[$group.Name] = $group.Count
    }
    return $counts
}

function Assert-CatalogReport($Report) {
    if ($Report.scope -cne 'catalog' -or $Report.mode -cne 'Catalog' -or $Report.root -cne '' -or $Report.changed) {
        throw 'A catalog report requires Catalog mode, catalog scope, an empty root and no changes.'
    }
    if ($Report.status -ceq 'unverified') {
        if ([string]::IsNullOrWhiteSpace($Report.error) -or $Report.addons.Count -ne 0) {
            throw 'An unverified catalog report requires an error and an empty catalog.'
        }
        return
    }
    if ($null -ne $Report.error) { throw 'A successful catalog report cannot record an error.' }
    foreach ($row in $Report.addons) {
        Assert-ReportFields $row @{
            id = 'String'; name = 'String'; summary = 'String'; version = 'String'; scope = 'String'
            compatibility = 'OrderedDictionary'; dependencies = 'Object[]'
        }
        if ($row.scope -cnotin @('home', 'project')) { throw 'The catalog has an invalid add-on scope.' }
        Assert-ReportFields $row.compatibility @{ minimum = 'String'; maximumExclusive = 'String', 'Null' }
        foreach ($dependency in $row.dependencies) {
            Assert-ReportFields $dependency @{ id = 'String'; kind = 'String' }
            if ($dependency.kind -cnotin @('plugin', 'tool')) { throw 'The catalog has an invalid dependency kind.' }
        }
    }
}

function Get-AddonSummary($Row, [bool] $Inventory) {
    $rowFields = @{ id = 'String'; selection = 'String' }
    if ($Row.selection -ceq 'unverified') {
        Assert-ReportFields $Row ($rowFields + @{ detail = 'String' })
        return $Row
    }

    $rowFields += @{
        installedVersion = 'String', 'Null'; availableVersion = 'String', 'Null'; compatible = 'Boolean', 'Null'
    }
    if ($Row.selection -cnotin @('enabled', 'disabled', 'notConfigured', 'migrationPending')) {
        throw 'The report has an invalid add-on selection.'
    }
    if ($Inventory) {
        $rowFields.compatible = 'Boolean'
        Assert-ReportFields $Row $rowFields
        return $Row
    }

    $rowFields += @{
        name = 'String', 'Null'; summary = 'String', 'Null'
        workflowPath = 'String', 'Null'; files = 'OrderedDictionary'; binding = 'OrderedDictionary'
        entry = 'OrderedDictionary'; dependencies = 'Object[]'
    }
    Assert-ReportFields $Row $rowFields @{ legacyChoice = 'String', 'Null'; operationError = 'String'; migration = 'String' }
    foreach ($key in @('files', 'binding', 'entry')) {
        $check = $Row[$key]
        Assert-ReportFields $check @{ status = 'String'; path = 'String'; detail = 'String' }
        if ($check.status -cnotin @('verified', 'notApplicable', 'missing', 'stale', 'conflict')) {
            throw 'The report has an invalid add-on check status.'
        }
        if ($check.status -ceq 'verified' -or -not $check.detail) { $check.Remove('detail') }
        if (-not $check.path) { $check.Remove('path') }
    }
    foreach ($dependency in $Row.dependencies) {
        Assert-ReportFields $dependency @{ id = 'String'; kind = 'String'; status = 'String' }
        if ($dependency.status -cnotin @('available', 'unavailable', 'notChecked')) {
            throw 'The report has an invalid dependency observation.'
        }
    }
    if ($Row.workflowPath -and ($Row.selection -cne 'enabled' -or $Row.files.status -cne 'verified')) {
        throw 'The report has a workflow path without verified add-on files.'
    }
    $Row.Remove('name')
    $Row.Remove('summary')
    return $Row
}

try {
    $reportFile = Get-Item -LiteralPath $ReportPath
    if ($reportFile -isnot [IO.FileInfo]) { throw 'Select a saved OCMI report file.' }
    $resolvedPath = $reportFile.FullName
    $document = [System.Text.Json.JsonDocument]::Parse([IO.File]::ReadAllText($resolvedPath, [Text.UTF8Encoding]::new($false, $true)))
    try { $report = ConvertFrom-ReportJson $document.RootElement } finally { $document.Dispose() }

    $fields = @{ status = 'String'; scope = 'String'; version = 'String', 'Null'; sourceCommit = 'String', 'Null' }
    $statusCodes = @{ verified = 0; incomplete = 1; unverified = 2 }
    if ($report -isnot [System.Collections.IDictionary] -or $report.scope -cnotin @('home', 'project', 'catalog')) {
        throw 'Expected an OCMI home, project, add-on or catalog report.'
    }
    $catalog = $report.scope -ceq 'catalog' -or $report.mode -ceq 'Catalog'
    if ($catalog -or $report.Contains('addons')) {
        $fields += @{ root = 'String'; mode = 'String'; changed = 'Boolean'; addons = 'Object[]'; error = 'String', 'Null' }
        Assert-ReportFields $report $fields
    }
    if ($catalog) {
        $statusCodes = @{ catalogued = 0; unverified = 2 }
        Assert-CatalogReport $report
    } elseif ($report.Contains('addons')) {
        $inventory = $report.mode -ceq 'Inventory'
        if ($inventory) {
            $statusCodes = @{ inventoried = 0; unverified = 2 }
            if ($report.changed) { throw 'An inventory report cannot record a change.' }
        } elseif ($report.mode -cnotin @('List', 'Verify', 'Connect', 'Disconnect', 'Update', 'Migrate')) {
            throw 'The report has an unsupported add-on mode.'
        }
        $report.addons = @(foreach ($row in $report.addons) { Get-AddonSummary $row $inventory })
        if ($report.status -cne 'unverified' -and
            ($report.error -or ($report.addons | Where-Object { $_.selection -ceq 'unverified' -or $_.operationError }))) {
            throw 'The add-on report status is inconsistent with its errors.'
        }
        $report['counts'] = Get-StatusCounts $report.addons 'selection'
    } else {
        $fields.components = 'Object[]'
        if ($report.scope -ceq 'home') { $fields.home = 'String' }
        else {
            $fields += @{ project = 'String'; mode = 'String'; changed = 'Int64'; backup = 'String', 'Null' }
        }
        Assert-ReportFields $report $fields
        if ($report.scope -ceq 'project' -and ($report.mode -cnotin @('Verify', 'Update') -or $report.changed -lt 0)) {
            throw 'The report has an invalid project mode or change count.'
        }
        if ($report.components.Count -eq 0) { throw 'A home or project report requires component results.' }
        foreach ($row in $report.components) {
            Assert-ReportFields $row @{ id = 'String'; path = 'String'; status = 'String'; detail = 'String' }
            if ($row.status -cnotin @('verified', 'unverified', 'missing', 'conflict', 'stale', 'declined', 'disabled', 'notConfigured', 'migrationPending')) {
                throw 'The report has an invalid component status.'
            }
        }
        $successStatuses = @('verified')
        if ($report.scope -ceq 'home') { $successStatuses += @('declined', 'disabled', 'notConfigured') }
        if (($report.status -ceq 'verified' -and ($report.components | Where-Object { $_.status -cnotin $successStatuses })) -or
            ($report.status -cne 'unverified' -and ($report.components | Where-Object { $_.status -ceq 'unverified' }))) {
            throw 'The report status is inconsistent with its component results.'
        }
        $report['counts'] = Get-StatusCounts $report.components 'status'
        $report.components = @($report.components | Where-Object {
            $_.status -cne 'verified' -or ($report.scope -ceq 'home' -and $_.id -cin @('personal-choice', 'toolData'))
        })
    }

    if ($report.status -cnotin $statusCodes.Keys -or $statusCodes[$report.status] -ne $ExitCode) {
        throw 'The original exit code does not match the report status.'
    }
    if ($null -ne $report.version -or $null -ne $report.sourceCommit -or $ExitCode -ne 2) {
        if ($report.version -cnotmatch '\A(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\z' -or
            $report.sourceCommit -cnotmatch '\A[0-9a-f]{40}\z') {
            throw 'The report has an invalid delivery identity.'
        }
    }

    $summary = [ordered]@{ reportPath = $resolvedPath; exitCode = $ExitCode }
    foreach ($key in $report.PSBase.Keys) { $summary[$key] = $report[$key] }
    $json = $summary | ConvertTo-Json -Depth 8 -Compress
    [regex]::Replace($json, '[^\x00-\x7f]', { param($match) '\u{0:x4}' -f [int][char]$match.Value })
} catch {
    Write-Error $_.Exception.Message -ErrorAction Continue
    exit 1
}

exit 0
