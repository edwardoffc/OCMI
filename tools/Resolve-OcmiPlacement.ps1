#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $HomePath,
    [string] $ProjectPath,
    [string] $Delivery,
    [string] $BackupPath,
    [string] $OperationId
)

$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false, $true)
$package = $null
$exitCode = 0
try {
    $library = Join-Path $PSScriptRoot 'OcmiDelivery.ps1'
    $stream = [IO.File]::OpenRead($library)
    try {
        if ((Get-FileHash -InputStream $stream -Algorithm SHA256).Hash -ne '42FF426F96595AC7499CE1FBF494E30071B2CA287913C4355902958E8B036BA7') {
            throw 'The placement helper differs from the expected implementation.'
        }
        . $library
    } finally { $stream.Dispose() }

    if ($Delivery) { $package = Open-OcmiDelivery $Delivery $PSCommandPath }
    $result = Resolve-OcmiBackupPlacement $HomePath $ProjectPath $Delivery $BackupPath $OperationId
} catch {
    $result = [ordered]@{ status = 'unverified'; detail = $_.Exception.Message }
    $exitCode = 2
} finally {
    if ($package) { $package.zip.Dispose() }
}
$json = $result | ConvertTo-Json -Depth 4
[regex]::Replace($json, '[^\x00-\x7f]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
exit $exitCode
