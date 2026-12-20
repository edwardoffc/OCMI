#Requires -Version 7.0
# Dot-source OcmiPaths.ps1 first. Snapshot quiescent directories on either side
# of a controlled run. Only persistent changes within the audit roots are visible.

function Test-OcmiToolPath {
    param([string] $Path, [string] $Root)
    $Path.Equals($Root, [StringComparison]::OrdinalIgnoreCase) -or
        $Path.StartsWith($Root + '\', [StringComparison]::OrdinalIgnoreCase)
}

function Get-OcmiToolSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string[]] $AuditRoots,
        [Parameter(Mandatory)] [object[]] $Placements,
        [string] $AuditOwner = 'Caller',
        [hashtable] $PnpmPair
    )
    $ErrorActionPreference = 'Stop'
    if ([string]::IsNullOrWhiteSpace($AuditOwner)) { throw 'Audit owner required.' }
    $roots = [ordered]@{}
    foreach ($root in $AuditRoots) {
        $info = Get-OcmiPathInfo $root
        if (-not [IO.Directory]::Exists($info.Path)) { throw "Missing audit directory: $root" }
        foreach ($other in $roots.Values) {
            if ((Test-OcmiToolPath $info.Identity $other) -or (Test-OcmiToolPath $other $info.Identity)) {
                throw "Overlapping audit roots: $root"
            }
        }
        $roots[$info.Path] = $info.Identity
    }

    $issues = [Collections.Generic.List[string]]::new()
    $settings = @{}
    $destinations = @{}
    foreach ($item in $Placements) {
        $name = [string] $item.Name
        $owner = [string] $item.Owner
        $mode = [string] $item.Mode
        if ([string]::IsNullOrWhiteSpace($name) -or [string]::IsNullOrWhiteSpace($owner) -or
            $settings.ContainsKey($name) -or $mode -notin 'Binding','Default','Override','Unsupported') {
            throw "Invalid or duplicate placement: $name"
        }
        $configured = ConvertTo-OcmiLocalPath $item.Configured
        $effective = ConvertTo-OcmiLocalPath $item.Effective
        $allowChild = $false
        if ($item.PSObject.Properties['AllowChild'] -or
            ($item -is [Collections.IDictionary] -and $item.Contains('AllowChild'))) {
            $allowChild = $item.AllowChild
        }
        if ($allowChild -isnot [bool]) { throw "AllowChild must be boolean: $name" }
        $settings[$name] = [pscustomobject]@{
            Name = $name; Owner = $owner; Mode = $mode; Configured = $configured
            Effective = $effective; AllowChild = $allowChild
        }
        # Scope check before inspecting any tool-reported path.
        $inside = $true
        foreach ($path in $configured, $effective) {
            if (-not ($roots.Keys | Where-Object { Test-OcmiToolPath $path $_ })) {
                $issues.Add("$name outside audit roots: $path")
                $inside = $false
            } elseif ((Get-OcmiPathInfo $path).IsFile) {
                throw "Directory required for $name at $path"
            }
        }
        if ($mode -eq 'Unsupported') {
            $issues.Add("$name unsupported setting: $configured")
        } elseif (-not ($effective.Equals($configured, [StringComparison]::OrdinalIgnoreCase) -or
            ($allowChild -and (Test-OcmiToolPath $effective $configured)))) {
            $issues.Add("$name expected '$configured', observed '$effective'")
        } elseif ($inside) {
            if ($destinations.ContainsKey($effective)) { throw "Duplicate destination: $effective" }
            $destinations[$effective] = $settings[$name]
        }
    }

    $pair = $null
    $groups = @{}
    if ($PnpmPair) {
        $project = ConvertTo-OcmiLocalPath $PnpmPair.Project
        $store = ConvertTo-OcmiLocalPath $PnpmPair.Store
        if ($issues.Count -or !$destinations.ContainsKey($project) -or !$destinations.ContainsKey($store) -or
            (Test-OcmiToolPath $project $store) -or (Test-OcmiToolPath $store $project) -or
            $store -cnotmatch '\\v[1-9][0-9]*\z' -or ![IO.Directory]::Exists($project)) {
            throw 'Separate approved pnpm project and versioned store placements required.'
        }
        foreach ($pin in $project,$store) {
            if ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($pin)).DriveFormat -ne 'NTFS' -or
                !$destinations[$pin].Effective.Equals($pin,[StringComparison]::Ordinal)) {
                throw "Exact NTFS placement required for pnpm audit: $pin"
            }
        }
        $pair = [ordered]@{Project=$project;Store=$store}
    }

    # A more specific destination takes precedence over an enclosing one.
    $paths = @($destinations.Keys | Sort-Object Length -Descending)
    $entries = [Collections.Generic.List[object]]::new()
    [long] $total = 0
    $pending = [Collections.Generic.Stack[string]]::new()
    foreach ($root in $roots.Keys) { $pending.Push($root) }
    while ($pending.Count) {
        foreach ($child in ([IO.DirectoryInfo]::new($pending.Pop())).EnumerateFileSystemInfos()) {
            $path = ConvertTo-OcmiLocalPath $child.FullName
            $placement = $null
            foreach ($destination in $paths) {
                if (Test-OcmiToolPath $path $destination) {
                    $placement = $destinations[$destination]
                    break
                }
            }
            $directory = $child -is [IO.DirectoryInfo]
            $leaf = $null
            $redirect = $child.Attributes -band [IO.FileAttributes]::ReparsePoint
            if ($pair -and $redirect) {
                if (!$directory -or !$placement -or $placement.Effective -ne $store -or
                    !$child.Parent.FullName.Equals("$store\projects",[StringComparison]::Ordinal) -or
                    $child.Name -cnotmatch '\A[0-9a-f]{32}\z') {
                    throw "Unexpected pnpm redirection: $path"
                }
                $null = Assert-OcmiPath $child.Parent.FullName
                $leaf = [Ocmi.WindowsPathInspection]::InspectAuditLeaf($path,'',0)
                if (!$leaf.JunctionTarget -or !$leaf.JunctionTarget.Equals("\??\$project",[StringComparison]::Ordinal)) {
                    throw "Unapproved pnpm junction target: $path"
                }
            } elseif ($pair -and !$directory -and $placement -and $placement.Effective -in $project,$store) {
                if (!$path.StartsWith($placement.Effective + '\',[StringComparison]::Ordinal)) {
                    throw "Ambiguous pnpm placement: $path"
                }
                $null = Assert-OcmiPath $child.DirectoryName
                if ([Ocmi.WindowsPathInspection]::LongPath($path) -ne $path) { throw "Alias in pnpm audit: $path" }
                $leaf = [Ocmi.WindowsPathInspection]::InspectAuditLeaf($path,'',0)
                if ($leaf.JunctionTarget) { throw "Changed pnpm audit leaf: $path" }
            } else {
                $null = Assert-OcmiPath $path
            }
            $bytes = 0
            $hash = $null
            if ($directory) {
                if (!$leaf) { $pending.Push($path) }
            } else {
                $bytes = $child.Length
                if (!$leaf) { $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }
                $total += $bytes
            }
            $entry = [pscustomobject]@{
                Path = $path; IsDirectory = $directory; Bytes = $bytes; Hash = $hash
                WriteTicks = $directory ? 0 : $child.LastWriteTimeUtc.Ticks
                Name = $placement ? $placement.Name : $null
                Owner = $placement ? $placement.Owner : $AuditOwner
                LinkIdentity = if ($leaf -and ($directory -or $leaf.Links -gt 1)) { $leaf.Identity }
                LinkCount = if ($leaf -and !$directory) { $leaf.Links }
                JunctionTarget = if ($leaf -and $directory) { $project }
            }
            $entries.Add($entry)
            if ($leaf -and !$directory) {
                $key = $path.Substring(0,2) + $leaf.Identity
                if (!$groups.ContainsKey($key)) { $groups[$key] = [Collections.Generic.List[object]]::new() }
                $groups[$key].Add($entry)
            }
        }
    }
    # Only entries enumerated directly below validated directories count.
    # A missing name (including an external hard link) blocks all paired reads.
    foreach ($group in $groups.Values) {
        if (@($group | Where-Object LinkCount -NE $group.Count).Count -or
            ($group.Count -gt 1 -and !($group | Where-Object { Test-OcmiToolPath $_.Path "$project\node_modules" }))) {
            throw "Unaccounted or unrelated pnpm hard links: $($group[0].Path)"
        }
    }
    foreach ($key in $groups.Keys) {
        foreach ($entry in $groups[$key]) {
            $null = Assert-OcmiPath ([IO.Path]::GetDirectoryName($entry.Path))
            $entry.Hash = [Ocmi.WindowsPathInspection]::InspectAuditLeaf(
                $entry.Path,$key.Substring(2),$entry.LinkCount).Hash
        }
    }
    [pscustomobject]@{
        PnpmPair = $pair
        AuditRoots = @($roots.Keys | Sort-Object); AuditOwner = $AuditOwner
        Placements = @($settings.Values | Sort-Object Name)
        Entries = $entries.ToArray(); Bytes = $total; Issues = $issues.ToArray()
    }
}

