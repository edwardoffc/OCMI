#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Root,
    [Parameter(Mandatory)][string]$LedgerPath,
    [ValidateSet('Preview','Apply')][string]$Mode = 'Preview',
    [string]$PlanHash,
    [switch]$AsObject
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"

function Assert-SingleStream([string]$Path) {
    $streams = @(Get-Item -LiteralPath $Path -Stream '*' -Force)
    if ($streams.Count -ne 1 -or $streams[0].Stream -ne ':$DATA') {
        throw "Unexpected file streams at $Path."
    }
}

function Assert-Count($Value) {
    if (($Value -isnot [long] -and $Value -isnot [int]) -or $Value -lt 0) {
        throw 'Expected a nonnegative integer.'
    }
}

function Assert-Label($Value) {
    if ($Value -isnot [string] -or [string]::IsNullOrWhiteSpace($Value)) {
        throw 'Expected a nonempty string.'
    }
}

$Root = Assert-OcmiPath $Root
$rootId = [Ocmi.WindowsPathInspection]::InspectTarget($Root,$true,$false)
$LedgerPath = Assert-OcmiPath $LedgerPath
if ($LedgerPath.StartsWith($Root + '\',[StringComparison]::OrdinalIgnoreCase)) {
    throw 'Keep the operation ledger outside the retirement directory.'
}
Assert-SingleStream $LedgerPath
$source = [IO.File]::ReadAllText($LedgerPath,[Text.UTF8Encoding]::new($false,$true))
$ledger = Read-OcmiJson ([Text.Encoding]::UTF8.GetBytes($source))
if ($ledger -isnot [Collections.IDictionary]) { throw 'Expected a ledger object.' }
Assert-Label $ledger.id
Assert-Label $ledger.owner
Assert-Label $ledger.measurement
if ($ledger.root -isnot [string] -or (Assert-OcmiPath $ledger.root) -cne $Root -or
    $ledger.files -isnot [array]) { throw 'Expected a ledger for this directory with a files array.' }
$ages = @{log=0; cache=0}
foreach ($kind in 'log','cache') {
    Assert-Count $ledger."$($kind)LimitBytes"
    $key = "$($kind)MinAgeSeconds"
    if ($ledger.Contains($key)) {
        Assert-Count $ledger.$key
        $ages[$kind] = $ledger.$key
    }
}
$entries = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($entry in $ledger.files) {
    Assert-OcmiFields $entry 'name kind state owner approved bytes sha256'
    Assert-Label $entry.name
    Assert-Label $entry.owner
    Assert-Count $entry.bytes
    if ($entry.name -match '[/\\]' -or $entry.kind -isnot [string] -or
        $entry.kind -cnotin 'temp','log','cache' -or $entry.state -isnot [string] -or
        $entry.state -cnotin 'finished','active','unique','shared','blocked','unknown' -or
        $entry.approved -isnot [bool] -or $entry.sha256 -isnot [string] -or
        $entry.sha256 -notmatch '\A[0-9a-f]{64}\z') { throw 'Invalid ledger entry.' }
    $null = ConvertTo-OcmiLocalPath "$Root\$($entry.name)"
    $entries.Add($entry.name,$entry)
}

# Keep eligible files exclusively open through verification and set disposition
# on the verified handle so a later name lookup cannot delete a replacement.
if (-not ('Ocmi.Retirement' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace Ocmi {
    public static class Retirement {
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern SafeFileHandle CreateFile(string path, uint access, uint share,
            IntPtr security, uint mode, uint flags, IntPtr template);
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern bool SetFileInformationByHandle(SafeFileHandle handle, int type,
            ref int disposition, int size);
        public static FileStream Open(string path) {
            // GENERIC_READ | DELETE, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT
            var handle = CreateFile(@"\\?\" + path, 0x80010000, 0, IntPtr.Zero, 3, 0x00200000, IntPtr.Zero);
            if (handle.IsInvalid) throw new Win32Exception();
            try { return new FileStream(handle, FileAccess.Read); }
            catch { handle.Dispose(); throw; }
        }
        public static void Retire(FileStream file) {
            int remove = 1;
            if (!SetFileInformationByHandle(file.SafeFileHandle, 4, ref remove, 4))
                throw new Win32Exception();
        }
    }
}
'@
}

$conditions = @{
    unknown='Confirm provenance, ownership and disposition'
    active='Confirm completion with the operator'
    shared='Obtain release from all users'
    unique='Verify a recoverable independent copy'
    blocked='Resolve the access restriction and verify the file again'
    changed='Reconcile the copy with a newly approved ledger'
    unapproved='Obtain explicit retirement approval'
    'within-limit'='Verify size exceeds the measured limit'
    'too-young'='Verify the minimum retention interval has elapsed'
}
$handles = @{}
$now = [datetime]::UtcNow
[long]$total = 0
[long]$planned = 0
[long]$retired = 0
try {
    [string[]]$paths = [IO.Directory]::GetFileSystemEntries($Root)
    [array]::Sort($paths,[StringComparer]::Ordinal)
    $files = @(foreach ($path in $paths) {
        $null = ConvertTo-OcmiLocalPath $path
        $info = [IO.FileInfo]::new($path)
        $name = $info.Name
        # Metadata access also works for files locked against content reads.
        $identity = [Ocmi.WindowsPathInspection]::InspectTarget($path,$false,$false)
        Assert-SingleStream $path
        $total += $info.Length
        $entry = $entries[$name]
        $kind = 'unknown'
        $owner = $ledger.owner
        $reason = 'unknown'
        if ($entry -and $entry.name.Equals($name,[StringComparison]::Ordinal)) {
            $kind = $entry.kind
            $owner = $entry.owner
            $reason = $entry.state
            if ($reason -eq 'finished') {
                if (!$entry.approved) { $reason = 'unapproved' }
                elseif ($entry.bytes -ne $info.Length) { $reason = 'changed' }
                elseif ($kind -ne 'temp' -and $info.Length -le $ledger."$($kind)LimitBytes") {
                    $reason = 'within-limit'
                } elseif ($kind -ne 'temp' -and ($now - $info.LastWriteTimeUtc).TotalSeconds -lt $ages[$kind]) {
                    $reason = 'too-young'
                } elseif ($info.IsReadOnly) { $reason = 'blocked' }
                else {
                    try {
                        $handles[$name] = [Ocmi.Retirement]::Open($path)
                        # Attribute-only opens can inspect an exclusively held file.
                        # Refuse a swap or new link between enumeration and opening.
                        if ([Ocmi.WindowsPathInspection]::InspectTarget($path,$false,$false) -ne $identity -or
                            $handles[$name].Length -ne $info.Length -or
                            [IO.File]::GetLastWriteTimeUtc($path) -ne $info.LastWriteTimeUtc) {
                            throw 'The file changed during inspection. Preview again.'
                        }
                        if ((Get-FileHash -InputStream $handles[$name]).Hash -ne $entry.sha256) {
                            $reason = 'changed'
                        }
                    } catch [ComponentModel.Win32Exception], [IO.IOException] { $reason = 'blocked' }
                }
            }
        }
        $action = 'hold'
        if ($reason -eq 'finished') {
            $planned += $info.Length
            $action = 'retire'
        }
        [pscustomobject][ordered]@{
            name=$name; kind=$kind; action=$action; reason=$reason; bytes=$info.Length
            identity=$identity; modifiedTicks=$info.LastWriteTimeUtc.Ticks; createdTicks=$info.CreationTimeUtc.Ticks
            owner=$owner; nextCheck='Recheck ledger, file and release condition'
            trigger='Task close or next related assignment'; releaseCondition=$conditions[$reason]
        }
    })
    $plan = [ordered]@{root=$Root; identity=$rootId; ledgerPath=$LedgerPath; ledger=$source; files=$files}
    $json = ConvertTo-Json $plan -Depth 8 -Compress
    $stream = [IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($json))
    try { $hash = (Get-FileHash -InputStream $stream).Hash } finally { $stream.Dispose() }
    if ($Mode -eq 'Apply') {
        if ($PlanHash -ne $hash) { throw 'Missing or stale preview hash. Preview again.' }
        foreach ($file in $files) {
            if ($file.action -ne 'retire') { continue }
            $handle = $handles[$file.name]
            try {
                [Ocmi.Retirement]::Retire($handle)
                $handle.Dispose()
                $file.action = 'retired'
                $retired += $file.bytes
            } catch [ComponentModel.Win32Exception] {
                $file.action = 'hold'
                $file.reason = 'blocked'
                $file.releaseCondition = $conditions.blocked
            }
        }
    }
} finally {
    foreach ($handle in $handles.Values) { $handle.Dispose() }
}
$report = [pscustomobject]@{
    id=$ledger.id; root=$Root; mode=$Mode; planHash=$hash; totalBytes=$total
    plannedBytes=$planned; retiredBytes=$retired; remainingBytes=$total-$retired; files=$files
}
if ($AsObject) { $report } else { ConvertTo-Json $report -Depth 6 }
