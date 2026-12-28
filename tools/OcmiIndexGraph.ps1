#Requires -Version 7.0
# Resolve only against the current allowed inventory. References are never opened.
function Resolve-OcmiIndexReference([string]$From,[string]$Target) {
    if (!$Target -or $Target -match '^(?:[\\/]|[a-z][a-z0-9+.-]*:)') { return }
    $part = ($Target -split '#',2)[0]
    if (!$part) { return $From }
    try { $part = [uri]::UnescapeDataString($part.Replace('\','/')) } catch { return }
    if ($part.StartsWith('/') -or $part -match '[\\:*?"<>|\x00-\x1f]') { return }
    $segments = [Collections.Generic.List[string]]::new()
    if ($From.Contains('/')) { $segments.AddRange($From.Substring(0,$From.LastIndexOf('/')).Split('/')) }
    foreach ($fragment in $part.Split('/')) {
        if (!$fragment -or $fragment -ceq '.') { continue }
        if ($fragment -ceq '..') {
            if (!$segments.Count) { return }
            $segments.RemoveAt($segments.Count-1)
        } else { $segments.Add($fragment) }
    }
    $segments -join '/'
}

function Get-OcmiIndexExtractor([string]$Type,[string]$Depth) {
    if ($Type -eq 'powershell' -and $Depth -ne 'structure') { return 'ps-ast-1' }
    if ($Type -eq 'domain') { return 'domain-1' }
    if ($Type -eq 'markdown') { return 'markdown-1' }
    'text-1'
}

function New-OcmiIndexRecord($Item,$Content,[string]$Extractor) {
    $record=[ordered]@{path=$Item.path;type=$Item.type;hash=$Content.hash;extractor=$Extractor
        role=Get-OcmiIndexRole $Item.path '';headings=@();ids=@();links=@()}
    if ($Item.type -eq 'domain') {
        $record.domain=Get-OcmiIndexDomainRecord $Item.path $Content.data $Item.revision
    } elseif ($Extractor -like 'ps-ast-*') {
        $record.code=Get-OcmiIndexPowerShell $Item.path $Content.text
    } else {
        $details=New-OcmiIndexTextRecord $Item.path $Item.type $Content.text
        foreach ($k in $details.Keys) { $record[$k]=$details[$k] }
    }
    $record
}

function Get-OcmiIndexGraph($Records) {
    $nodes=@{}
    $symbols=@{}
    $edges=[Collections.Generic.List[object]]::new()
    $unknown=[Collections.Generic.List[object]]::new()
    $textOnly=[Collections.Generic.List[string]]::new()
    foreach ($record in $Records) {
        $nodes[$record.path]=$record
        if ($record.role -eq 'historical-or-example') { continue }
        foreach ($d in $record.code.declarations) {
            if (!$symbols.ContainsKey($d.name)) { $symbols[$d.name]=[Collections.Generic.List[object]]::new() }
            $symbols[$d.name].Add(@{path=$record.path;line=$d.line})
        }
    }
    foreach ($record in $Records) {
        $source=$record.path
        if ($source -match '\.(cs|fs|py|java|kt|swift|rs|cpp|c|go|js|mjs|jsx|ts|tsx|sh|rb|php|sql)$' -or
            ($record.type -eq 'powershell' -and !$record.code)) { $textOnly.Add($source) }
        foreach ($ref in $record.links) {
            if ($ref.kind -ne 'relative') { continue }
            $path=Resolve-OcmiIndexReference $source $ref.target
            if (!$path -or !$nodes.ContainsKey($path)) {
                $unknown.Add(@{source=$source;line=$ref.line;reason='missing-or-excluded-reference'})
                continue
            }
            $target=$nodes[$path]
            $parts=$ref.target -split '#',2
            $line=1
            if ($parts.Count -eq 2 -and $parts[1]) {
                $anchor=[uri]::UnescapeDataString($parts[1])
                $heading=@($target.headings | Where-Object anchor -CEQ $anchor)
                if ($heading.Count -ne 1) {
                    $unknown.Add(@{source=$source;line=$ref.line;reason='unresolved-anchor'})
                    continue
                }
                $line=$heading[0].start
            }
            $edges.Add([ordered]@{source=$source;line=$ref.line;target=$target.path;targetLine=$line
                kind='reference';role=$record.role})
        }
        foreach ($n in $record.code.errors) {
            $unknown.Add(@{source=$source;line=$n;reason='parse-error'})
        }
        foreach ($call in $record.code.calls) {
            if ($call.kind -ne 'static') {
                $unknown.Add(@{source=$source;line=$call.line;reason='dynamic-call'})
                continue
            }
            if ($record.role -eq 'historical-or-example' -or $record.code.errors.Count) { continue }
            $targetPath=$null
            $targetLine=1
            $kind='call'
            if ($call.name -match '\.ps[1m]1?$') {
                $literal=([string]$call.target).Replace('\','/')
                if ($literal -match '^\$(?:PSScriptRoot|\{PSScriptRoot\})/(.+)$') {
                    $targetPath=Resolve-OcmiIndexReference $source $Matches[1]
                }
                if (!$targetPath -or !$nodes.ContainsKey($targetPath) -or $nodes[$targetPath].type -ne 'powershell') {
                    $unknown.Add(@{source=$source;line=$call.line;reason='unresolved-script'})
                    continue
                }
                $targetPath=$nodes[$targetPath].path
            } elseif ($symbols.ContainsKey($call.name)) {
                $definitions=$symbols[$call.name]
                if ($definitions.Count -ne 1) {
                    $unknown.Add(@{source=$source;line=$call.line;reason='ambiguous-symbol'})
                    continue
                }
                $targetPath=$definitions[0].path
                $targetLine=$definitions[0].line
                # A static name is syntactically observed. Command binding can vary at runtime.
                $kind='symbol-candidate'
            } else { continue }
            $edges.Add([ordered]@{source=$source;line=$call.line;target=$targetPath;targetLine=$targetLine
                kind=$kind;name=$call.name;asObject=$call.asObject;fields=@($call.fields)})
        }
    }
    [ordered]@{nodes=$nodes;symbols=$symbols;edges=$edges.ToArray();unresolved=$unknown.ToArray();textOnly=$textOnly.ToArray()}
}

function Get-OcmiIndexImpact {
    param($Graph,[string]$Query,[string]$Field,[ValidateSet('In','Out','Both')]$Direction='Both',
        [ValidateRange(1,64)][int]$Hops=1)
    $roots=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $Graph.nodes.Keys) {
        if ($name -eq $Query -or [IO.Path]::GetFileName($name) -eq $Query) { $null=$roots.Add($name) }
    }
    if ($Graph.symbols.ContainsKey($Query)) {
        foreach ($def in $Graph.symbols[$Query]) { $null=$roots.Add($def.path) }
    }
    $symbolQuery=$Graph.symbols.ContainsKey($Query)
    $visited=[Collections.Generic.HashSet[string]]::new($roots,[StringComparer]::OrdinalIgnoreCase)
    $output=[Collections.Generic.List[object]]::new()
    $taken=[Collections.Generic.HashSet[int]]::new()
    $front=$roots
    for ($hop=1; $hop -le $Hops -and $front.Count; $hop++) {
        $next=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        for ($i=0; $i -lt $Graph.edges.Count;$i++) {
            $edge=$Graph.edges[$i]
            # Internal function calls are not incoming script callers.
            if (!$symbolQuery -and $edge.kind -eq 'symbol-candidate' -and $edge.source -eq $edge.target) { continue }
            if ($symbolQuery -and $hop -eq 1 -and $Direction -eq 'In' -and $edge.name -ne $Query) { continue }
            if ($Direction -ne 'Out' -and $front.Contains($edge.target)) { $neighbor=$edge.source }
            elseif ($Direction -ne 'In' -and $front.Contains($edge.source)) { $neighbor=$edge.target }
            else { continue }
            if ($taken.Add($i)) {
                $output.Add($edge)
                if ($visited.Add($neighbor)) { $null=$next.Add($neighbor) }
            }
        }
        $front=$next
    }
    $reads=if ($Field) {
        foreach ($edge in $output) {
            foreach ($read in $edge.fields) {
                if ($read.name -eq $Field) { [ordered]@{source=$edge.source;line=$read.line;call=$edge.line;field=$read.name} }
            }
        }
    }
    [ordered]@{roots=@($roots | Sort-Object);direction=$Direction;hops=$Hops;relations=$output.ToArray()
        fieldReads=@($reads | Where-Object {$_});unresolved=$Graph.unresolved;textOnly=$Graph.textOnly}
}
