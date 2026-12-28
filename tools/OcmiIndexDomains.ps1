#Requires -Version 7.0
# Optional local files only. Verify the effective selection, never invoke an add-on,
# access a provider, fetch a URL, evaluate a formula or follow an external schema.
function Get-OcmiIndexDomains($Context,[hashtable]$Sources) {
    $permitted=[ordered]@{}
    $gaps=[Collections.Generic.List[object]]::new()
    $verified=@{}
    foreach ($relative in @($Sources.Keys | Sort-Object)) {
        $path=ConvertTo-OcmiIndexRelative $Context.project $relative
        if (!(Test-OcmiIndexAllowed $Context $path)) { throw 'Requested domain source is outside the permitted scope.' }
        $addon=switch -Regex ($path) {
            '\.xlsx$' {'office'}
            '\.(openapi|schema)\.json$' {'application-architecture-data'}
            '\.(design|figma)\.json$' {'product-design-figma'}
            default {throw 'Unsupported domain filename.'}
        }
        $expected=$Sources[$relative]
        if ($expected -isnot [string] -or $expected -notmatch '^[A-Za-z0-9_.-]{1,100}$' -or
            ($addon -eq 'product-design-figma' -and $expected -eq 'local') -or
            ($addon -ne 'product-design-figma' -and $expected -ne 'local')) { throw 'Supply local or the expected design revision.' }
        if (!$verified.ContainsKey($addon)) {
            $argsVerify=@{Mode='Verify';Id=$addon;HomePath=$Context.home}
            if ($Context.mode -eq 'connected') { $argsVerify.ProjectPath=$Context.project }
            try {
                $answer=@(& "$PSScriptRoot/Invoke-OcmiLibrary.ps1" @argsVerify | ConvertFrom-Json)
                if ($answer.Count -eq 1 -and $answer[0].status -ceq 'verified' -and
                    $answer[0].id -ceq $addon -and $answer[0].language -ceq $Context.language) {
                    $verified[$addon]=$answer[0]
                } else { $verified[$addon]=$null }
            } catch { $verified[$addon]=$null }
        }
        $active=$verified[$addon]
        if (!$active) {
            $gaps.Add(@{path=$path;state='unverified-or-disabled-addon'})
            continue
        }
        $permitted[$path]=[ordered]@{addon=$addon;generation=$active.generation;source=$active.source
            version=$active.version;revision=$expected;access='local-only'}
    }
    $key=if ($permitted.Count) {
        Get-OcmiIndexDigest ([Text.Encoding]::UTF8.GetBytes(($permitted|ConvertTo-Json -Compress -Depth 6)))
    } else { '' }
    [ordered]@{key=$key;files=@($permitted.Keys);sources=$permitted;gaps=$gaps.ToArray()}
}

function Read-OcmiIndexDesign($Document, [string]$Revision) {
    if ($Document.version -isnot [string] -or $Document.version -cne $Revision) { throw 'stale-design-revision' }
    if ($Document.document.type -cne 'DOCUMENT') { throw 'unsupported-design-export' }
    $pending=[Collections.Generic.Stack[object]]::new()
    $pending.Push($Document.document)
    $nodes=@{}
    $edges=[Collections.Generic.List[object]]::new()
    $gaps=[Collections.Generic.List[string]]::new()
    while ($pending.Count) {
        $node=$pending.Pop()
        if ($nodes.Count -ge 5000 -or $node.id -isnot [string] -or $node.id -cnotmatch '^\d{1,16}:\d{1,16}$' -or
            $nodes.ContainsKey($node.id) -or $node.type -cnotmatch '^[A-Z_]{2,40}$') {
            throw 'unsupported-or-duplicate-design-node'
        }
        $nodes[$node.id]=$node.type
        if ($node.type -eq 'INSTANCE') {
            if ($node.componentId -cmatch '^\d{1,16}:\d{1,16}$') {
                $edges.Add([ordered]@{source=$node.id;target=$node.componentId;kind='instance'})
            } else { $gaps.Add('unknown-component') }
        }
        foreach ($child in $node.children) { $pending.Push($child) }
    }
    $confirmed=foreach ($edge in $edges) {
        if ($nodes[$edge.target] -eq 'COMPONENT') { $edge }
        else { $gaps.Add('external-or-missing-component') }
    }
    [ordered]@{kind='design';revision=$Revision;external='unverified';nodes=$nodes
        references=@($confirmed | Where-Object {$_});gaps=$gaps.ToArray()}
}

