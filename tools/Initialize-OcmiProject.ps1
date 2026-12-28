#Requires -Version 7.0
# Initialize an existing project directory. Registration is a separate, retryable step.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ProjectPath,
    [Parameter(Mandatory)][string]$Delivery,
    [Parameter(Mandatory)][ValidateSet('en','ru')][string]$Language,
    [string]$HomePath, [switch]$Autonomous,
    [string]$QueueId, [string]$QueuePath
)
$ErrorActionPreference = 'Stop'
$encoding = [Text.UTF8Encoding]::new($false,$true)
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
. "$PSScriptRoot/OcmiDelivery.ps1"

function Write-NewText($file,$text) {
    $stream = [IO.File]::Open((Assert-OcmiPath $file),'CreateNew','Write','None')
    try { $stream.Write([Text.Encoding]::UTF8.GetBytes($text)) } finally { $stream.Dispose() }
}
$project = Assert-OcmiPath $ProjectPath
$Delivery = Assert-OcmiPath $Delivery
$Language = $Language.ToLowerInvariant()
if (![IO.Directory]::Exists($project) -or ([bool]$HomePath -eq [bool]$Autonomous)) {
    throw 'Choose an existing project and either HomePath or Autonomous.'
}
if ([bool]$QueueId -ne [bool]$QueuePath -or ($Autonomous -and $QueueId)) {
    throw 'Shared continuation needs a connected home, QueueId and QueuePath.'
}
if ($QueueId) {
    Assert-OcmiId $QueueId
    $QueuePath = Assert-OcmiPath $QueuePath
    $check = & "$PSScriptRoot/Test-OcmiMemoryLink.ps1" -ProjectPath $project -SharedContinuation $QueuePath -AsObject
    if ($check.route.status -ne 'verified') { throw $check.route.detail }
}
$system = "$project\.ocmi\system"
if ($Autonomous) {
    $null = Resolve-OcmiLayout -HomePath $project -SourcePath $Delivery
    $HomePath = $system
} else {
    $HomePath = Assert-OcmiPath $HomePath
    $null = Resolve-OcmiLayout -HomePath $HomePath -ProjectPath $project -SourcePath $Delivery
    $binding = Get-OcmiBinding $HomePath
    if ($binding.Settings.language -cne $Language -or (Test-Path -LiteralPath "$HomePath\.ocmi-operation")) {
        throw 'Wrong language or pending home operation.'
    }
    foreach ($reserved in @($binding.Layout.Store,$binding.Layout.ToolData,$binding.Layout.Backup) + @($binding.Machine.projects | ForEach-Object { $_.path })) {
        if (!$reserved) { continue }
        $a = $reserved.Normalize() + '\'
        $b = $project.Normalize() + '\'
        if ($a.StartsWith($b,'OrdinalIgnoreCase') -or $b.StartsWith($a,'OrdinalIgnoreCase')) {
            throw 'Project overlaps a reserved path.'
        }
    }
}
foreach ($file in 'AGENTS.md','.ocmi') {
    if (Test-Path -LiteralPath (Assert-OcmiPath "$project\$file")) {
        throw 'Existing rules or memory require preserving adoption. No changes made.'
    }
}
# Offer a deeper pass only at this one-time transition. No project text is read here.
$existing = $false
foreach ($candidate in [IO.Directory]::EnumerateFileSystemEntries($project)) {
    if ([IO.Path]::GetFileName($candidate) -notin '.git','.gitignore','.gitattributes','.ocmi') { $existing=$true;break }
}
$package = Open-OcmiDelivery $Delivery $PSCommandPath
try {
    $entries = $package.entries
    $release = $package.release
    if ($release.version -cne '0.2.3' -or $release.tag -cne 'v0.2.3') { throw 'Expected OCMI 0.2.3.' }
    $identity = [ordered]@{version=$release.version;tag=$release.tag
        sourceCommit=$release.sourceCommit.ToLowerInvariant();sha256=$release.sha256.ToLowerInvariant()}
    if (!$Autonomous) { Assert-OcmiIdentity $binding.Settings.release $identity }
    $prefix = if ($Language -eq 'ru') {'locales/ru/'} else {''}
    $entry = Read-Text ((Get-ArchiveEntry ($prefix+'templates/base/project.md')).Open())
    if ($QueueId) {
        $plan = @{queueId=$QueueId}
        $pointer = if ($Language -eq 'ru') {
            'Сверьте ID общей очереди с привязкой выбранного дома. Откройте STATE.md и PLAN.md этой очереди. Без привязки не возобновляйте работу.'
        } else {
            'Resolve the shared queue ID through the selected home. Open its STATE.md and PLAN.md. Do not resume without that binding.'
        }
    } else {
        $plan = '.ocmi/memory/PLAN.md'
        $pointer = '[STATE](.ocmi/memory/STATE.md) · [PLAN](.ocmi/memory/PLAN.md)'
        $state = Read-Text ((Get-ArchiveEntry ($prefix+'templates/project/STATE.md')).Open())
        $empty = Read-Text ((Get-ArchiveEntry ($prefix+'templates/base/empty.md')).Open())
    }
    $entry = $entry.Replace('{{queue}}',$pointer)
    $record = [ordered]@{kind='project';schemaVersion=1;projectId=[guid]::NewGuid().ToString()
        mode=($Autonomous ? 'autonomous' : 'connected');language=$Language;release=$identity;plan=$plan;exceptions=@()}
} finally { $package.zip.Dispose() }

$private = Assert-OcmiPath "$project\.ocmi"
$null = [IO.Directory]::CreateDirectory("$private\skills")
if ($Autonomous) {
    $install = & "$PSScriptRoot/Invoke-OcmiBase.ps1" -Mode Install -Delivery $Delivery -Language $Language -HomePath $system | ConvertFrom-Json
    if ($install.status -ne 'verified') { throw 'Local installation requires verification.' }
}
$null = [IO.Directory]::CreateDirectory("$private\memory")
if (!$QueueId) {
    Write-NewText "$private\memory\STATE.md" $state
    Write-NewText "$private\memory\PLAN.md" $empty
}
Write-NewText "$private\project.json" ($record | ConvertTo-Json -Depth 8)
Write-NewText "$project\AGENTS.md" $entry
$check = & "$PSScriptRoot/Test-OcmiMemoryLink.ps1" -ProjectPath $project -SharedContinuation $QueuePath -AsObject
if ($check.route.status -ne 'verified' -or $check.entry.status -ne 'verified') {
    throw "Review the created project. $($check.route.detail) $($check.entry.detail)"
}
[ordered]@{status=($Autonomous ? 'verified' : 'registrationRequired');projectId=$record.projectId
    mode=$record.mode;plan=$record.plan
    indexing=if ($existing) { 'map-existing-once' } else { 'grow' }
    offer=if ($existing -and $Language -eq 'ru') {
        'Могу сейчас разобрать остальные доступные файлы и связи. Это облегчит дальнейший поиск, но займёт дополнительное время и часть лимита агента. Если отложить, буду расширять охват по ходу работы. Пройти весь проект сейчас?'
    } elseif ($existing) {
        'I can map the remaining permitted files and dependencies now. That can help later searches and takes additional time and agent usage. Otherwise I will extend coverage as we work. Run the full pass now?'
    } else { $null }
} | ConvertTo-Json -Compress
