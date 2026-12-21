#Requires -Version 7.0
# Convert a reviewed original 0.2.0 folder. Never modify or bind either input.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][string]$SourcePath,
    [string]$Destination,
    [ValidateSet('Preview','Convert')][string]$Mode='Preview',
    [string]$ApprovedHash,[switch]$Reviewed
)
$ErrorActionPreference='Stop'
foreach ($lib in 'OcmiPaths','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiPortable','OcmiHandoff') {
    . "$PSScriptRoot/$lib.ps1"
}
function Convert-SectionPath([string]$Name) {
    $parts=$Name.Split('/')
    if ($map.ContainsKey($parts[0])) {
        if ($parts[0] -cnotin $oldSections.Values) { throw 'Section case mismatch.' }
        $parts[0]=$map[$parts[0]]
        if ($parts[0] -ceq $sections.archive -and $parts.Length -gt 1 -and $parts[1] -cin $oldSections.Values) {
            $parts[1]=$map[$parts[1]]
        }
    } elseif ($parts[0] -in $sections.Values) { throw 'A custom path occupies a new section. Resolve before conversion.' }
    return $parts -join '/'
}
function Get-SourceDigest($Tree) {
    Get-OcmiTransferHash @($binding.Settings.homeId,$source,$target,$Tree.folders,@($Tree.files.psbase.Values))
}
$HomePath=Assert-OcmiPath $HomePath
$key=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
$token=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$token")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy home.' }
    $binding=Get-OcmiBinding $HomePath
    if ($binding.Machine.store) { throw 'Use a revised home without a personal binding.' }
    if (!$Destination) { $Destination="$HomePath\00_OCMI Sync" }
    $source=Resolve-OcmiTransferPath $binding $SourcePath
    $target=Resolve-OcmiTransferPath $binding $Destination
    if ((Test-Path -LiteralPath $target) -or ($target.Normalize()+'\').StartsWith($source.Normalize()+'\','OrdinalIgnoreCase') -or
        ![IO.Directory]::Exists([IO.Path]::GetDirectoryName($target))) { throw 'Choose a vacant, separate path under an existing local folder.' }
    $tree=Get-OcmiFolderTree $source
    $record=Read-OcmiStore $source $null -Original
    $split=Split-OcmiFolderTree $record $tree
    foreach ($entry in $record.items) {
        $rows=$split.items[$entry.id]
        foreach ($f in $entry.files) {
            $row=$tree.files["$($entry.path)/$($f.path)"]
            if (!$row -or $row.bytes -ne $f.bytes -or $row.sha256 -cne $f.sha256) { throw 'Changed original item. Review and refresh it in its own home first.' }
        }
        $entry.files=$rows.ToArray()
    }
    Assert-OcmiRoles $source $binding $record @($tree.files.psbase.Values) -Original
    $oldSections=$record.sections
    $sections=Get-OcmiSections $record.language
    $map=[ordered]@{}
    foreach ($name in $oldSections.Keys) { $map[$oldSections[$name]]=$sections[$name] }
    $map=@{}+$map
    $planned=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $paths=[Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($name in @($tree.folders)+@($tree.files.psbase.Keys)) {
        $to=Convert-SectionPath $name
        if (!$planned.Add($to.Normalize()) -or ($to -in $sections.Values -and $tree.files.ContainsKey($name))) {
            throw 'Conversion path collision. Retain both originals.'
        }
        $paths.Add($name,$to)
    }
    $hash=Get-SourceDigest $tree
    $result=[ordered]@{status='preview';storeId=$record.storeId;revision=$record.revision;language=$record.language
        hash=$hash;sections=$map;destination=$target;files=$tree.files.psbase.Count;folders=$tree.folders.Count
        review='All files, including private files, will be copied locally. Check relative links across renamed sections. No user text changes.'}
    if ($Mode -eq 'Convert') {
        if (!$Reviewed -or $ApprovedHash -cne $hash) { throw 'Review and approve this complete local copy.' }
        $stage=Assert-OcmiPath "$target.stage-$([guid]::NewGuid())"
        if (Test-Path -LiteralPath $stage) { throw 'Stage occupied.' }
        foreach ($dir in @('.ocmi')+@($sections.Values)+@($tree.folders | ForEach-Object { $paths[$_] })) {
            $null=[IO.Directory]::CreateDirectory((Assert-OcmiPath "$stage\$dir"))
        }
        $type=if ($record.language -ceq $binding.Settings.language) {'store'} else {'other'}
        foreach ($name in $tree.files.psbase.Keys) {
            if ($name -ceq '.ocmi/store.json') { continue }
            $inputPath=if ($name -cin 'AGENTS.md','README.md') { "$HomePath\base\templates\$type\$name" } else { "$source\$name" }
            $outputPath=Assert-OcmiPath "$stage\$($paths[$name])"
            [IO.File]::Copy((Assert-OcmiPath $inputPath),$outputPath,$false)
        }
        foreach ($entry in $record.items) { $entry.path=$paths[$entry.path] }
        $record.sections=$sections
        $record.schemaVersion=2
        $copy=Get-OcmiFolderTree $stage -Item
        foreach ($f in $tree.files.psbase.Values) {
            if ($f.path -cin 'AGENTS.md','README.md','.ocmi/store.json') { continue }
            if ($copy.files[$paths[$f.path]].sha256 -cne $f.sha256) { throw 'Copy differs.' }
        }
        $expectedDirs=@($sections.Values)+@($tree.folders | ForEach-Object { $paths[$_] })
        if ($copy.files.psbase.Count -ne $tree.files.psbase.Count-1 -or
            $copy.folders.Count -ne 1+@($expectedDirs | Sort-Object -Unique -CaseSensitive).Count) { throw 'Changed stage.' }
        $record.folders=@($copy.folders | Where-Object { $_ -cne '.ocmi' })
        $record.loose=(Split-OcmiFolderTree $record $copy).loose
        Assert-OcmiStore $record
        Write-OcmiRecord "$stage\.ocmi\store.json" $record -Create
        $check=Get-OcmiSnapshot $stage $binding $record.storeId
        if ((Get-SourceDigest (Get-OcmiFolderTree $source)) -cne $hash) { throw 'Original changed. Keep both for review.' }
        [IO.Directory]::Move($stage,(Assert-OcmiPath $target))
        $result.status='converted'
        $result.snapshot=$check.hash
    }
    $result | ConvertTo-Json -Depth 6 -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
