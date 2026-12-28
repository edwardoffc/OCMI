#Requires -Version 7.0
# Run only from the independently authenticated target delivery.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Delivery,
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][string]$RecoveryPath,
    [ValidateSet('Preview','Apply','Resume','Rollback')][string]$Mode='Preview',
    [string]$PlanHash,
    [ValidateRange(0,10000)][int]$StopAfter=0
)
$ErrorActionPreference='Stop'
$utf=[Text.UTF8Encoding]::new($false,$true)
$encoding=$utf
$lf=[string][char]10
. "$PSScriptRoot/OcmiDelivery.ps1"
$kit=Open-OcmiDelivery $Delivery $PSCommandPath
try {
    $entries=$kit.entries
    $modules='OcmiPaths','OcmiBinding','OcmiStore','OcmiFactPolicy','OcmiPortable','OcmiHandoff','OcmiAddonManifest','OcmiLibrary'
    foreach ($name in @($modules | ForEach-Object { "$_.ps1" })+@('OcmiFolder.ps1','Invoke-OcmiBase.ps1','Invoke-OcmiConvertStore.ps1','OcmiOrigins.json')) {
        $stream=(Get-ArchiveEntry "tools/$name").Open()
        try {
            if ((Get-FileDigest "$PSScriptRoot\$name") -ine (Get-StreamHash $stream)) { throw 'Mismatched update tool.' }
        } finally { $stream.Dispose() }
    }
    foreach ($module in $modules) { . "$PSScriptRoot/$module.ps1" }
    $origins=Read-OcmiJson ([IO.File]::ReadAllBytes("$PSScriptRoot\OcmiOrigins.json"))
    $target=[ordered]@{}
    foreach ($k in 'version','tag','sourceCommit','sha256') { $target[$k]=$kit.release.$k }
} finally { $kit.zip.Dispose() }

