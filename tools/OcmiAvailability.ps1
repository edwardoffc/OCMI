#Requires -Version 7.0

function Assert-OcmiLocalContent {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Root)

    $Root = ConvertTo-OcmiLocalPath $Root
    # RecallOnOpen, Unpinned and RecallOnDataAccess are missing from some runtimes.
    $unsafe = 0x40000 -bor 0x100000 -bor 0x400000 -bor
        [IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline -bor
        [IO.FileAttributes]::Device -bor [IO.FileAttributes]::Temporary

    # Check each ancestor before looking through it, including the selected root.
    $current = $Root.Substring(0, 3)
    foreach ($part in $Root.Substring(3).Split('\')) {
        $current = [IO.Path]::Combine($current, $part)
        $flags = [IO.File]::GetAttributes($current)
        if (($flags -band $unsafe) -or -not ($flags -band [IO.FileAttributes]::Directory)) {
            throw "A fully local directory is required at '$current'."
        }
        $null = Assert-OcmiPath $current
    }

    $pending = [Collections.Generic.Stack[string]]::new()
    $pending.Push($Root)
    while ($pending.Count) {
        $directory = $pending.Pop()
        if ([IO.File]::GetAttributes($directory) -band $unsafe) {
            throw "Sync directory became unavailable at '$directory'."
        }
        $null = Assert-OcmiPath $directory
        foreach ($path in [IO.Directory]::EnumerateFileSystemEntries($directory)) {
            $flags = [IO.File]::GetAttributes($path)
            if ($flags -band $unsafe) {
                throw "Unavailable, redirected or temporary sync entry '$path'."
            }
            $name = [IO.Path]::GetFileName($path)
            if ($name -match '^~|^\.~|~$|(?:^|\.)(?:tmp|temp|partial|part|crdownload|download|filepart|lock|lck|icloud)(?:\.|$)' -or
                $name -match '(?:^|[^\p{L}])(?:conflict(?:ed|ing)?|конфликт\p{L}*)(?:[^\p{L}]|$)') {
                throw "Resolve the incomplete transfer, lock or conflict at '$path' before continuing."
            }
            $null = Assert-OcmiPath $path
            if ($flags -band [IO.FileAttributes]::Directory) {
                $pending.Push($path)
            }
        }
    }
}
