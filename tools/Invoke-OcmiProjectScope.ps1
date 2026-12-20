#Requires -Version 7.0
# No project scan. Explicit project pairs and a single relative file per transfer.
[CmdletBinding(DefaultParameterSetName='Preferences')]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][string]$ProjectPath,
    [Parameter(Mandatory)][string]$ProjectId,
    [Parameter(ParameterSetName='Preferences')][switch]$Preferences,
    [Parameter(Mandatory,ParameterSetName='Transfer')][string]$DestinationProject,
    [Parameter(Mandatory,ParameterSetName='Transfer')][string]$DestinationId,
    [Parameter(Mandatory,ParameterSetName='Transfer')][string]$Material,
    [Parameter(Mandatory,ParameterSetName='Transfer')][switch]$Approved
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"

function Get-SelectedRoot($Path,$Id) {
    Assert-OcmiId $Id
    $row=$device.Machine.projects | Where-Object projectId -CEQ $Id
    if (!$row -or $row.path -ine (ConvertTo-OcmiLocalPath $Path)) { throw 'Unconfirmed project.' }
    return (Get-OcmiBinding $HomePath $row.path).Layout.Project
}

function Get-MaterialPath($Project,$Relative) {
    if ($Relative -match '\A[/\\]|:|(?:\A|[/\\])(?:\.[^/\\]*|AGENTS\.md)(?:[/\\]|\z)') {
        throw 'Choose one ordinary project material.'
    }
    return Assert-OcmiPath "$Project\$Relative"
}

try {
    $device=Get-OcmiBinding $HomePath
    if (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation")) { throw 'Busy home.' }
    $src=Get-SelectedRoot $ProjectPath $ProjectId
    if ($PSCmdlet.ParameterSetName -eq 'Transfer') {
        if (!$Approved -or $ProjectId -eq $DestinationId) { throw 'Confirm a single cross-project transfer.' }
        $dest=Get-SelectedRoot $DestinationProject $DestinationId
        $from=Get-MaterialPath $src $Material
        $to=Get-MaterialPath $dest $Material
        if ([IO.Path]::GetExtension($from) -notin '.txt','.md','.csv','.xlsx','.docx','.pdf','.pptx','.png','.jpg' -or
            @(Get-Item -LiteralPath $from -Stream '*' -Force).Count -ne 1 -or (Test-Path -LiteralPath $to)) {
            throw 'Unsupported material or occupied destination.'
        }
        $inputFile=[IO.File]::OpenRead($from)
        try {
            $hash=(Get-FileHash -InputStream $inputFile).Hash
            $inputFile.Position=0
            $outputFile=[IO.File]::Open($to,'CreateNew','Write','None')
            try { $inputFile.CopyTo($outputFile); $outputFile.Flush($true) } finally { $outputFile.Dispose() }
        } finally { $inputFile.Dispose() }
        if ((Get-FileHash -LiteralPath (Assert-OcmiPath $to)).Hash -cne $hash) { throw 'Transfer verification failed.' }
        $result=@{status='copied';count=1;sourceId=$ProjectId;destinationId=$DestinationId}
    } else {
        # Deliberately narrow grammar. No free-form profile content reaches a project.
        $allowed=@{language=@('en','ru');style=@('modern','formal','neutral');detail=@('short','standard','full')}
        $values=[ordered]@{}
        foreach ($area in 'common','local') {
            $file=if ($area -eq 'common') {"$HomePath\config\preferences.json"} else {"$src\.ocmi\preferences.json"}
            $file=Assert-OcmiPath $file
            if (![IO.File]::Exists($file)) { continue }
            $record=Read-OcmiRecord $file preferences 'scope ownerId values'
            $expected=if ($area -eq 'common') { $device.Settings.homeId } else { $ProjectId }
            if ($record.scope -isnot [string] -or $record.scope -cne $area -or
                $record.ownerId -isnot [string] -or $record.ownerId -cne $expected -or
                $record.values -isnot [Collections.IDictionary]) { throw 'Incorrect preference scope.' }
            foreach ($key in $record.values.psbase.Keys) {
                if ($key -cnotin $allowed.Keys -or $record.values[$key] -isnot [string] -or
                    $record.values[$key] -cnotin $allowed[$key]) { throw 'Unsupported preference.' }
                $values[$key]=@{value=$record.values[$key];source=$area}
            }
        }
        $result=@{status='resolved';projectId=$ProjectId;preferences=$values}
    }
    ConvertTo-Json $result -Depth 5 -Compress
} catch {
    # Keep absolute paths and file contents out of a cross-project response.
    throw 'Cannot verify project identity, preferences or transfer. Review the selected scope and any partial output locally.'
}