function Get-UpdateHash([byte[]]$Bytes) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant()
}
function Get-UpdateDigest($Path) {
    $file=Assert-OcmiPath $Path
    if ([IO.Directory]::Exists($file)) { throw 'Unexpected directory.' }
    if ([IO.File]::Exists($file)) {
        $null=[Ocmi.WindowsPathInspection]::InspectTarget($file,$false,$false)
        return (Get-FileDigest $file).ToLowerInvariant()
    }
}
function Get-BaseInventory($Root) {
    $files=[ordered]@{}
    $dirs=[Collections.Generic.Stack[string]]::new()
    $dirs.Push((Assert-OcmiPath "$Root\base"))
    while ($dirs.Count) {
        foreach ($child in [IO.Directory]::EnumerateFileSystemEntries($dirs.Pop())) {
            $path=Assert-OcmiPath $child
            if ([IO.Directory]::Exists($path)) { $dirs.Push($path); continue }
            $name=[IO.Path]::GetRelativePath("$Root\base",$path).Replace('\','/')
            $files.Add($name,(Get-UpdateDigest $path))
        }
    }
    [string[]]$names=@($files.Keys)
    [array]::Sort($names,[StringComparer]::Ordinal)
    $rows=foreach ($name in $names) { "$($files[$name])  $name$lf" }
    @{files=$files;hash=Get-UpdateHash $utf.GetBytes(($rows -join ''))}
}
function Get-StoreDigest($Path) {
    $tree=Get-OcmiFolderTree (Assert-OcmiPath $Path)
    Get-OcmiTransferHash @($tree.folders,@($tree.files.psbase.Values))
}
function Assert-Separate($Left,$Right) {
    if (!$Right) { return }
    $a=$Left.Normalize()+'\'
    $b=$Right.Normalize()+'\'
    if ($a.StartsWith($b,'OrdinalIgnoreCase') -or $b.StartsWith($a,'OrdinalIgnoreCase')) { throw 'Overlapping update paths.' }
}
function Get-UpdateEntry($Path,$Template) {
    $value=$utf.GetString([IO.File]::ReadAllBytes((Assert-OcmiPath $Path)))
    $prefix=$Template.TrimEnd()
    if ($value -cne $prefix -and !$value.StartsWith($prefix+$lf,'Ordinal') -and
        !$value.StartsWith($prefix+[char]13+$lf,'Ordinal')) { throw 'Edited managed instructions. Preserve local rules below the managed block.' }
    $value.Substring($prefix.Length)
}
function Assert-Packages($Binding) {
    $script:registered=@{}
    $index=Read-OcmiRecord "$HomePath\addons\index.json" library 'homeId entries'
    Assert-OcmiLibraryIndex $index $Binding.Settings.homeId
    foreach ($item in $index.entries) {
        foreach ($g in $item.generations) {
            $receipt="$HomePath\addons\$($item.id)\$($g.generation)\installed.json"
            if ((Get-UpdateDigest $receipt) -cne $g.recordHash) { throw 'Changed add-on receipt.' }
            $pkg=Test-OcmiGeneration "$HomePath\addons" $item.id $g.generation $g.language
            $text=[IO.File]::ReadAllText("$HomePath\addons\$($item.id)\$($g.generation)\addon.json",$utf)
            $manifest=Read-OcmiAddonManifest -id $item.id -installedText $text
            $version=[version]$target.version
            if ($pkg.version -cne $g.version -or $manifest.summary -cne $g.summary -or
                $manifest.scope -cne 'project' -or $manifest.checks.Count -or
                'SKILL.md' -cnotin @($manifest.files | ForEach-Object target) -or
                $version -lt [version]$manifest.compatibility.minimum -or
                ($manifest.compatibility.maximumExclusive -and $version -ge [version]$manifest.compatibility.maximumExclusive)) {
                throw 'Incompatible add-on or invalid index metadata.'
            }
            $script:registered["$($item.id)/$($g.generation)"]=$g.language
        }
    }
}
function Get-ProjectEntry($Path,$Record,$Language) {
    $pointer=if ($Record.plan -is [string]) { '[STATE](.ocmi/memory/STATE.md) · [PLAN](.ocmi/memory/PLAN.md)' }
        elseif ($Language -ceq 'ru') { 'Сверьте ID общей очереди с привязкой выбранного дома. Откройте STATE.md и PLAN.md этой очереди. Без привязки не возобновляйте работу.' }
        else { 'Resolve the shared queue ID through the selected home. Open its STATE.md and PLAN.md. Do not resume without that binding.' }
    $template=[IO.File]::ReadAllText("$HomePath\base\templates\project.md",$utf).Replace('{{queue}}',$pointer)
    $tail=Get-UpdateEntry "$Path\AGENTS.md" $template
    $prefix=$template.TrimEnd()
    @{root=$Path;record=$Record;pointer=$pointer;tail=$tail;startLine=($prefix -split '\r\n|\r|\n').Count
        entryHash=Get-UpdateHash $utf.GetBytes($prefix+$tail)}
}

function Get-LocalVersionWarning($Entry,[string]$Expected,[string]$Language) {
    # Look for an OCMI label adjacent to its version. Evaluate each clause on its own
    # so a migration note or an unrelated package on the same line cannot mask a claim.
    $brand='(?:OCMI|ОКПИ)'
    $label="\b$brand(?:\s+(?:M[i]ni|Base|баз[аы]))?\b"
    $qualifier='(?:current(?:ly)?|installed|active|base|release|version|is|at|in this project|текущая|актуальная|установлен[ао]?|сейчас|верси[яию]|релиз|используется|в (?:этом )?проекте)'
    $number='\d+\.\d+\.\d+(?![\w+-]|\.\d)'
    $claim=[regex]::new("$label(?:\s+$qualifier)*\s*[:=—–-]?\s*v?(?<version>$number)",'IgnoreCase,CultureInvariant')
    $history='\b(?:formerly|previous(?:ly)?|old|legacy|histor(?:y|ical)|was|were|used\s+to|migrat\w*|upgrad\w*|minimum|required|requires|supports?|compatib\w*|planned|target|before|since|until|from|раньше|ранее|был[аио]?|прошл\w*|прежн\w*|истори\w*|переход\w*|переш\w*|миграци\w*|обнови\w*|обновлен\w*|обновлён\w*|минимальн\w*|требу\w*|совместим\w*|целев\w*|до|после|с\s+версии)\b|(?:->|→)|\b(?:for|для)\s+'+$brand+'\b'
    $historyLevel=0
    $lineNumber=$Entry.startLine
    foreach ($rawLine in ($Entry.tail -split '\r\n|\r|\n')) {
        $line=$rawLine.Replace([string][char]96,'').Replace('*','')
        if ($line -match '^\s*(#{1,6})\s+(.+)$') {
            $level=$Matches[1].Length
            $heading=$Matches[2]
            if ($level -le $historyLevel) { $historyLevel=0 }
            if (!$historyLevel -and $heading -match '^(?:history|migration|upgrade history|история|миграция|история обновлений)\b') {
                $historyLevel=$level
            }
        }
        if (!$historyLevel) {
            foreach ($clause in ($line -split '(?i)[;|!?]|\.(?=\s|$)|,\s*|\s+(?:and|but|now|и|но|теперь)\s+')) {
                if ($clause -match $history) { continue }
                foreach ($match in $claim.Matches($clause)) {
                    $version=$match.Groups['version'].Value
                    if ($version -ceq $Expected) { continue }
                    [ordered]@{project=$Entry.root;file=[IO.Path]::Combine($Entry.root,'AGENTS.md');line=$lineNumber
                        claimedVersion=$version;expectedVersion=$Expected
                        suggestion=if ($Language -ceq 'ru') { 'Удалите фиксированный номер версии ОКПИ из местных правил.' }
                            else { 'Remove the fixed OCMI version from the local instructions.' }}
                }
            }
        }
        $lineNumber++
    }
}

function Read-AutonomousUpdateProject($Path,$Settings) {
    $local=Read-OcmiRecord "$Path\.ocmi\project.json" project 'projectId language mode release plan exceptions'
    Assert-OcmiIdentity $local.release $Settings.release
    Assert-OcmiId $local.projectId
    Assert-OcmiExceptions $local.exceptions
    if ($local.mode -cne 'autonomous' -or $local.language -cne $Settings.language -or $local.plan -cne '.ocmi/memory/PLAN.md') {
        throw 'Invalid autonomous binding.'
    }
    $local
}
function Get-ProjectChange($Path,$Record) {
    Assert-Separate $RecoveryPath $Path
    if (Test-Path -LiteralPath (Assert-OcmiPath "$Path\.ocmi-operation")) { throw 'Pending project operation.' }
    foreach ($choice in $Record.exceptions) {
        if ($choice.mode -ceq 'pinned') {
            if ($script:registered["$($choice.id)/$($choice.generation)"] -cne $lang) { throw 'Unresolved project pin.' }
        }
    }
    $entry=Get-ProjectEntry $Path $Record $lang
    $Record.release=$target
    $entry
}
function Add-UpdateRow($Path,[byte[]]$Bytes,[string]$ExpectedBefore) {
    $file=Assert-OcmiPath $Path
    $before=Get-UpdateDigest $file
    if ($ExpectedBefore -and $before -cne $ExpectedBefore) { throw "Concurrent edit at $file." }
    $after=Get-UpdateHash $Bytes
    $row=[ordered]@{path=$file;before=$before;after=$after}
    if ($before -cne $after) {
        if ($before) {
            $null=[Ocmi.WindowsPathInspection]::InspectTarget($file,$false,$true)
            $prior=[IO.File]::ReadAllBytes($file)
            if ((Get-UpdateHash $prior) -cne $before) { throw 'Concurrent edit.' }
            $row.old=[Convert]::ToBase64String($prior)
        }
        $row.new=[Convert]::ToBase64String($Bytes)
    }
    $rows.Add($row)
}
function Add-UpdateRecord($Path,$Record) {
    Add-UpdateRow $Path $utf.GetBytes((ConvertTo-Json -InputObject $Record -Depth 32)+$lf)
}
if (!('Ocmi.UpdateSecurity' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace Ocmi {
    public static class UpdateSecurity {
        [DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern bool SetFileSecurity(string path, uint flags, byte[] descriptor);
        public static void CopyAccess(string path, byte[] descriptor) {
            if (!SetFileSecurity(@"\\?\"+path,4,descriptor))
                throw new Win32Exception(Marshal.GetLastWin32Error());
        }
    }
}
'@
}
function Copy-UpdateAccess($From,$To) {
    $access=Get-Acl -LiteralPath $From
    [Ocmi.UpdateSecurity]::CopyAccess($To,$access.GetSecurityDescriptorBinaryForm())
    if ((Get-Acl -LiteralPath $To).Sddl -cne $access.Sddl) { throw 'Cannot preserve access rights.' }
}
function Copy-StoreRights($Source,$Destination,$Map) {
    # Keep the effective DACL, including inherited entries from the original tree.
    $tree=Get-OcmiFolderTree $Source
    Copy-UpdateAccess $Source $Destination
    foreach ($relative in @($tree.folders)+@($tree.files.psbase.Keys)) {
        $parts=$relative.Split('/')
        if ($Map.Contains($parts[0])) {
            $parts[0]=$Map[$parts[0]]
            if ($parts[0] -ceq '90_Archive' -and $parts.Length -gt 1 -and $Map.Contains($parts[1])) {
                $parts[1]=$Map[$parts[1]]
            }
        }
        $from=Assert-OcmiPath "$Source\$relative"
        $to=Assert-OcmiPath "$Destination\$($parts -join '\')"
        Copy-UpdateAccess $from $to
    }
}
function New-ReturnFolder {
    $acl=[Security.AccessControl.DirectorySecurity]::new()
    $acl.SetAccessRuleProtection($true,$false)
    foreach ($sid in @([Security.Principal.WindowsIdentity]::GetCurrent().User,[Security.Principal.SecurityIdentifier]::new('S-1-5-18'))) {
        $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow'))
    }
    if (Test-Path -LiteralPath $RecoveryPath) { throw 'Recovery location is no longer vacant.' }
    $null=[IO.FileSystemAclExtensions]::CreateDirectory($acl,$RecoveryPath)
}

function New-UpdatePlan {
    if ((Test-Path -LiteralPath $RecoveryPath) -or ![IO.Directory]::Exists([IO.Path]::GetDirectoryName($RecoveryPath))) {
        throw 'Select a vacant private recovery folder with an existing parent.'
    }
    $settings=Read-OcmiRecord "$HomePath\config\home.json" home 'homeId language release baseHash personal toolData'
    $origin=$origins | Where-Object { $_.release.tag -ceq $settings.release.tag }
    if (!$origin) { throw 'Unsupported origin. Select an installation listed in the verified delivery origins.' }
    $binding=Get-OcmiBinding $HomePath -Origin $origin.release
    $lang=$settings.language
    $pin=$origin[$lang]
    $base=Get-BaseInventory $HomePath
    if ($base.hash -cne $pin.baseHash -or $settings.baseHash -cne $pin.baseHash -or
        (Get-UpdateDigest "$HomePath\README.md") -cne $pin.readme -or
        !(Get-UpdateDigest "$HomePath\config\coordinator\STATE.md")) { throw 'Changed or missing managed origin files.' }
    $entryBytes=[IO.File]::ReadAllBytes("$HomePath\AGENTS.md")
    $header=$utf.GetString($entryBytes,0,$pin.prefix)
    if ((Get-UpdateHash $utf.GetBytes($header)) -cne $pin.agents) { throw 'Unknown home entry.' }
    $tail=Get-UpdateEntry "$HomePath\AGENTS.md" $header
    $machine=$binding.Machine
    foreach ($place in @($binding.Layout.ToolData,$machine.store.path)+@($machine.queues | ForEach-Object path)) {
        Assert-Separate $RecoveryPath $place
    }
    Assert-Packages $binding
    $projects=@(foreach ($p in $machine.projects) {
        $current=Get-OcmiBinding $HomePath $p.path -Origin $origin.release
        Get-ProjectChange $p.path $current.Project
    })
    if ($HomePath.EndsWith('\.ocmi\system','OrdinalIgnoreCase')) {
        $dir=[IO.Path]::GetDirectoryName([IO.Path]::GetDirectoryName($HomePath))
        if ($projects.Count) { throw 'Invalid autonomous binding.' }
        $local=Read-AutonomousUpdateProject $dir $settings
        $projects+=Get-ProjectChange $dir $local
    }
    $store=$null
    if ($machine.store) {
        $path=Assert-OcmiPath $machine.store.path
        $first=$origin.release.tag -ceq 'v0.2.0'
        $null=Resolve-OcmiLayout -HomePath $HomePath -StorePath $path -Personal
        $record=Read-OcmiStore $path $machine.store.storeId -Original:$first
        if ($first) {
            if ([IO.Path]::GetPathRoot($path) -ine [IO.Path]::GetPathRoot($RecoveryPath)) { throw 'Keep the conversion on the store volume.' }
            $tree=Get-OcmiFolderTree $path
            $split=Split-OcmiFolderTree $record $tree
            foreach ($item in $record.items) {
                foreach ($f in $item.files) {
                    if ($tree.files["$($item.path)/$($f.path)"].sha256 -cne $f.sha256) { throw 'Changed original personal item.' }
                }
                $item.files=$split.items[$item.id].ToArray()
            }
            Assert-OcmiRoles $path $binding $record @($tree.files.psbase.Values) -Original
        } else { $null=Get-OcmiSnapshot $path $binding $machine.store.storeId }
        foreach ($personal in $record.items) {
            if ($personal.kind -cne 'project') { continue }
            $context=@{release=$settings.release;language=$record.language}
            $receipt=Read-OcmiConnectedProject "$path\$($personal.path)" $personal.id $context -AllowOriginal
            foreach ($choice in $receipt.exceptions) {
                if ($choice.mode -ceq 'pinned' -and $script:registered["$($choice.id)/$($choice.generation)"] -cne $record.language) {
                    throw 'Unresolved personal pin.'
                }
            }
        }
        $store=[ordered]@{path=$path;convert=$first;before=Get-StoreDigest $path;revision=$record.revision}
    }

    # Everything above reads the installed state as data. Stage only after validation.
    New-ReturnFolder
    $stage="$RecoveryPath\Reference"
    $fresh=& "$PSScriptRoot\Invoke-OcmiBase.ps1" -Mode Install -HomePath $stage -Language $lang -Delivery $Delivery | ConvertFrom-Json
    if (!$fresh.created -or $fresh.status -cne 'verified') { throw 'Unverified reference.' }
    $reference=Get-BaseInventory $stage
    $rows=[Collections.Generic.List[object]]::new()
    foreach ($name in $base.files.Keys) {
        if (!$reference.files.Contains($name)) { throw 'No approved transition for this file.' }
    }
    foreach ($name in $reference.files.Keys) {
        Add-UpdateRow "$HomePath\base\$name" ([IO.File]::ReadAllBytes("$stage\base\$name"))
    }
    Add-UpdateRow "$HomePath\README.md" ([IO.File]::ReadAllBytes("$stage\README.md"))
    Add-UpdateRow "$HomePath\AGENTS.md" $utf.GetBytes([IO.File]::ReadAllText("$stage\AGENTS.md",$utf).TrimEnd()+$tail) (Get-UpdateHash $entryBytes)
    foreach ($p in $projects) {
        $text=[IO.File]::ReadAllText("$stage\base\templates\project.md",$utf).Replace('{{queue}}',$p.pointer)
        Add-UpdateRow "$($p.root)\AGENTS.md" $utf.GetBytes($text.TrimEnd()+$p.tail) $p.entryHash
        Add-UpdateRecord "$($p.root)\.ocmi\project.json" $p.record
    }
    $settings.release=$target
    $settings.baseHash=$reference.hash
    Add-UpdateRecord "$HomePath\config\home.json" $settings
    foreach ($file in 'config\machine.json','addons\index.json') {
        Add-UpdateRow "$HomePath\$file" ([IO.File]::ReadAllBytes("$HomePath\$file"))
    }
    if ($store.convert) {
        $argsCopy=@{HomePath=$stage;SourcePath=$store.path;Destination="$RecoveryPath\Converted"}
        $tool="$PSScriptRoot\Invoke-OcmiConvertStore.ps1"
        $view=& $tool @argsCopy -Mode Preview | ConvertFrom-Json
        $copy=& $tool @argsCopy -Mode Convert -ApprovedHash $view.hash -Reviewed | ConvertFrom-Json
        if ($copy.status -cne 'converted' -or $copy.revision -cne $store.revision) { throw 'Unverified store conversion.' }
        Copy-StoreRights $store.path $argsCopy.Destination ($view.sections | ConvertTo-Json | ConvertFrom-Json -AsHashtable)
        $store.after=Get-StoreDigest $argsCopy.Destination
        $store.sections=$view.sections
    }
    if ((Get-BaseInventory $HomePath).hash -cne $base.hash) { throw 'Concurrent base edit.' }
    $plan=[ordered]@{schema=1;root=$HomePath;recovery=$RecoveryPath;from=$origin.release;to=$target
        language=$lang;store=$store;rows=$rows;priorHash=$base.hash;targetHash=$reference.hash}
    $bytes=$utf.GetBytes((ConvertTo-Json -InputObject $plan -Depth 24 -Compress))
    $out=[IO.File]::Open($journal,'CreateNew','Write','None')
    try { $out.Write($bytes); $out.Flush($true) } finally { $out.Dispose() }
    [ordered]@{status='preview';planHash=Get-UpdateHash $bytes;from=$origin.release;to=$target
        language=$lang;projects=$projects.Count;store=$store;changes=@($rows | Where-Object {$_.before -cne $_.after}).Count
        versionWarnings=@(foreach ($p in $projects) { Get-LocalVersionWarning $p $target.version $lang })}
}

function Test-StorePosition($Store) {
    $path=$Store.path
    $current=if ([IO.Directory]::Exists($path)) { Get-StoreDigest $path }
    if (!$Store.convert) {
        if ($current -cne $Store.before) { throw 'Personal files changed. Review before proceeding.' }
        return 'stable'
    }
    $old=Assert-OcmiPath "$RecoveryPath\Original"
    $new=Assert-OcmiPath "$RecoveryPath\Converted"
    $left=if ([IO.Directory]::Exists($old)) { Get-StoreDigest $old }
    $right=if ([IO.Directory]::Exists($new)) { Get-StoreDigest $new }
    if (!$left -and $current -ceq $Store.before -and $right -ceq $Store.after) { return 'before' }
    if (!$current -and $left -ceq $Store.before -and $right -ceq $Store.after) { return 'between' }
    if (!$right -and $current -ceq $Store.after -and $left -ceq $Store.before) { return 'after' }
    throw 'Store changed. Preserve all copies and review.'
}
function Register-Change {
    $script:changed++
    if ($StopAfter -and $script:changed -eq $StopAfter) { throw 'Interrupted. Resume or roll back with the same plan.' }
}
function Set-UpdateRow($Row,$Undo) {
    $path=$Row.path
    $wanted=if ($Undo) { $Row.before } else { $Row.after }
    $other=if ($Undo) { $Row.after } else { $Row.before }
    $actual=Get-UpdateDigest $path
    if ($actual -ceq $wanted) { return }
    if ($actual -cne $other) { throw 'Late edit. Preserve both versions.' }
    if (!$wanted) {
        $null=[Ocmi.WindowsPathInspection]::InspectTarget($path,$false,$true)
        [IO.File]::Delete($path) # Only a file introduced by this exact update.
    } else {
        $payload=if ($Undo) { $Row.old } else { $Row.new }
        $bytes=[Convert]::FromBase64String($payload)
        if ((Get-UpdateHash $bytes) -cne $wanted) { throw 'Recovery bytes changed.' }
        # Keep even an interrupted temporary write outside the managed base.
        $directory=if ([IO.Path]::GetPathRoot($path) -ieq [IO.Path]::GetPathRoot($RecoveryPath)) {
            $RecoveryPath
        } else { [IO.Path]::GetDirectoryName($path) }
        $temp=Assert-OcmiPath "$directory\$([guid]::NewGuid()).new"
        $out=[IO.File]::Open($temp,'CreateNew','Write','None')
        try { $out.Write($bytes); $out.Flush($true) } finally { $out.Dispose() }
        if ((Get-UpdateDigest $path) -cne $other) { throw 'Concurrent edit. Keep the staged file.' }
        if ($actual) {
            Copy-UpdateAccess $path $temp
            [IO.File]::Move($temp,$path,$true)
        } else {
            # Newly introduced tools inherit access from the established tools directory.
            Copy-UpdateAccess "$HomePath\base\tools\OcmiPaths.ps1" $temp
            [IO.File]::Move($temp,$path)
        }
    }
    if ((Get-UpdateDigest $path) -cne $wanted) { throw 'Readback failed.' }
    Register-Change
}
function Invoke-UpdatePlan {
    $bytes=[IO.File]::ReadAllBytes($journal)
    if ((Get-UpdateHash $bytes) -cne $PlanHash) { throw 'Supply the exact approved preview hash.' }
    $plan=Read-OcmiJson $bytes
    if ($plan.schema -ne 1 -or $plan.root -cne $HomePath -or $plan.recovery -cne $RecoveryPath) { throw 'Wrong recovery scope.' }
    Assert-OcmiIdentity $plan.to $target
    $undo=$Mode -eq 'Rollback'
    $rows=@($plan.rows)
    foreach ($row in $rows) {
        $actual=Get-UpdateDigest $row.path
        if ($actual -cne $row.before -and $actual -cne $row.after) { throw "Late edit at $($row.path). Keep the recovery set." }
    }
    $inventory=Get-BaseInventory $HomePath
    $allowed=@($rows | ForEach-Object path)
    foreach ($name in $inventory.files.Keys) {
        if ([IO.Path]::GetFullPath("$HomePath\base\$name") -cnotin $allowed) { throw 'Unexpected managed file.' }
    }
    $index=Read-OcmiRecord "$HomePath\config\home.json" home 'homeId language release baseHash personal toolData'
    Assert-Packages @{Settings=$index}
    $store=$plan.store
    if ($store) { $position=Test-StorePosition $store }
    $changing=$rows.Where({
        $_.before -cne $_.after -and (Get-UpdateDigest $_.path) -cne $(if ($undo) { $_.before } else { $_.after })
    },'First').Count -gt 0
    if (($changing -or ($store.convert -and $position -cne $(if ($undo) {'before'} else {'after'}))) -and ![IO.File]::Exists($marker)) {
        $lockFile=[IO.File]::Open($marker,'CreateNew','Write','None')
        try { $lockFile.Write($utf.GetBytes($PlanHash)); $lockFile.Flush($true) } finally { $lockFile.Dispose() }
    }
    if ($store) {
        if ($store.convert) {
            $dest=if ($undo) { 'before' } else { 'after' }
            if ($position -cne $dest) {
                $park=if ($undo) { 'Converted' } else { 'Original' }
                $resume=if ($undo) { 'Original' } else { 'Converted' }
                if ($position -ne 'between') {
                    [IO.Directory]::Move($store.path,"$RecoveryPath\$park")
                    Register-Change
                }
                [IO.Directory]::Move("$RecoveryPath\$resume",$store.path)
                Register-Change
                if ((Test-StorePosition $store) -cne $dest) { throw 'Incomplete store switch.' }
            }
        }
    }
    if ($undo) { [array]::Reverse($rows) }
    foreach ($row in $rows) { Set-UpdateRow $row $undo }
    $expected=if ($undo) { $plan.priorHash } else { $plan.targetHash }
    if ((Get-BaseInventory $HomePath).hash -cne $expected) { throw 'Unverified base after update.' }
    $expectedRelease=if ($undo) { $plan.from } else { $target }
    $binding=Get-OcmiBinding $HomePath -Origin $expectedRelease
    if ([IO.File]::Exists($marker)) {
        if ([IO.File]::ReadAllText($marker) -cne $PlanHash) { throw 'Operation marker changed.' }
        [IO.File]::Delete($marker)
    }
    $versionWarnings=@(
        foreach ($p in $binding.Machine.projects) {
            $verified=Get-OcmiBinding $HomePath $p.path -Origin $expectedRelease
            if (!$undo) {
                $entry=Get-ProjectEntry $p.path $verified.Project $verified.Settings.language
                Get-LocalVersionWarning $entry $verified.Project.release.version $verified.Settings.language
            }
        }
        if ($HomePath.EndsWith('\.ocmi\system','OrdinalIgnoreCase')) {
            $dir=[IO.Path]::GetDirectoryName([IO.Path]::GetDirectoryName($HomePath))
            $local=Read-AutonomousUpdateProject $dir $binding.Settings
            if (!$undo) {
                $entry=Get-ProjectEntry $dir $local $local.language
                Get-LocalVersionWarning $entry $local.release.version $local.language
            }
        }
    )
    if (!$undo -and $store) { $null=Get-OcmiSnapshot $store.path $binding $binding.Machine.store.storeId }
    [ordered]@{status=if ($undo) {'reversed'} else {'verified'};homeId=$binding.Settings.homeId
        release=$binding.Settings.release;changes=$script:changed;planHash=$PlanHash;versionWarnings=$versionWarnings}
}
$HomePath=Assert-OcmiPath $HomePath
$RecoveryPath=Assert-OcmiPath $RecoveryPath
Assert-Separate $HomePath $RecoveryPath
Assert-Separate $RecoveryPath (Assert-OcmiPath $Delivery)
Assert-Separate $HomePath (Assert-OcmiPath $Delivery)
$journal=Assert-OcmiPath "$RecoveryPath\update.json"
$token=Get-UpdateHash $utf.GetBytes((Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant())
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$token")
$locked=$false
$script:changed=0
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    $marker=Assert-OcmiPath "$HomePath\.ocmi-operation"
    if (!$locked -or ((Test-Path -LiteralPath $marker) -and
        ($Mode -eq 'Preview' -or !$PlanHash -or [IO.File]::ReadAllText($marker) -cne $PlanHash)) -or
        (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\config\reconcile.json"))) { throw 'Finish the pending operation first.' }
    $result=if ($Mode -eq 'Preview') { New-UpdatePlan } else { Invoke-UpdatePlan }
    $result | ConvertTo-Json -Depth 12 -Compress
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
