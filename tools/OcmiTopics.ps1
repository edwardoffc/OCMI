# The caller checks the enabled binding and holds the store lock.
function Assert-OcmiVacantItem($Path) {
    $full = Assert-OcmiPath $Path
    $parent = [IO.Path]::GetDirectoryName($full)
    if ([IO.Directory]::Exists($parent)) {
        foreach ($existing in [IO.Directory]::EnumerateFileSystemEntries($parent)) {
            if ($existing.Normalize() -eq $full.Normalize()) { throw "Occupied destination: $Path" }
        }
    }
}

function Write-OcmiNewText($Path, $Text) {
    $file = Assert-OcmiPath $Path
    $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
    $stream = [IO.File]::Open((Assert-OcmiPath $file), 'CreateNew', 'Write', 'None')
    try { $stream.Write([Text.Encoding]::UTF8.GetBytes("$Text`n")) }
    finally { $stream.Dispose() }
}

function Invoke-OcmiTopic {
    param(
        $Root, $Store,
        [ValidateSet('Create','Find','Archive','Restore','Promote','Split')] [string]$Mode,
        [string]$Kind, [string]$Name, [string]$ItemId, [string[]]$Files, [string]$LinkId,
        $Release
    )
    $ru = $Store.language -eq 'ru'
    $sections = $Store.sections
    $archive = "$($sections.archive)/"
    if ($Mode -eq 'Find') {
        if (!$ItemId -and [string]::IsNullOrWhiteSpace($Name)) { throw 'Specify a name or ID.' }
        $found = @($Store.items | Where-Object {
            (!$Kind -or $_.kind -eq $Kind) -and (
                ($ItemId -and $_.id -eq $ItemId) -or
                (!$ItemId -and !$_.path.StartsWith($archive) -and
                    $_.path.Split('/')[-1].Normalize().Contains($Name.Normalize(), [StringComparison]::OrdinalIgnoreCase))
            )
        })
        if (!$found.Count -and !$Kind -and !$ItemId) {
            $tree=Get-OcmiFolderTree $Root -MetadataOnly
            $matches=@($tree.files.psbase.Keys | Where-Object {
                $_ -cnotin '.ocmi/store.json','AGENTS.md','README.md' -and
                $_.Split('/')[-1].Normalize().Contains($Name.Normalize(),[StringComparison]::OrdinalIgnoreCase)
            })
            if ($matches.Count) { return [pscustomobject]@{status='files';paths=$matches} }
        }
        if (!$found.Count) { throw 'Item not found.' }
        if ($found.Count -gt 1) { throw "Ambiguous name. Choose an ID: $($found.id -join ', ')" }
        return [pscustomobject]@{status='found'; itemId=$found[0].id; path=$found[0].path}
    }

    if ($Mode -ne 'Create') {
        Assert-OcmiId $ItemId
        $item = $Store.items | Where-Object { $_.id -eq $ItemId }
        if (!$item) { throw 'Unknown item ID.' }
        $old = Assert-OcmiPath "$Root/$($item.path)"
        if ($item.path.StartsWith($archive) -ne ($Mode -eq 'Restore')) { throw 'Wrong archive state.' }
        $null = @(Get-OcmiItemFiles $old)
    }
    $changed = @()
    if ($Mode -in 'Archive','Restore') {
        $relative = $Mode -eq 'Archive' ? $archive + $item.path : $item.path.Substring($archive.Length)
        if ($Store.items | Where-Object { $_.path.Normalize() -eq $relative.Normalize() }) { throw 'Occupied destination in store.' }
        $dest = Assert-OcmiPath "$Root/$relative"
        Assert-OcmiVacantItem $dest
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        [IO.Directory]::Move($old, $dest)
        $item.path = $relative
    } else {
        if ($Mode -in 'Promote','Split') {
            if ($item.kind -ne 'topic') { throw 'Select an active topic.' }
            $Kind = 'project'
            if (!$Name -and $Mode -eq 'Promote') { $Name = $item.path.Split('/')[-1] }
        }
        if ($Kind -notin 'topic','project','task','material' -or [string]::IsNullOrWhiteSpace($Name) -or
            $Name -match '^\.|[/\\]' -or $Name.Trim() -cne $Name) { throw 'Specify a kind and one valid name.' }
        $Kind = $Kind.ToLowerInvariant()
        $relative = "$($sections[$Kind + 's'])/$Name"
        if ($Store.items | Where-Object { $_.path.Normalize() -eq $relative.Normalize() }) { throw 'Occupied destination in store.' }
        $dest = Assert-OcmiPath "$Root/$relative"
        Assert-OcmiVacantItem $dest
        if ($LinkId) {
            Assert-OcmiId $LinkId
            if ($Mode -ne 'Create' -or !($Store.items | Where-Object { $_.id -eq $LinkId })) {
                throw 'Create requires an existing link target.'
            }
        }
        $id = $Mode -eq 'Promote' ? $item.id : [guid]::NewGuid().ToString()
        $docs = [ordered]@{}
        $entry = $ru ?
            'Сначала проверьте включение личной памяти и привязку через AGENTS.md родительского хранилища 00_OCMI Sync. Без них работайте только с явно указанными файлами и остановитесь. Используйте только проверенные навыки выбранного дома в рамках текущего разрешения. Учитывайте локальные настройки проекта.' :
            'First check personal opt-in and binding through AGENTS.md at the enclosing 00_OCMI Sync root. Otherwise work only on explicitly named files and stop. Use only verified skills from the selected home within current permissions. Respect local project overrides.'
        if ($Kind -eq 'topic') {
            $route = $ru ?
                'Откройте CONTINUATION.md. Учитывайте STOP. Исключите работу, переданную проектам по записям PROJECTS/. Храните редактируемые результаты рядом с FACTS.md.' :
                'Read CONTINUATION.md. Respect STOP. Exclude work transferred to projects listed in PROJECTS/. Keep editable results beside FACTS.md.'
            $docs['AGENTS.md'] = "$entry`n`n$route"
            $docs['FACTS.md'] = $ru ? '# Факты и решения' : '# Facts and decisions'
            $docs['CONTINUATION.md'] = $ru ? '# Следующий шаг' : '# Next step'
        } elseif ($Kind -eq 'project') {
            if (!$Release) { throw 'Project requires the selected release.' }
            $docs['.ocmi/project.json'] = [ordered]@{
                kind='project'; schemaVersion=1; projectId=$id; language=$Store.language
                mode='connected'; release=$Release; plan='.ocmi/memory/PLAN.md'; exceptions=@()
            } | ConvertTo-Json -Depth 8
            $route = $ru ?
                'Откройте [.ocmi/memory/STATE.md](.ocmi/memory/STATE.md). Соблюдайте STOP. Единственная очередь в PLAN.md.' :
                'Read [.ocmi/memory/STATE.md](.ocmi/memory/STATE.md). Honor STOP. PLAN.md is the only queue.'
            $docs['AGENTS.md'] = "$entry`n`n$route"
            $state = $ru ? '[Очередь PLAN](PLAN.md#план-проекта) пуста.' : 'The [queue](PLAN.md#project-plan) is empty.'
            $plan = $ru ?
                "# План проекта`n`nОчередь пуста. Перед добавлением первого согласованного результата прочитайте правила планирования выбранной базы." :
                "# Project plan`n`nThe queue is empty. Follow the selected base's planning rules before adding the first agreed outcome."
            if ($Mode -ne 'Create') {
                $state = $ru ? 'Далее [TASK-001](PLAN.md#task-001).' : 'Next [TASK-001](PLAN.md#task-001).'
                $plan = "# TASK-001`n`n" + ($ru ?
                    'Проверьте STOP, решения и незавершённую работу в [истории](../../HISTORY.md). Продолжайте только в согласованных границах.' :
                    'Review STOP, decisions and pending work in [history](../../HISTORY.md). Resume only within the agreed scope.')
            }
            $docs['.ocmi/memory/DECISIONS.md'] = $ru ? '# Решения' : '# Decisions'
            if ($Mode -eq 'Promote') {
                $plan += $ru ?
                    "`n`nСм. [прежние правила](../../TOPIC-RULES.md) и [факты](../../FACTS.md). Исключите ранее переданную работу из PROJECTS/." :
                    "`n`nSee [former rules](../../TOPIC-RULES.md) and [facts](../../FACTS.md). Exclude earlier transfers listed in PROJECTS/."
            } elseif ($Mode -eq 'Split') {
                if (!$Files) { throw 'Select files to transfer.' }
                $scope = $Files -join "`n- "
                $context = [IO.File]::ReadAllText((Assert-OcmiPath "$old/CONTINUATION.md"))
                $note = $ru ?
                    "Только указанные файлы из темы $ItemId. Сохраните STOP. Остальное ниже относится к истории темы." :
                    "Only the listed files from topic $ItemId. Preserve STOP. The text below the list is topic history."
                $docs['HISTORY.md'] = "$note`n`n- $scope`n`n$context"
                $plan += "`n`nOCMI Sync ID $ItemId (FACTS.md)`n`n- $scope"
            }
            $docs['.ocmi/memory/PLAN.md'] = $plan
            $docs['.ocmi/memory/STATE.md'] = "# $Name`n`n$state"
        } else {
            $docs['README.md'] = "# $Name"
        }
        if ($LinkId) { $docs['LINKS.md'] = "- OCMI Sync ID $LinkId" }

        if ($Mode -eq 'Promote') {
            foreach ($file in 'AGENTS.md','CONTINUATION.md','FACTS.md') {
                if (![IO.File]::Exists((Assert-OcmiPath "$old/$file"))) { throw 'Incomplete topic.' }
            }
            foreach ($file in 'HISTORY.md','TOPIC-RULES.md','.ocmi/project.json','.ocmi/memory') { Assert-OcmiVacantItem "$old/$file" }
            $facts=$null
            if (Test-Path -LiteralPath "$old/.ocmi") {
                $children=@([IO.Directory]::GetFileSystemEntries("$old/.ocmi"))
                if ($children.Count -ne 1 -or [IO.Path]::GetFileName($children[0]) -cne 'facts.json') {
                    throw 'Review existing private metadata before promotion.'
                }
                $facts=Read-OcmiRecord $children[0] facts 'itemId records'
                if ($facts.itemId -cne $id -or $facts.records -isnot [array]) { throw 'Wrong fact owner.' }
                foreach ($fact in $facts.records) {
                    if ($fact.candidate.scope -cne 'topic') { throw 'Unexpected fact scope.' }
                    $fact.candidate.scope='project'
                }
            }
            $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            [IO.Directory]::Move($old, $dest)
            [IO.File]::Move("$dest/AGENTS.md", "$dest/TOPIC-RULES.md")
            [IO.File]::Move("$dest/CONTINUATION.md", "$dest/HISTORY.md")
            if ($facts) { Write-OcmiRecord "$dest/.ocmi/facts.json" $facts }
            $item.kind = 'project'
            $item.path = $relative
        } elseif ($Mode -eq 'Split') {
            $seen = @{}
            foreach ($file in $Files) {
                if (!$file -or $file -match '\\|^/|/$|^(AGENTS\.md|HISTORY\.md|FACTS\.md|CONTINUATION\.md|LINKS\.md|PROJECTS|\.ocmi)(/|$)' -or
                    $seen.ContainsKey($file.Normalize()) -or ![IO.File]::Exists((Assert-OcmiPath "$old/$file"))) {
                    throw 'Select distinct editable topic files.'
                }
                $seen[$file.Normalize()] = $true
            }
            Assert-OcmiVacantItem "$old/PROJECTS/$id.md"
            foreach ($file in $Files) {
                $target = Assert-OcmiPath "$dest/$file"
                $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
                [IO.File]::Copy((Assert-OcmiPath "$old/$file"), $target, $false)
            }
            Write-OcmiNewText "$old/PROJECTS/$id.md" "OCMI Sync ID $id (.ocmi/memory/STATE.md)`n`n- $scope"
            $changed += $item.id
        }
        foreach ($file in $docs.Keys) { Write-OcmiNewText "$dest/$file" $docs[$file] }
        if ($Mode -ne 'Promote') {
            $item = [ordered]@{id=$id; kind=$Kind; path=$relative; revision=0; files=@()}
            $Store.items += $item
        }
    }
    Save-OcmiStore -Root $Root -Store $Store -ChangedId ($changed + $item.id)
    return [pscustomobject]@{status='ok'; itemId=$item.id; path=$item.path}
}
