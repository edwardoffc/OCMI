#Requires -Version 7.0

. (Join-Path $PSScriptRoot 'OcmiPaths.ps1')

function Initialize-OcmiSpaceInspection {
    if (-not $IsWindows) {
        throw 'OCMI volume inspection requires Windows.'
    }
    if ('Ocmi.WindowsSpaceInspection' -as [type]) {
        return
    }

    Add-Type -ErrorAction Stop -TypeDefinition @'
using System.ComponentModel;
using System.Runtime.InteropServices;

namespace Ocmi
{
    public static class WindowsSpaceInspection
    {
        [DllImport("kernel32.dll", ExactSpelling = true, CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern bool GetDiskFreeSpaceW(string root, out uint sectorsPerCluster,
            out uint bytesPerSector, out uint freeClusters, out uint totalClusters);

        [DllImport("kernel32.dll", ExactSpelling = true, CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern bool GetDiskFreeSpaceExW(string root, out ulong availableToCaller,
            out ulong totalBytes, out ulong freeBytes);

        public static long ClusterSize(string root)
        {
            if (!GetDiskFreeSpaceW(root, out uint sectorsPerCluster, out uint bytesPerSector, out _, out _))
                throw new Win32Exception(Marshal.GetLastWin32Error());
            return checked((long)sectorsPerCluster * bytesPerSector);
        }

        public static ulong AvailableToCaller(string root)
        {
            if (!GetDiskFreeSpaceExW(root, out ulong available, out _, out _))
                throw new Win32Exception(Marshal.GetLastWin32Error());
            return available;
        }
    }
}
'@
}

function Measure-OcmiSpace {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [AllowEmptyCollection()] [object[]] $Costs,
        [Parameter(Mandatory)] [System.Collections.IDictionary] $Volumes
    )

    $totals = @{}
    foreach ($cost in $Costs) {
        $volume = $Volumes[[string] $cost.volume]
        if ($null -eq $volume -or $volume.clusterSize -le 0 -or $null -eq $volume.available -or $volume.available -lt 0) {
            throw "Disk capacity could not be determined for '$($cost.volume)'."
        }
        $phase = [string] $cost.phase
        if ([string]::IsNullOrWhiteSpace($phase) -or [string]::IsNullOrWhiteSpace($cost.category)) {
            throw 'Each disk cost requires a phase and category.'
        }
        $bytes = 0L
        if (-not [long]::TryParse([string] $cost.bytes, [ref] $bytes) -or $bytes -lt 0) {
            throw "The '$($cost.category)' disk cost in phase '$phase' requires a nonnegative integer byte count."
        }

        # Round each file before adding costs. Decimal retains integer precision across the sums.
        $cluster = [decimal] $volume.clusterSize
        $padding = ($cluster - ([decimal] $bytes % $cluster)) % $cluster
        if (-not $totals.ContainsKey($volume.volume)) {
            $totals[$volume.volume] = @{}
        }
        $phaseTotals = $totals[$volume.volume]
        $phaseTotals[$phase] = [decimal] $phaseTotals[$phase] + $bytes + $padding
    }

    $rows = foreach ($name in ($totals.Keys | Sort-Object)) {
        $volume = $Volumes[$name]
        $phaseTotals = $totals[$name]
        $persistent = [decimal] $phaseTotals['all']
        $phases = [ordered]@{}
        $peak = $persistent
        foreach ($phase in ($phaseTotals.Keys | Where-Object { $_ -ne 'all' } | Sort-Object)) {
            $phases[$phase] = $persistent + $phaseTotals[$phase]
            $peak = [Math]::Max($peak, $phases[$phase])
        }
        $remaining = [decimal] $volume.available - $peak
        $row = [pscustomobject] [ordered]@{
            volume = $name
            required = $peak
            available = $volume.available
            remaining = $remaining
            clusterSize = $volume.clusterSize
            persistent = $persistent
            phases = $phases
        }
        if ($remaining -lt 0) {
            $errorMessage = "Insufficient disk space on '$name'. Required $peak bytes, available $($volume.available) bytes."
            $exception = [IO.IOException]::new($errorMessage)
            $exception.Data['Space'] = $row
            $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new(
                $exception, 'OcmiInsufficientSpace', [System.Management.Automation.ErrorCategory]::ResourceUnavailable, $name))
        }
        $row
    }
    $rows
}

function Get-OcmiSpace {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [object[]] $Costs)

    $rootsByPath = @{}
    $resolvedCosts = @(foreach ($cost in $Costs) {
        $path = [string] $cost.path
        if (-not $rootsByPath.ContainsKey($path)) {
            $pathInfo = Get-OcmiPathInfo -Path $path
            $rootsByPath[$path] = $pathInfo.Path.Substring(0, 3)
        }
        [pscustomobject]@{
            volume = $rootsByPath[$path]
            bytes = $cost.bytes
            phase = $cost.phase
            category = $cost.category
        }
    })

    $volumes = @{}
    $volumesByDevice = @{}
    foreach ($root in ($rootsByPath.Values | Sort-Object -Unique)) {
        $device = [Ocmi.WindowsPathInspection]::DriveTarget($root.Substring(0, 2))
        if (-not $volumesByDevice.ContainsKey($device)) {
            Initialize-OcmiSpaceInspection
            $volumesByDevice[$device] = [pscustomobject]@{
                volume = $root
                clusterSize = [Ocmi.WindowsSpaceInspection]::ClusterSize($root)
                available = [Ocmi.WindowsSpaceInspection]::AvailableToCaller($root)
            }
        }
        $volumes[$root] = $volumesByDevice[$device]
    }

    Measure-OcmiSpace -Costs $resolvedCosts -Volumes $volumes
}