function Read-OcmiIndexApi($Document) {
    if ($Document.openapi -notmatch '^3\.[01]\.' -or $Document.paths -isnot [Collections.IDictionary]) {
        throw 'unsupported-api-format'
    }
    $operations=@{}
    $references=[Collections.Generic.List[object]]::new()
    $gaps=[Collections.Generic.List[string]]::new()
    foreach ($route in $Document.paths.Keys) {
        $endpoint=$Document.paths[$route]
        foreach ($method in $endpoint.Keys) {
            if ($method -notin 'get','put','post','delete','patch','options','head','trace') { continue }
            $operation=$endpoint[$method]
            $id=$operation.operationId
            if (!$id -or $id -cnotmatch '^[a-zA-Z_][a-zA-Z0-9_.-]{0,127}$' -or $operations.ContainsKey($id)) {
                $gaps.Add('ambiguous-operation'); continue
            }
            $operations[$id]=$operation
        }
    }
    foreach ($id in ($operations.Keys|Sort-Object)) {
        $op=$operations[$id]
        if ($op.requestBody) { $gaps.Add('request-body-not-analyzed') }
        foreach ($response in $op.responses.Values) {
            $format=$response.content.'application/json'.schema
            if (!$format) { if ($response.content -or $response.'$ref') { $gaps.Add('unsupported-response') }; continue }
            if ($format.'$ref' -cnotmatch '^#/components/schemas/([A-Za-z_][A-Za-z0-9_.-]*)$') {
                $gaps.Add('external-or-unsupported-schema'); continue
            }
            $schema=$Matches[1]
            $model=$Document.components.schemas[$schema]
            if (!$model -or $model.properties -isnot [Collections.IDictionary]) { $gaps.Add('missing-schema'); continue }
            foreach ($field in $model.properties.Keys) {
                if ($field -notmatch '^[a-z_][a-z0-9_-]{0,127}$') { $gaps.Add('unsupported-field'); continue }
                $references.Add([ordered]@{source=$id;target="$schema.$field";kind='produces'})
                if ($model.properties[$field].'$ref' -or $model.properties[$field].type -in 'array','object') {
                    $gaps.Add('nested-schema-not-expanded')
                }
            }
            foreach ($link in $response.links.Values) {
                $consumer=$link.operationId
                if (!$consumer -or !$operations.ContainsKey($consumer)) { $gaps.Add('unknown-consumer');continue }
                foreach ($parameter in $link.parameters.Keys) {
                    if ($link.parameters[$parameter] -cnotmatch '^\$response\.body#/([a-zA-Z_][a-zA-Z0-9_-]{0,127})$') {
                        $gaps.Add('unsupported-link-expression');continue
                    }
                    $field=$Matches[1]
                    if ($field -cnotin $model.properties.Keys) { $gaps.Add("missing-field:$schema.$field"); continue }
                    if ($parameter -cnotin @($operations[$consumer].parameters.name)) { $gaps.Add('missing-parameter');continue }
                    $references.Add([ordered]@{source=$consumer;target="$schema.$field";kind='consumes';parameter=$parameter})
                }
            }
        }
    }
    [ordered]@{kind='openapi';references=$references.ToArray();gaps=$gaps.ToArray()}
}

function Get-OcmiIndexDomainRecord([string]$Path,[byte[]]$Bytes,[string]$Revision) {
    if ($Path -match '\.xlsx$') { return Get-OcmiIndexWorkbook $Bytes }
    $json=[Text.UTF8Encoding]::new($false,$true).GetString($Bytes).TrimStart([char]0xfeff)
    # Parse plain local JSON without running object constructors or resolving URLs.
    $document=ConvertFrom-Json -InputObject $json -Depth 48 -AsHashtable
    if ($Path -match '\.(figma|design)\.json$') { return Read-OcmiIndexDesign $document $Revision }
    if ($Path -match '\.(openapi|schema)\.json$') { return Read-OcmiIndexApi $document }
    throw 'unsupported-domain-source'
}
