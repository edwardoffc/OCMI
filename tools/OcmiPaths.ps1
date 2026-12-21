#Requires -Version 7.0

function Initialize-OcmiPathInspection {
    if (-not $IsWindows) {
        throw 'OCMI path inspection requires Windows.'
    }
    if ('Ocmi.WindowsPathInspection' -as [type]) {
        return
    }

    Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace Ocmi
{
    public static class WindowsPathInspection
    {
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern uint QueryDosDevice(string name, StringBuilder target, int length);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern uint GetLongPathName(string path, StringBuilder result, int length);

        [StructLayout(LayoutKind.Sequential)]
        private struct FileInformation
        {
            public uint Attributes;
            public System.Runtime.InteropServices.ComTypes.FILETIME CreationTime;
            public System.Runtime.InteropServices.ComTypes.FILETIME LastAccessTime;
            public System.Runtime.InteropServices.ComTypes.FILETIME LastWriteTime;
            public uint VolumeSerial, SizeHigh, SizeLow, LinkCount, IndexHigh, IndexLow;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandle(SafeFileHandle handle, out FileInformation information);

        public static string DriveTarget(string drive)
        {
            var target = new StringBuilder(1024);
            if (QueryDosDevice(drive, target, target.Capacity) == 0)
                throw new Win32Exception();
            return target.ToString().Split('\0')[0];
        }

        public static string LongPath(string path)
        {
            var result = new StringBuilder(Math.Max(512, path.Length + 5));
            string extendedPath = @"\\?\" + path;
            uint length = GetLongPathName(extendedPath, result, result.Capacity);
            if (length >= result.Capacity && length <= 32768)
            {
                result.EnsureCapacity((int)length);
                length = GetLongPathName(extendedPath, result, result.Capacity);
            }
            if (length == 0)
                throw new Win32Exception();
            if (length >= result.Capacity)
                throw new PathTooLongException(path);
            return result.ToString().Substring(4);
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern SafeFileHandle CreateFile(string name, uint access, uint share,
            IntPtr security, uint disposition, uint flags, IntPtr template);

        // OPEN_EXISTING, no following reparse points. Probe actual add or delete
        // rights without creating a test file, changing attributes or taking a lease.
        public static string InspectTarget(string path, bool directory, bool writing)
        {
            uint access = writing ? (directory ? 6u : 0x10001u) : 0x80u;
            using (var handle = CreateFile(@"\\?\" + path, access, 7, IntPtr.Zero,
                3, 0x02200000, IntPtr.Zero))
            {
                if (handle.IsInvalid || !GetFileInformationByHandle(handle, out var info))
                    throw new Win32Exception();
                if ((info.Attributes & 0x400) != 0 || ((info.Attributes & 16) != 0) != directory ||
                    (!directory && (info.LinkCount != 1 || (writing && (info.Attributes & 1) != 0))))
                    throw new IOException("Unsafe or read-only operation target: " + path);
                return $"{info.VolumeSerial:x8}-{info.IndexHigh:x8}{info.IndexLow:x8}";
            }
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool DeviceIoControl(SafeFileHandle handle, uint code,
            IntPtr input, int inputLength, byte[] output, int outputLength,
            out int returned, IntPtr overlapped);

        // Read-only tool inventory only. Caller validates every parent, collects
        // link identities first, then requests a hash on a matching regular file.
        public sealed class AuditLeaf {
            public string Identity;
            public uint Links;
            public string JunctionTarget;
            public string Hash;
        }

        public static AuditLeaf InspectAuditLeaf(string path, string expectedId, uint expectedLinks)
        {
            bool hashing = expectedLinks != 0;
            using (var handle = CreateFile(@"\\?\" + path, hashing ? 0x80000000u : 0x80u,
                1, IntPtr.Zero, 3, 0x02200000, IntPtr.Zero))
            {
                if (handle.IsInvalid || !GetFileInformationByHandle(handle, out var info))
                    throw new Win32Exception();
                var leaf = new AuditLeaf {
                    Identity = $"{info.VolumeSerial:x8}-{info.IndexHigh:x8}{info.IndexLow:x8}",
                    Links = info.LinkCount
                };
                if (info.LinkCount == 0 || (info.IndexHigh == 0 && info.IndexLow == 0) ||
                    (info.Attributes & 64) != 0)
                    throw new IOException("Unknown audit leaf: " + path);
                if ((info.Attributes & 0x410) != 0)
                {
                    // FSCTL_GET_REPARSE_POINT. Read the mount point's actual
                    // substitute name, never the optional display name.
                    var data = new byte[16384];
                    if (hashing || (info.Attributes & 0x410) != 0x410 ||
                        !DeviceIoControl(handle, 0x900a8, IntPtr.Zero, 0, data,
                            data.Length, out int size, IntPtr.Zero) ||
                        size < 16 || BitConverter.ToUInt32(data, 0) != 0xa0000003)
                        throw new IOException("Unsupported audit reparse point: " + path);
                    int offset = 16 + BitConverter.ToUInt16(data, 8);
                    int length = BitConverter.ToUInt16(data, 10);
                    if ((offset | length) % 2 != 0 || offset + length > size)
                        throw new IOException("Invalid audit junction: " + path);
                    leaf.JunctionTarget = new UnicodeEncoding(false, false, true)
                        .GetString(data, offset, length);
                }
                else if (hashing)
                {
                    if (expectedId != leaf.Identity || expectedLinks != leaf.Links)
                        throw new IOException("Changed file during audit: " + path);
                    using (var stream = new FileStream(handle, FileAccess.Read))
                    using (var sha = System.Security.Cryptography.SHA256.Create())
                        leaf.Hash = BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "");
                }
                return leaf;
            }
        }

        public static uint LinkCount(string path)
        {
            using (var stream = File.Open(path, FileMode.Open, FileAccess.Read,
                FileShare.ReadWrite | FileShare.Delete))
            {
                if (!GetFileInformationByHandle(stream.SafeFileHandle, out var information))
                    throw new Win32Exception();
                return information.LinkCount;
            }
        }
    }
}
'@
}

function ConvertTo-OcmiLocalPath {
    param([string] $Path)

    $pathText = $Path.Replace('/', '\')
    if ($pathText -notmatch '\A[A-Za-z]:\\[^\\]+(?:\\[^\\]+)*\\?\z') {
        throw "A fully qualified local path below a drive root is required: '$Path'."
    }
    $segments = $pathText.Substring(3).TrimEnd('\').Split('\')
    foreach ($segment in $segments) {
        if ($segment -match '[<>:"|?*\x00-\x1f]|[. ]\z|~[0-9]+(?:\.|\z)' -or
            $segment -match '\A(?:CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|COM[0-9¹²³]|LPT[0-9¹²³]) *(?:\.|\z)') {
            throw "Invalid or ambiguous path segment in '$Path': '$segment'."
        }
    }
    $fullPath = $pathText.Substring(0, 1).ToUpperInvariant() + $pathText.Substring(1).TrimEnd('\')
    $null = $fullPath.Normalize()
    return $fullPath
}

function Get-OcmiPathInfo {
    param([string] $Path)

    $fullPath = ConvertTo-OcmiLocalPath $Path
    $segments = $fullPath.Substring(3).Split('\')
    Initialize-OcmiPathInspection

    $root = $fullPath.Substring(0, 3)
    $driveTarget = [Ocmi.WindowsPathInspection]::DriveTarget($root.Substring(0, 2))
    $drive = [IO.DriveInfo]::new($root)
    if (-not $driveTarget.StartsWith('\Device\', [StringComparison]::OrdinalIgnoreCase) -or
        $drive.DriveType -in 'Network', 'Unknown', 'NoRootDirectory' -or -not $drive.IsReady) {
        throw "The local drive is unavailable or redirected: '$root'."
    }

    $current = $root
    $isFile = $false
    foreach ($segment in $segments) {
        if ($isFile) {
            throw "A directory is required at '$current'."
        }
        $current = [IO.Path]::Combine($current, $segment)
        try {
            $attributes = [IO.File]::GetAttributes($current)
        } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
            # The remainder is below the first absent component.
            break
        }
        if ($attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Device)) {
            throw "A path component is redirected or a device: '$current'."
        }
        $longPath = [Ocmi.WindowsPathInspection]::LongPath($current)
        if (-not $longPath.Equals($current, [StringComparison]::OrdinalIgnoreCase)) {
            throw "A path component uses an alias: '$current'."
        }
        $isFile = -not ($attributes -band [IO.FileAttributes]::Directory)
    }
    if ($isFile -and [Ocmi.WindowsPathInspection]::LinkCount($fullPath) -ne 1) {
        throw "A path names a file with multiple or unverified hard links: '$fullPath'."
    }

    # Preserve the spelling supplied for Unicode names. Compare normalized paths by volume.
    [pscustomobject]@{
        Path = $fullPath
        Identity = $driveTarget + $fullPath.Substring(2).Normalize()
        IsFile = $isFile
    }
}

function Assert-OcmiPath {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Path)

    (Get-OcmiPathInfo $Path).Path
}

function Resolve-OcmiLayout {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $HomePath,
        [switch] $Personal,
        [string] $StorePath,
        [string] $ToolDataPath,
        [string] $BackupRoot,
        [string] $ProjectPath,
        [string] $SourcePath
    )

    if ($StorePath -and -not $Personal) {
        throw 'A store path requires the personal layout to be enabled.'
    }
    $homeInfo = Get-OcmiPathInfo $HomePath
    if ($homeInfo.IsFile) {
        throw "A directory is required for Home: '$($homeInfo.Path)'."
    }
    $defaultStore = [IO.Path]::Combine($homeInfo.Path, '00_OCMI Sync')
    if ($Personal -and -not $StorePath) {
        $StorePath = $defaultStore
    }
    $paths = [ordered]@{
        Home = $homeInfo.Path
        Base = [IO.Path]::Combine($homeInfo.Path, 'base')
        Config = [IO.Path]::Combine($homeInfo.Path, 'config')
        Addons = [IO.Path]::Combine($homeInfo.Path, 'addons')
        Store = $StorePath
        ToolData = $ToolDataPath
        Backup = $BackupRoot
        Project = $ProjectPath
        Source = $SourcePath
    }
    $layout = [ordered]@{}
    $roots = [ordered]@{}
    foreach ($name in $paths.Keys) {
        if (-not $paths[$name]) {
            $layout[$name] = $null
            continue
        }
        $info = if ($name -eq 'Home') { $homeInfo } else { Get-OcmiPathInfo $paths[$name] }
        if ($name -ne 'Source' -and $info.IsFile) {
            throw "A directory is required for ${name}: '$($info.Path)'."
        }
        $layout[$name] = $info.Path
        $underHome = $name -in 'Base', 'Config', 'Addons' -or
            ($name -eq 'Store' -and ($info.Path.Equals($defaultStore, [StringComparison]::OrdinalIgnoreCase) -or
                ($info.Path.Equals("$($homeInfo.Path)\OCMI Sync", 'OrdinalIgnoreCase') -and
                 [IO.File]::Exists((Assert-OcmiPath "$($homeInfo.Path)\config\home.json")))))
        foreach ($other in $roots.Keys) {
            if ($underHome -and $other -eq 'Home') {
                continue
            }
            $otherPath = $roots[$other]
            if ($info.Identity.Equals($otherPath, [StringComparison]::OrdinalIgnoreCase) -or
                $info.Identity.StartsWith($otherPath + '\', [StringComparison]::OrdinalIgnoreCase) -or
                $otherPath.StartsWith($info.Identity + '\', [StringComparison]::OrdinalIgnoreCase)) {
                throw "The $name path overlaps the $other path: '$($info.Path)'."
            }
        }
        $roots[$name] = $info.Identity
    }
    $layout.Remove('Source')
    [pscustomobject] $layout
}
