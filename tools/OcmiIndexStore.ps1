#Requires -Version 7.0
# Derived data only. Dot-source OcmiPaths and OcmiBinding before this file.
function Get-OcmiIndexDigest([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function ConvertTo-OcmiIndexRelative([string]$Root, [string]$Path) {
    if ($Path -ceq '.') { return '.' }
    if (!$Path -or $Path.StartsWith('/') -or $Path.StartsWith('\') -or
        $Path.Contains(':') -or $Path.IndexOfAny([char[]]"*?") -ge 0) { throw 'Select a literal project-relative path.' }
    $full = ConvertTo-OcmiLocalPath "$Root\$Path"
    $full.Substring($Root.Length + 1).Replace('\','/')
}

function Test-OcmiIndexWithin([string]$Item, [string]$Boundary) {
    $Boundary -eq '.' -or $Item.Equals($Boundary,'OrdinalIgnoreCase') -or
        $Item.StartsWith($Boundary + '/', 'OrdinalIgnoreCase')
}

function Test-OcmiIndexAllowed($Context, [string]$Relative, [switch]$Traverse) {
    # .ocmi/memory and local skills are ordinary sources. Other managed records
    # are verified separately and never treated as searchable material.
    if ($Relative -ne '.') {
        if ($Relative -match '(?i)(^|/)(?:\.git|\.hg|\.svn|\.local|\.codex|\.ssh|\.aws|\.azure|\.gnupg|\.idea|\.vscode|\.venv|\.cache|\.next|\.terraform|\.ocmi-operation|__pycache__|node_modules|vendor|coverage|bin|obj|out|build|target|dist|generated|diagnostics|tmp|temp|secrets?|credentials?|private|personal|backups?|ocmi-index|(?:00_)?OCMI Sync)(?:/|$)' -or
            $Relative -match '(?i)(^|/)(?:\.env(?:\..*)?|\.npmrc|\.netrc|\.gitcredentials|id_(?:rsa|ed25519).*|.*\.(?:key|pem|pfx|p12|kdbx|jks|bak|sqlite|db)|(?:secrets?|credentials?|tokens?|passwords?)(?:[.-].*)?)$' -or
            $Relative -match '(?i)/\.ocmi(?:/|$)|^\.ocmi/(?!memory(?:/|$)|skills(?:/|$))' -or
            $Relative -match '(?i)^\.ocmi/memory/(?:personal|private)(?:/|\.|$)') { return $false }
    }
    foreach ($except in $Context.exclude) {
        if (Test-OcmiIndexWithin $Relative $except) { return $false }
    }
    foreach ($root in $Context.scope) {
        if ((Test-OcmiIndexWithin $Relative $root) -or
            ($Traverse -and (Test-OcmiIndexWithin $root $Relative))) { return $true }
    }
    return $false
}

function New-OcmiIndexContext {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$ProjectPath, [string]$HomePath, [string]$CachePath,
        [string[]]$Scope=@('.'), [string[]]$Exclude=@(), [switch]$NoSave, [string]$DomainKey='')
    $root = Assert-OcmiPath $ProjectPath
    $row = Read-OcmiRecord "$root\.ocmi\project.json" project 'projectId language mode release plan exceptions'
    Assert-OcmiId $row.projectId
    if ($row.mode -ceq 'connected') {
        if (!$HomePath) { throw 'Select the connected home. Never discover one by name.' }
        $binding = Get-OcmiBinding $HomePath $root
        $row = $binding.Project
    } elseif ($row.mode -ceq 'autonomous') {
        if ($HomePath) { throw 'An autonomous project selects its own home.' }
        $local = Assert-OcmiPath "$root\.ocmi\system"
        $binding = Get-OcmiBinding $local
        foreach ($path in $root,$local) {
            if (Test-Path -LiteralPath (Assert-OcmiPath "$path\.ocmi-operation")) { throw 'Pending managed operation.' }
        }
        Assert-OcmiIdentity $row.release $binding.Settings.release
        Assert-OcmiExceptions $row.exceptions
        if ($row.language -cne $binding.Settings.language -or $row.plan -cne '.ocmi/memory/PLAN.md' -or
            $binding.Machine.projects.Count -or ![IO.File]::Exists((Assert-OcmiPath "$root\AGENTS.md"))) {
            throw 'Invalid autonomous project.'
        }
    } else { throw 'Unknown project mode.' }

    if (!$Scope.Count) { throw 'Choose the permitted scope.' }
    $roots = @($Scope | ForEach-Object { ConvertTo-OcmiIndexRelative $root $_ } | Sort-Object -Unique)
    $denied = @($Exclude | ForEach-Object { ConvertTo-OcmiIndexRelative $root $_ } | Sort-Object -Unique)
    $selection = [ordered]@{format=1;project=$row.projectId;home=$binding.Settings.homeId;mode=$row.mode
        location=$root.Normalize();base=$binding.Layout.Home;release=$row.release;selection=$row.exceptions
        scope=$roots;exclude=$denied;domain=$DomainKey}
    $key = Get-OcmiIndexDigest ([Text.Encoding]::UTF8.GetBytes(($selection | ConvertTo-Json -Compress -Depth 12)))
    $request = @{ProjectPath=$root;HomePath=$HomePath;CachePath=$CachePath;Scope=$roots;Exclude=$denied
        NoSave=[bool]$NoSave;DomainKey=$DomainKey}
    $context = [pscustomobject]@{project=$root;home=$binding.Layout.Home;mode=$row.mode;language=$row.language
        release=$row.release;scope=$roots;exclude=$denied;key=$key;directory=$null;storage='memory'
        writable=$false;request=$request}
    foreach ($item in $roots) {
        if (!(Test-OcmiIndexAllowed $context $item)) { throw 'A selected root is protected or excluded.' }
        if ($item -ne '.') { $null = Assert-OcmiPath "$root\$item" }
    }
    if (!$CachePath -or $NoSave) { return $context }
    # An explicit, existing, private, non-synchronized directory is required.
    # Never derive authority to write from an installation or ToolData alone.
    $context.storage = 'unavailable'
    try {
        $cache = Assert-OcmiPath $CachePath
        if (![IO.Directory]::Exists($cache) -or $binding.Settings.toolData -ceq 'disabled' -or
            ($binding.Layout.ToolData -and !(Test-OcmiIndexWithin $cache.Replace('\','/') $binding.Layout.ToolData.Replace('\','/'))) -or
            $cache -match '(?i)\\(?:\.git|\.ocmi|(?:00_)?OCMI Sync|OneDrive(?: - [^\\]*)?)(?:\\|$)') { return $context }
        $forbidden = @($root,$context.home,$binding.Machine.store.path,$binding.Layout.Backup,$PSScriptRoot) +
            @($binding.Machine.projects | ForEach-Object { $_.path }) +
            @($binding.Machine.queues | ForEach-Object { [IO.Path]::GetDirectoryName($_.path) })
        foreach ($other in $forbidden) {
            if (!$other) { continue }
            $a = $cache.Normalize() + '\'
            $b = $other.Normalize() + '\'
            if ($a.StartsWith($b,'OrdinalIgnoreCase') -or $b.StartsWith($a,'OrdinalIgnoreCase')) { return $context }
        }
        foreach ($name in '.git','.ocmi','release.json','base-components.json') {
            if (Test-Path -LiteralPath "$cache\$name") { return $context }
        }
        $directory = Assert-OcmiPath "$cache\ocmi-index\$key"
        if ([IO.File]::Exists($directory)) { return $context }
        $context.directory = $directory
        $context.storage = 'ready'
        $context.writable = $true
    } catch { $context.storage = 'unavailable' }
    return $context
}

function Assert-OcmiIndexContext($Context) {
    $request = $Context.request
    $current = New-OcmiIndexContext @request
    if ($current.key -cne $Context.key -or $current.directory -cne $Context.directory) {
        throw 'Project, permission or storage binding changed. Reopen the selected scope.'
    }
}

function Read-OcmiIndexSlot($Context, [ValidateSet('generation','stats')]$Slot='generation', [switch]$JustVerified) {
    if (!$JustVerified) { Assert-OcmiIndexContext $Context }
    $empty = [ordered]@{state=$Context.storage;digest='';value=$null}
    if ($Context.storage -ne 'ready') { return $empty }
    try {
        $file = Assert-OcmiPath "$($Context.directory)\$Slot.dat"
        if (![IO.File]::Exists($file)) { $empty.state='absent'; return $empty }
        $stream = [IO.File]::Open($file,'Open','Read',([IO.FileShare]::Read -bor [IO.FileShare]::Delete))
        try {
            $limit = if ($Slot -eq 'stats') { 65536 } else { 32MB }
            if ($stream.Length -gt $limit) { throw 'Oversize cache.' }
            $reader = [IO.BinaryReader]::new($stream)
            $bytes = $reader.ReadBytes([int]$stream.Length)
        } finally { $stream.Dispose() }
        $text = [Text.UTF8Encoding]::new($false,$true).GetString($bytes)
        $split = $text.IndexOf("`n")
        if ($split -ne 64) { throw 'Incomplete cache.' }
        $payload = $text.Substring(65)
        $digest = Get-OcmiIndexDigest ([Text.Encoding]::UTF8.GetBytes($payload))
        if ($digest -cne $text.Substring(0,64)) { throw 'Incomplete cache.' }
        $data = ConvertFrom-Json -InputObject $payload -AsHashtable -Depth 32
        if ($data.format -ne 1 -or $data.key -cne $Context.key -or $data.slot -cne $Slot -or
            $data.value -isnot [Collections.IDictionary]) { throw 'Foreign or incompatible cache.' }
        return [ordered]@{state='valid';digest=$digest;value=$data.value}
    } catch { $empty.state='invalid'; return $empty }
}

function Save-OcmiIndexSlot {
    param($Context, [ValidateSet('generation','stats')]$Slot='generation', $Value,
          [string]$Expected='', [switch]$Reset)
    if (!$Context.writable) { return $Context.storage }
    Assert-OcmiIndexContext $Context
    $mutex = [Threading.Mutex]::new($false,"Local\OCMI-index-$($Context.key)")
    $acquired = $false
    try {
        try { $acquired=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired=$true }
        if (!$acquired) { return 'busy' }
        $live = Read-OcmiIndexSlot $Context $Slot -JustVerified
        if (!$Reset -and $live.digest -cne $Expected) { return 'changed' }
        $root = Assert-OcmiPath $Context.directory
        $file = Assert-OcmiPath "$root\$Slot.dat"
        $stage = Assert-OcmiPath "$root\$Slot.part"
        if ($Reset) {
            # Two fixed leaves only. Never enumerate/delete a user directory.
            foreach ($leaf in $file,$stage) {
                if ([IO.File]::Exists($leaf)) { [IO.File]::Delete((Assert-OcmiPath $leaf)) }
            }
            return 'reset'
        }
        $record = [ordered]@{format=1;key=$Context.key;slot=$Slot;value=$Value}
        $payload = ConvertTo-Json -InputObject $record -Compress -Depth 32 -WarningAction Stop
        $digest = Get-OcmiIndexDigest ([Text.Encoding]::UTF8.GetBytes($payload))
        if ($digest -ceq $live.digest) { return 'current' }
        $bytes = [Text.Encoding]::UTF8.GetBytes($digest+"`n"+$payload)
        $limit = if ($Slot -eq 'stats') { 65536 } else { 32MB }
        if ($bytes.Length -gt $limit) { return 'oversize' }
        $null = [IO.Directory]::CreateDirectory($root)
        if ([IO.File]::Exists($stage)) { [IO.File]::Delete((Assert-OcmiPath $stage)) }
        $writer = [IO.File]::Open((Assert-OcmiPath $stage),'CreateNew','Write','None')
        try { $writer.Write($bytes,0,$bytes.Length); $writer.Flush($true) }
        finally { $writer.Dispose() }
        [IO.File]::Move((Assert-OcmiPath $stage),(Assert-OcmiPath $file),$true)
        return 'published'
    } catch { return 'unavailable' }
    finally {
        if ($acquired) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
}