function Compare-OcmiToolSnapshot {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Before, [Parameter(Mandatory)] $After)
    $ErrorActionPreference = 'Stop'
    if (-not $Before.AuditRoots.Count -or -not $Before.Placements.Count -or -not $After.Placements.Count -or
        ($Before.AuditRoots -join '|') -cne ($After.AuditRoots -join '|') -or $Before.AuditOwner -cne $After.AuditOwner) {
        throw 'Tool snapshots require matching audit scopes and declared placements.'
    }
    $issues = @($Before.Issues) + @($After.Issues)
    if ((ConvertTo-Json -InputObject $Before.PnpmPair -Compress) -cne
        (ConvertTo-Json -InputObject $After.PnpmPair -Compress)) {
        $issues += 'Approved pnpm pair changed during the run.'
    }
    if ((ConvertTo-Json -InputObject $Before.Placements -Compress) -cne
        (ConvertTo-Json -InputObject $After.Placements -Compress)) {
        $issues += 'Tool placement settings changed during the run.'
    }
    $old = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $new = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    foreach ($entry in $Before.Entries) { $old.Add($entry.Path, $entry) }
    foreach ($entry in $After.Entries) { $new.Add($entry.Path, $entry) }
    $changes = @(foreach ($path in [Linq.Enumerable]::Union($old.Keys, $new.Keys)) {
        $a = $old[$path]
        $b = $new[$path]
        if ($a -and $b -and $a.Hash -eq $b.Hash -and $a.WriteTicks -eq $b.WriteTicks -and
            $a.LinkIdentity -ceq $b.LinkIdentity -and $a.LinkCount -eq $b.LinkCount -and
            $a.JunctionTarget -ceq $b.JunctionTarget -and $a.IsDirectory -eq $b.IsDirectory) { continue }
        $entry = $b ?? $a
        [pscustomobject]@{
            Path = $path; Name = $entry.Name; Owner = $entry.Owner
            Action = !$a ? 'Created' : (!$b ? 'Deleted' : 'Modified')
            BeforeBytes = $a ? $a.Bytes : 0
            AfterBytes = $b ? $b.Bytes : 0
        }
    })
    $unexpected = @($changes | Where-Object { -not $_.Name })
    [pscustomobject]@{
        Passed = -not ($unexpected.Count -or $issues.Count)
        Changes = $changes; Unexpected = $unexpected; Issues = $issues
    }
}

