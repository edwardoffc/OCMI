#Requires -Version 7.0
function Get-OcmiTransferHash($Value) {
    $json=ConvertTo-Json -InputObject $Value -Depth 32 -Compress
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($json))).ToLowerInvariant()
}

function Resolve-OcmiTransferPath($Binding,$Path) {
    $layout=Resolve-OcmiLayout -HomePath $Binding.Layout.Home -StorePath $Path -Personal
    $place=$layout.Store
    $identity=$place.Normalize()+'\'
    foreach ($other in @($Binding.Layout.ToolData,$Binding.Layout.Backup)+@($Binding.Machine.projects | ForEach-Object path)+@($Binding.Machine.queues | ForEach-Object path)) {
        if (!$other) { continue }
        $prefix=$other.Normalize()+'\'
        if ($prefix.StartsWith($identity,'OrdinalIgnoreCase') -or $identity.StartsWith($prefix,'OrdinalIgnoreCase')) {
            throw 'Transfer path conflicts with a device binding.'
        }
    }
    return $place
}

function Get-OcmiSnapshot($Root,$Binding,$ExpectedId) {
    $store=Read-OcmiStore $Root $ExpectedId
    $files=@(Get-OcmiPortableInventory $Root $store)
    $type=if ($store.language -ceq $Binding.Settings.language) { 'store' } else { 'other' }
    foreach ($file in 'AGENTS.md','README.md') {
        $template=Assert-OcmiPath "$($Binding.Layout.Base)\templates\$type\$file"
        if (($files | Where-Object path -CEQ $file).sha256 -ine (Get-FileHash -LiteralPath $template).Hash) {
            throw 'Untrusted store entry. Inspect outside the active workspace.'
        }
    }
    $seen=@{}
    foreach ($id in @($store.items | ForEach-Object id)+@($store.deletions | ForEach-Object id)) { $seen[$id]=$true }
    foreach ($item in $store.items) {
        $dir=Assert-OcmiPath "$Root\$($item.path)"
        $required=switch ($item.kind) {
            topic {'AGENTS.md','CONTINUATION.md','FACTS.md'}
            project {'AGENTS.md','.ocmi/project.json','.ocmi/memory/STATE.md','.ocmi/memory/PLAN.md'}
            profile {'.ocmi/facts.json'}
            default {'README.md'}
        }
        foreach ($name in $required) {
            if ($name -cnotin $item.files.path) { throw 'Missing required personal material.' }
        }
        if ($item.kind -eq 'project') {
            $context=@{release=$Binding.Settings.release;language=$store.language}
            $project=Read-OcmiConnectedProject $dir $item.id $context
            if ($project.plan -isnot [string]) { throw 'Unresolved external queue.' }
        }
        if ($item.files | Where-Object path -CEQ '.ocmi/facts.json') {
            $record=Read-OcmiRecord "$dir\.ocmi\facts.json" facts 'itemId records'
            if ($record.itemId -cne $item.id -or $record.records -isnot [array]) { throw 'Invalid fact owner.' }
            $scope=if ($item.kind -eq 'profile') { $item.path.Split('/')[-1] } else { $item.kind }
            $keys=@{}
            foreach ($row in $record.records) {
                Assert-OcmiFields $row 'id candidate'
                Assert-OcmiId $row.id
                if ($seen[$row.id] -or (Test-OcmiFactPolicy $row.candidate) -cne 'accept' -or
                    $keys[$row.candidate.key] -or $row.candidate.scope -cne $scope) { throw 'Invalid or forgotten fact.' }
                $seen[$row.id]=$true
                $keys[$row.candidate.key]=$true
            }
        }
    }
    $again=Read-OcmiStore $Root $store.storeId
    if ((Get-OcmiTransferHash $store) -cne (Get-OcmiTransferHash $again)) { throw 'Store changed during review.' }
    [ordered]@{store=$store;files=$files;hash=(Get-OcmiTransferHash $files)}
}

function Save-OcmiCommonState($Binding,$Snapshot) {
    $path=Assert-OcmiPath "$($Binding.Layout.Config)\handoff.json"
    $record=[ordered]@{kind='handoff';schemaVersion=1;homeId=$Binding.Settings.homeId
        hash=$Snapshot.hash;store=$Snapshot.store}
    if ([IO.File]::Exists($path)) {
        $old=Read-OcmiRecord $path handoff 'homeId hash store'
        if ($old.homeId -cne $record.homeId -or $old.store.storeId -cne $record.store.storeId) { throw 'Wrong common inventory.' }
        if ($old.hash -ceq $record.hash) { return }
        throw 'Retain the last agreed inventory until both devices confirm the next one.'
    }
    Write-OcmiRecord $path $record -Create
}
