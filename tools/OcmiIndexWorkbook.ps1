#Requires -Version 7.0

function Read-OcmiIndexWorkbookXml($Entries, [string]$Part) {
    if (!$Entries.ContainsKey($Part)) { return }
    $entry = $Entries[$Part]
    $bytes = [byte[]]::new([int]$entry.Length)
    $compressed = $entry.Open()
    try {
        $offset = 0
        while ($offset -lt $bytes.Length) {
            $read = $compressed.Read($bytes, $offset, $bytes.Length - $offset)
            if (!$read) { throw [IO.InvalidDataException]::new() }
            $offset += $read
        }
        if ($compressed.ReadByte() -ne -1) { throw [IO.InvalidDataException]::new() }
    } finally { $compressed.Dispose() }
    $settings = [Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $settings.MaxCharactersInDocument = 8MB
    $stream = [IO.MemoryStream]::new($bytes, $false)
    try {
        $reader = [Xml.XmlReader]::Create($stream, $settings)
        try {
            $document = [Xml.XmlDocument]::new()
            $document.XmlResolver = $null
            $document.Load($reader)
            return ,$document
        } finally { $reader.Dispose() }
    } finally { $stream.Dispose() }
}

function Resolve-OcmiIndexWorkbookPart([string]$From, [string]$Target) {
    if (!$Target -or $Target -match '[:\\?#\x00-\x20]|%(?![0-9a-f]{2})') { return }
    $targetPath = [uri]::UnescapeDataString($Target)
    if ($targetPath -match '[:\\?#\x00-\x1f]|^//') { return }
    $parts = [Collections.Generic.List[string]]::new()
    if (!$targetPath.StartsWith('/') -and $From.Contains('/')) {
        $parts.AddRange($From.Substring(0, $From.LastIndexOf('/')).Split('/'))
    }
    foreach ($part in $targetPath.TrimStart('/').Split('/')) {
        if (!$part) { return }
        if ($part -ceq '.') { continue }
        if ($part -ceq '..') {
            if (!$parts.Count) { return }
            $parts.RemoveAt($parts.Count - 1)
            continue
        }
        $parts.Add($part)
    }
    $parts -join '/'
}

function Get-OcmiIndexWorkbookRelationships($Entries, [string]$Part) {
    $document = Read-OcmiIndexWorkbookXml $Entries $Part
    $root = $document.DocumentElement
    if (!$root -or $root.LocalName -cne 'Relationships' -or
        $root.NamespaceURI -cne 'http://schemas.openxmlformats.org/package/2006/relationships') {
        throw [IO.InvalidDataException]::new()
    }
    $relationships = [Collections.Generic.Dictionary[string,Xml.XmlElement]]::new([StringComparer]::Ordinal)
    foreach ($relationship in $root.ChildNodes) {
        if ($relationship.LocalName -cne 'Relationship' -or $relationship.NamespaceURI -cne $root.NamespaceURI) { continue }
        $id = $relationship.GetAttribute('Id')
        if (!$id -or $relationships.Count -ge 2048 -or !$relationships.TryAdd($id, $relationship)) {
            throw [IO.InvalidDataException]::new()
        }
    }
    return ,$relationships
}

function ConvertTo-OcmiIndexWorkbookCell([string]$Cell) {
    if ($Cell -notmatch '^\$?([A-Z]{1,3})\$?([1-9][0-9]{0,6})$') { return }
    $letters = $Matches[1].ToUpperInvariant()
    $row = [int]$Matches[2]
    $column = 0
    foreach ($letter in $letters.ToCharArray()) { $column = 26 * $column + [int]$letter - [int][char]'A' + 1 }
    if ($row -le 1048576 -and $column -le 16384) { "$letters$row" }
}

function Get-OcmiIndexWorkbookFormula([string]$Formula, [regex]$Tokens) {
    $references = [Collections.Generic.List[object]]::new()
    $result = @{references = $references; gap = 'unsupported-formula'}
    if ($Formula.Length -gt 8192) { $result.gap = 'formula-limit'; return $result }
    $formulaText = $Formula.Trim().TrimStart('=')
    $groups = [Collections.Generic.Stack[string]]::new()
    $expectOperand = $true
    for ($token = $Tokens.Match($formulaText); $token.Success; $token = $token.NextMatch()) {
        $current = $token.Value
        if ($token.Groups['space'].Success) { continue }
        if ($token.Groups['external'].Success) { $result.gap = 'external-reference'; return $result }
        if ($current -eq '#REF!') { $result.gap = 'missing-reference'; return $result }
        if ($token.Groups['function'].Success) {
            $function = $token.Groups['function'].Value -replace '^(?:_xlfn\.|_xlws\.)+', ''
            if ($function -in 'INDIRECT', 'OFFSET', 'INDEX') { $result.gap = 'dynamic-reference'; return $result }
            if (!$expectOperand -or $function -ine 'SUM') { return $result }
            $groups.Push('sum')
            continue
        }
        if ($token.Groups['start'].Success) {
            if (!$expectOperand) { return $result }
            $start = ConvertTo-OcmiIndexWorkbookCell $token.Groups['start'].Value
            $end = ConvertTo-OcmiIndexWorkbookCell $token.Groups['end'].Value
            if (!$start -or ($token.Groups['end'].Success -and !$end)) { return $result }
            $sheet = $token.Groups['sheet'].Value
            if ($sheet.StartsWith("'")) { $sheet = $sheet.Substring(1, $sheet.Length - 2).Replace("''", "'") }
            if ($sheet.Contains(':')) { return $result }
            $range = if ($end) { "${start}:$end" } else { $start }
            $references.Add(@{sheet = $sheet; range = $range})
        } elseif ($token.Groups['literal'].Success) {
            if (!$expectOperand) { return $result }
        } elseif ($current -eq '(') {
            if (!$expectOperand) { return $result }
            $groups.Push('group')
            continue
        } elseif ($current -eq ')') {
            if ($expectOperand -or !$groups.Count) { return $result }
            $null = $groups.Pop()
        } elseif ($current -eq ',') {
            if ($expectOperand -or !$groups.Count -or $groups.Peek() -ne 'sum') { return $result }
            $expectOperand = $true
            continue
        } elseif ($current -in '+', '-') {
            $expectOperand = $true
            continue
        } elseif ($current -in '*', '/', '^') {
            if ($expectOperand) { return $result }
            $expectOperand = $true
            continue
        } elseif ($current -eq '%') {
            if ($expectOperand) { return $result }
        } else { return $result }
        $expectOperand = $false
    }
    if (!$expectOperand -and !$groups.Count) { $result.gap = $null }
    $result
}

function Get-OcmiIndexWorkbook([byte[]]$Bytes) {
    $ErrorActionPreference = 'Stop'
    $result = [ordered]@{kind = 'workbook'; references = @(); gaps = @()}
    if (!$Bytes -or $Bytes.Length -gt 8MB) {
        $result.gaps = @('workbook-size')
        return $result
    }
    $gaps = [Collections.Generic.List[string]]::new()
    $references = [Collections.Generic.List[object]]::new()
    $office = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
    $strictOffice = 'http://purl.oclc.org/ooxml/officeDocument/relationships'
    $sheetNamespaces = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
        'http://purl.oclc.org/ooxml/spreadsheetml/main'
    $pattern = @'
\G(?:
    (?<space> \s+ )
  | (?<external> (?: '(?:[^']|'')*\[[^\]]+\](?:[^']|'')*' | \[[^\]]+\][\p{L}\p{M}\p{N}_.]* ) ! )
  | (?<function> [\p{L}_][\p{L}\p{M}\p{N}_.]* ) \s* \(
  | (?:(?<sheet> '(?:[^']|'')+' | [\p{L}\p{M}\p{N}_.]+ ) !)?
    (?<start> \$?[A-Z]{1,3}\$?[1-9][0-9]{0,6} )
    (?: : (?<end> \$?[A-Z]{1,3}\$?[1-9][0-9]{0,6} ) )?
    (?![\p{L}\p{M}\p{N}_.])
  | (?<literal> "(?:[^"]|"")*" | (?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:E[+-]?[0-9]+)? )
  | \#REF! | .
)
'@
    $tokens = [regex]::new($pattern, 'IgnoreCase, CultureInvariant, IgnorePatternWhitespace, Singleline',
        [TimeSpan]::FromSeconds(1))
    $stream = [IO.MemoryStream]::new($Bytes, $false)
    $archive = $null
    try {
        $archive = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Read)
        $entries = [Collections.Generic.Dictionary[string,IO.Compression.ZipArchiveEntry]]::new([StringComparer]::OrdinalIgnoreCase)
        $totalLength = 0L
        if ($archive.Entries.Count -gt 256) {
            $result.gaps = @('archive-limit')
            return $result
        }
        foreach ($entry in $archive.Entries) {
            $name = $entry.FullName.TrimEnd('/')
            if (!$name -or $name -match '(^/|//|(^|/)\.{1,2}(/|$)|[:\\?#\x00-\x1f])' -or
                !$entries.TryAdd($name, $entry)) {
                $result.gaps = @('invalid-or-duplicate-part')
                return $result
            }
            if ($name -match '(^|/)(?:vba[^/]*|macrosheets?)(?:/|$)') {
                $result.gaps = @('macro-workbook')
                return $result
            }
            $totalLength += $entry.Length
            if ($entry.Length -gt 8MB -or $totalLength -gt 32MB) {
                $result.gaps = @('archive-limit')
                return $result
            }
        }
        $types = Read-OcmiIndexWorkbookXml $entries '[Content_Types].xml'
        $typesRoot = $types.DocumentElement
        if (!$typesRoot -or $typesRoot.LocalName -cne 'Types' -or
            $typesRoot.NamespaceURI -cne 'http://schemas.openxmlformats.org/package/2006/content-types') {
            throw [IO.InvalidDataException]::new()
        }
        foreach ($type in $typesRoot.ChildNodes) {
            if ($type -is [Xml.XmlElement] -and $type.GetAttribute('ContentType') -match 'macro|vba') {
                $result.gaps = @('macro-workbook')
                return $result
            }
        }
        $packageRelationships = Get-OcmiIndexWorkbookRelationships $entries '_rels/.rels'
        $workbookRelations = @($packageRelationships.Values | Where-Object {
            $_.GetAttribute('Type') -cin "$office/officeDocument", "$strictOffice/officeDocument"
        })
        if ($workbookRelations.Count -ne 1 -or $workbookRelations[0].GetAttribute('TargetMode') -notin '', 'Internal') {
            throw [IO.InvalidDataException]::new()
        }
        $workbookPart = Resolve-OcmiIndexWorkbookPart '' $workbookRelations[0].GetAttribute('Target')
        if (!$workbookPart) { throw [IO.InvalidDataException]::new() }
        $workbook = Read-OcmiIndexWorkbookXml $entries $workbookPart
        $root = $workbook.DocumentElement
        if (!$root -or $root.LocalName -cne 'workbook' -or $root.NamespaceURI -cnotin $sheetNamespaces) {
            throw [IO.InvalidDataException]::new()
        }
        $relationshipPart = '_rels/' + [IO.Path]::GetFileName($workbookPart) + '.rels'
        if ($workbookPart.Contains('/')) { $relationshipPart = $workbookPart.Substring(0, $workbookPart.LastIndexOf('/') + 1) + $relationshipPart }
        $sheetRelationships = Get-OcmiIndexWorkbookRelationships $entries $relationshipPart
        foreach ($relationship in $sheetRelationships.Values) {
            if ($relationship.GetAttribute('Type') -cin "$office/externalLink", "$strictOffice/externalLink") {
                $gaps.Add('external-workbook-link')
                break
            }
        }
        $namespace = [Xml.XmlNamespaceManager]::new($workbook.NameTable)
        $namespace.AddNamespace('s', $root.NamespaceURI)
        $sheetNames = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::OrdinalIgnoreCase)
        $sheetParts = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $pending = [Collections.Generic.List[object]]::new()
        $formulaCount = 0
        $formulaLimit = $false
        foreach ($sheet in $root.SelectNodes('s:sheets/s:sheet', $namespace)) {
            $sheetName = $sheet.GetAttribute('name')
            if (!$sheetName -or $sheetNames.Count -ge 256 -or $sheetName.Length -gt 31 -or
                $sheetName -match '[:\\/?*\[\]\x00-\x1f]' -or
                !$sheetNames.TryAdd($sheetName, '')) {
                throw [IO.InvalidDataException]::new()
            }
            $id = $sheet.GetAttribute('id', $office)
            if (!$id) { $id = $sheet.GetAttribute('id', $strictOffice) }
            if (!$id -or !$sheetRelationships.ContainsKey($id)) { $gaps.Add("missing-worksheet: $sheetName"); continue }
            $relationship = $sheetRelationships[$id]
            if ($relationship.GetAttribute('TargetMode') -notin '', 'Internal') { $gaps.Add("external-worksheet: $sheetName"); continue }
            if ($relationship.GetAttribute('Type') -cnotin "$office/worksheet", "$strictOffice/worksheet") {
                $gaps.Add("unsupported-worksheet: $sheetName")
                continue
            }
            $sheetPart = Resolve-OcmiIndexWorkbookPart $workbookPart $relationship.GetAttribute('Target')
            if (!$sheetPart -or !$entries.ContainsKey($sheetPart)) { $gaps.Add("missing-worksheet: $sheetName"); continue }
            if (!$sheetParts.Add($sheetPart)) { throw [IO.InvalidDataException]::new() }
            $worksheet = Read-OcmiIndexWorkbookXml $entries $sheetPart
            $sheetRoot = $worksheet.DocumentElement
            if ($sheetRoot.LocalName -cne 'worksheet' -or $sheetRoot.NamespaceURI -cnotin $sheetNamespaces) {
                $gaps.Add("invalid-worksheet: $sheetName")
                continue
            }
            $sheetNames[$sheetName] = $sheetName
            if ($formulaLimit) { continue }
            $sheetNamespace = [Xml.XmlNamespaceManager]::new($worksheet.NameTable)
            $sheetNamespace.AddNamespace('s', $sheetRoot.NamespaceURI)
            foreach ($node in $sheetRoot.SelectNodes('s:sheetData/s:row/s:c/s:f', $sheetNamespace)) {
                if (++$formulaCount -gt 2048 -or $pending.Count -ge 4096) {
                    $gaps.Add('workbook-formula-limit')
                    $formulaLimit = $true
                    break
                }
                $cell = ConvertTo-OcmiIndexWorkbookCell $node.ParentNode.GetAttribute('r')
                if (!$cell) { $gaps.Add("invalid-formula-cell: $sheetName"); continue }
                $source = "$sheetName!$cell"
                if ($node.GetAttribute('t') -cnotin '', 'normal') { $gaps.Add("unsupported-formula-type: $source"); continue }
                $formula = Get-OcmiIndexWorkbookFormula $node.InnerText $tokens
                if ($formula.gap) { $gaps.Add("$($formula.gap): $source"); continue }
                if ($pending.Count + $formula.references.Count -gt 4096) {
                    $gaps.Add('workbook-formula-limit')
                    $formulaLimit = $true
                    break
                }
                foreach ($reference in $formula.references) {
                    $targetSheet = if ($reference.sheet) { $reference.sheet } else { $sheetName }
                    $pending.Add(@{source = $source; sheet = $targetSheet; range = $reference.range})
                }
            }
        }
        $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($item in $pending) {
            if (!$sheetNames.ContainsKey($item.sheet) -or !$sheetNames[$item.sheet]) {
                if ($seen.Add("missing`n$($item.source)")) { $gaps.Add("unavailable-sheet: $($item.source)") }
                continue
            }
            $target = "$($sheetNames[$item.sheet])!$($item.range)"
            if ($seen.Add("$($item.source)`n$target")) {
                $references.Add([ordered]@{source = $item.source; target = $target; kind = 'formula'})
            }
        }
        $result.references = $references.ToArray()
        $result.gaps = $gaps.ToArray()
    } catch {
        $result.gaps = @('invalid-workbook')
    } finally {
        if ($archive) { $archive.Dispose() }
        $stream.Dispose()
    }
    $result
}
