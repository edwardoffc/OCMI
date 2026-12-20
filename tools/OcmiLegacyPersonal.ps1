#Requires -Version 7.0
# Caller owns the migration lock and supplies a fresh, isolated Sync stage.
function Convert-OcmiLegacyPersonal($LegacyRoot,$Destination,$Language,$Release,$Exceptions) {
    $LegacyRoot=Assert-OcmiPath $LegacyRoot
    $Destination=Assert-OcmiPath $Destination
    if (("$Destination\").StartsWith("$LegacyRoot\",'OrdinalIgnoreCase') -or
        ("$LegacyRoot\").StartsWith("$Destination\",'OrdinalIgnoreCase')) { throw 'Overlapping personal roots.' }
    $store=Read-OcmiStore $Destination
    if ($store.items.Count -or $store.language -cne $Language) { throw 'Expected empty personal stage in selected language.' }
    $held=[Collections.Generic.List[string]]::new()
    $mapping=[Collections.Generic.List[object]]::new()
    $paths=[ordered]@{}
    $projects=@{}
    $utf8=[Text.UTF8Encoding]::new($false,$true)
    $ru=$Language -ceq 'ru'

    function Get-LegacyChildren($Folder) {
        $children=[IO.Directory]::GetFileSystemEntries($Folder)
        [array]::Sort($children,[StringComparer]::Ordinal)
        foreach ($child in $children) { Assert-OcmiPath $child }
    }

    function Add-LegacyItem($Kind,$Source,$Name) {
        $target="$($store.sections[$Kind+'s'])/$Name"
        $id=Get-OcmiMigrationId "$Kind|$LegacyRoot\$($Source.Replace('/','\'))"
        $mapping.Add([ordered]@{source=$Source;target=$target;id=$id;kind=$Kind})
    }

    function Add-LegacyFiles($Folder,$Target,$Kind,$Prefix='') {
        foreach ($file in Get-LegacyChildren $Folder) {
            $name=[IO.Path]::GetFileName($file)
            $rel=$Prefix+$name
            $source=[IO.Path]::GetRelativePath($LegacyRoot,$file).Replace('\','/')
            if ([IO.Directory]::Exists($file)) {
                if ($Kind -eq 'material' -or ($Kind -eq 'project' -and $rel -cin '.ocmi','.ocmi/memory','.ocmi/skills') -or
                    ($Kind -eq 'project' -and $rel -cmatch '^\.ocmi/skills/[^.]') -or
                    $rel -cmatch '^\.ocmi/memory/[^.]' -or
                    $rel -match '^(materials|results|history|projects|deliverables)(/|$)') {
                    if ($Kind -eq 'topic' -and $rel -eq 'materials') {
                        $topicName=[IO.Path]::GetFileName($Folder)
                        $before=$paths.Count
                        Add-LegacyFiles $file "$($store.sections.materials)/$topicName" material
                        if ($paths.Count -gt $before) { Add-LegacyItem material $source $topicName }
                    } else {
                        Add-LegacyFiles $file $Target $Kind "$rel/"
                    }
                } else { $held.Add($source) }
            } elseif ($rel -match '\.(md|txt|csv|docx|xlsx|pptx)$' -and
                ($rel -notmatch '^\.ocmi/' -or $rel -cmatch '^\.ocmi/(memory|skills)/.+\.md$')) {
                $paths.Add($source,"$Target/$rel")
            } else { $held.Add($source) }
        }
    }

    foreach ($entry in Get-LegacyChildren $LegacyRoot) {
        $name=[IO.Path]::GetFileName($entry)
        if (![IO.Directory]::Exists($entry) -or $name.StartsWith('.')) { $held.Add($name); continue }
        if ($name -eq '10-projects') {
            foreach ($dir in Get-LegacyChildren $entry) {
                $leaf=[IO.Path]::GetFileName($dir)
                $source="$name/$leaf"
                if (![IO.Directory]::Exists($dir) -or $leaf.StartsWith('.')) { $held.Add($source); continue }
                $receipt=Assert-OcmiPath "$dir/.ocmi/system/project-install.json"
                if (![IO.File]::Exists($receipt)) { $held.Add($source); continue }
                $record=Read-OcmiJson ([IO.File]::ReadAllBytes($receipt))
                if ($record.sharedContinuation -or $record.version -cne '0.1.7' -or $record.language -cne $Language) {
                    throw "Review legacy project binding at $source."
                }
                $projects[$source]=$record.hashes['AGENTS.md']
                Add-LegacyItem project $source $leaf
                Add-LegacyFiles $dir "$($store.sections.projects)/$leaf" project
            }
        } elseif ([IO.File]::Exists((Assert-OcmiPath "$entry/FACTS.md")) -and
            [IO.File]::Exists((Assert-OcmiPath "$entry/CONTINUATION.md")) -and
            [IO.File]::Exists((Assert-OcmiPath "$entry/AGENTS.md"))) {
            Add-LegacyItem topic $name $name
            Add-LegacyFiles $entry "$($store.sections.topics)/$name" topic
        } else { $held.Add($name) }
    }

    # Resolve local links only through the complete source inventory, including forward references.
    function Update-LegacyLinks($Text,$Source,$Target) {
        $pattern='(?m)(?:\]\(\s*|^ {0,3}\[[^\]\r\n]+\]:[ \t]*)([^)\r\n]+)'
        [regex]::Replace($Text,$pattern,[Text.RegularExpressions.MatchEvaluator]{
            param($m)
            $url=($m.Groups[1].Value.Trim() -replace '\s+["''].*["'']$','').Trim('<','>').Split('#',2)[0]
            if (!$url -or $url -match '^(https?://|mailto:)') { return $m.Value }
            $decoded=[uri]::UnescapeDataString($url)
            if ($decoded -match '^/|[:\\?]') { throw "Unsafe link in $Source." }
            $old=[IO.Path]::GetFullPath($decoded,[IO.Path]::GetDirectoryName("$LegacyRoot\$Source"))
            $key=[IO.Path]::GetRelativePath($LegacyRoot,$old).Replace('\','/')
            $new=$paths[$key]
            if ($key -eq 'AGENTS.md') { $new='AGENTS.md' }
            if (!$new) { throw "Unresolved legacy link in $Source." }
            $relative=[IO.Path]::GetRelativePath([IO.Path]::GetDirectoryName("$Destination\$Target"),"$Destination\$new").Replace('\','/')
            if ($relative -ceq $decoded) { return $m.Value }
            $relative=$relative.Replace('%','%25').Replace(' ','%20').Replace('#','%23').Replace(')','%29')
            $index=$m.Value.IndexOf($url,$m.Groups[1].Index-$m.Index,[StringComparison]::Ordinal)
            return $m.Value.Remove($index,$url.Length).Insert($index,$relative)
        })
    }

    $gate=$ru ?
        'Сначала проверьте включение личной памяти и привязку через AGENTS.md в корне OCMI Sync. Без них работайте только с явно указанными файлами. Соблюдайте STOP и местные правила.' :
        'First check personal opt-in and binding through AGENTS.md at the OCMI Sync root. Otherwise work only on explicitly named files. Respect STOP and local rules.'
    foreach ($source in $paths.Keys) {
        $target=$paths[$source]
        $from=Assert-OcmiPath "$LegacyRoot/$source"
        $to=Assert-OcmiPath "$Destination/$target"
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
        if ($source -notmatch '\.md$') { [IO.File]::Copy($from,$to,$false); continue }
        $text=$utf8.GetString([IO.File]::ReadAllBytes($from))
        if ($source -cmatch '^10-projects/[^/]+/AGENTS\.md$') {
            $folder=$source.Substring(0,$source.LastIndexOf('/'))
            $block=[regex]::Match($text,'(?s)\A\uFEFF?(<!-- ocmi-project -->\r?\n.*?\r?\n<!-- /ocmi-project -->)')
            $bytes=$utf8.GetBytes($block.Groups[1].Value.Replace("`r`n","`n"))
            if (!$block.Success -or [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)) -ine $projects[$folder] -or
                $text.Substring($block.Length) -match '<!-- /?ocmi-project -->') { throw "Review edited managed entry in $folder." }
            $route=$ru ? 'Читайте [STATE](.ocmi/memory/STATE.md). Единственная очередь в PLAN.md.' :
                'Read [STATE](.ocmi/memory/STATE.md). PLAN.md is the only queue.'
            $text=$text.Replace($block.Groups[1].Value,"$gate`n`n$route")
        } elseif ($source -cmatch '^[^/]+/AGENTS\.md$') {
            $route=$ru ? 'До записи прочитайте CONTINUATION.md.' : 'Read CONTINUATION.md before writing.'
            $text=$text.Replace('../../../skills/addons/personal-memory/selection.json','../../AGENTS.md')
            $text=$text.Replace('`../AGENTS.md`','`../../AGENTS.md`')
            $text="$gate`n`n$route`n`n$text"
        }
        $content=Update-LegacyLinks $text $source $target
        $stream=[IO.File]::Open($to,'CreateNew','Write','None')
        try { $stream.Write($utf8.GetBytes($content)) } finally { $stream.Dispose() }
    }

    foreach ($row in $mapping) {
        $dir=Assert-OcmiPath "$Destination/$($row.target)"
        if ($row.kind -eq 'material') {
            $index=Assert-OcmiPath "$dir/README.md"
            if (![IO.File]::Exists($index)) {
                $title=$ru ? '# Материалы темы' : '# Topic materials'
                $stream=[IO.File]::Open($index,'CreateNew','Write','None')
                try { $stream.Write($utf8.GetBytes("$title`n")) } finally { $stream.Dispose() }
            }
        }
        if ($row.kind -eq 'project') {
            $key=Assert-OcmiPath "$LegacyRoot/$($row.source)"
            $choices=$Exceptions[$key] ?? @()
            Assert-OcmiExceptions $choices
            Write-OcmiRecord "$dir/.ocmi/project.json" ([ordered]@{
                kind='project';schemaVersion=1;projectId=$row.id;language=$Language;mode='connected'
                release=$Release;plan='.ocmi/memory/PLAN.md';exceptions=$choices
            }) -Create
            $null=Read-OcmiConnectedProject $dir $row.id @{release=$Release;language=$Language}
            foreach ($required in 'STATE.md','PLAN.md') {
                if (![IO.File]::Exists((Assert-OcmiPath "$dir/.ocmi/memory/$required"))) { throw 'Incomplete legacy project.' }
            }
        }
        $files=@(Get-OcmiItemFiles $dir)
        $revision=Get-OcmiMigrationId "revision|$($row.id)|$(ConvertTo-Json -InputObject $files -Compress)"
        $store.items+=[ordered]@{id=$row.id;kind=$row.kind;path=$row.target;revision=$revision;files=$files}
    }
    $store.parents=@($store.revision)
    $store.revision=Get-OcmiMigrationId "store-revision|$($store.storeId)|$(($store.items | ForEach-Object revision) -join '|')"
    Assert-OcmiStore $store
    Write-OcmiRecord "$Destination/.ocmi/store.json" $store
    $null=Get-OcmiPortableInventory $Destination $store
    return [ordered]@{mapping=$mapping.ToArray();held=$held.ToArray()}
}