# Use an approved executable, workspace and complete child environment.
# pnpm itself may initialize directories during this probe.
function Get-OcmiPnpmStorePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Executable,
        [string] $ScriptPath,
        [Parameter(Mandatory)] [string] $WorkingDirectory,
        [Parameter(Mandatory)] [hashtable] $Environment
    )
    $ErrorActionPreference = 'Stop'
    $start = [Diagnostics.ProcessStartInfo]::new((Assert-OcmiPath $Executable))
    $start.WorkingDirectory = Assert-OcmiPath $WorkingDirectory
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.Environment.Clear()
    foreach ($key in $Environment.Keys) { $start.Environment.Add($key, $Environment[$key]) }
    if ($ScriptPath) { $start.ArgumentList.Add((Assert-OcmiPath $ScriptPath)) }
    $start.ArgumentList.Add('store')
    $start.ArgumentList.Add('path')
    $process = [Diagnostics.Process]::Start($start)
    try {
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(30000)) {
            $process.Kill($true)
            $process.WaitForExit()
            throw 'pnpm store path timed out.'
        }
        if ($process.ExitCode -ne 0) { throw "pnpm store path failed with exit code $($process.ExitCode)." }
        ConvertTo-OcmiLocalPath ($stdout.GetAwaiter().GetResult().TrimEnd([char[]]@(13,10)))
    } finally {
        $process.Dispose()
    }
}
