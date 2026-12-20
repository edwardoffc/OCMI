#Requires -Version 7.0
# Explicit candidates only. Do not pass a transcript or arbitrary classified text on the command line.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$HomePath,
    [Parameter(Mandatory)][ValidateSet('Remember','Review','Correct','Forget','Search','Summary')][string]$Mode,
    [ValidateSet('topic','project','personal','common')][string]$Scope='personal',
    [string]$ItemId,[string]$FactId,[string]$Query,[Collections.IDictionary]$Candidate,[switch]$NoSave
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/OcmiPaths.ps1"
. "$PSScriptRoot/OcmiBinding.ps1"
. "$PSScriptRoot/OcmiStore.ps1"
. "$PSScriptRoot/OcmiFactPolicy.ps1"

function Write-Outcome($status,$id=$null) {
    $result=[ordered]@{status=$status;id=$id}
    if ($status -eq 'forgotten') { $result.excluded=@('clientHistory','offlineDevices','independentBackups','userFiles') }
    ConvertTo-Json $result -Compress
}
function Save-CommonView($Binding,$Rows) {
    $file=Assert-OcmiPath "$HomePath\config\preferences.json"
    $values=[ordered]@{}
    if ([IO.File]::Exists($file)) {
        $current=Read-OcmiRecord $file preferences 'scope ownerId values'
        if ($current.ownerId -cne $Binding.Settings.homeId -or $current.scope -cne 'common') { throw 'Wrong projection.' }
        $values=$current.values
    }
    if ($Mode -eq 'Forget') { $values.Remove($prior.candidate.key) }
    foreach ($row in $Rows) { $values[$row.candidate.key]=$row.candidate.value }
    Write-OcmiRecord $file ([ordered]@{kind='preferences';schemaVersion=1;scope='common'
        ownerId=$Binding.Settings.homeId;values=$values})
}

$write=$Mode -in 'Remember','Correct','Forget'
if ($NoSave -and $write) { Write-Outcome skip; return }
if ($Mode -in 'Remember','Correct') {
    try {
        $decision=Test-OcmiFactPolicy -Candidate $Candidate -NoSave:$NoSave
        if ($decision -cne 'accept') { Write-Outcome $decision; return }
        if ($Candidate.scope -cne $Scope) { throw 'Wrong scope.' }
    } catch { Write-Outcome forbidden; return }
}
if ($Mode -in 'Correct','Forget') { Assert-OcmiId $FactId }
$HomePath=Assert-OcmiPath $HomePath
$key=(Get-OcmiPathInfo $HomePath).Identity.ToUpperInvariant()
$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
$mutex=[Threading.Mutex]::new($false,"Global\OCMI-$hash")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked -or (Test-Path -LiteralPath (Assert-OcmiPath "$HomePath\.ocmi-operation"))) { throw 'Busy.' }
    $binding=Get-OcmiBinding $HomePath
    if ($binding.Settings.personal -cne 'enabled') { Write-Outcome disabled; return }
    Assert-OcmiWriter $binding
    $root=Assert-OcmiPath $binding.Layout.Store
    $store=Read-OcmiStore $root $binding.Machine.store.storeId
    if ($Scope -in 'topic','project') {
        Assert-OcmiId $ItemId
        $item=$store.items | Where-Object id -CEQ $ItemId
        if (!$item -or $item.kind -cne $Scope) { throw 'Wrong scope.' }
    } else {
        if ($ItemId) { throw 'Unexpected item.' }
        $profile="$($store.sections.profile)/$Scope"
        $item=$store.items | Where-Object path -CEQ $profile
        if (!$item -and $Mode -eq 'Remember') {
            $dir=Assert-OcmiPath "$root\$profile"
            if (Test-Path -LiteralPath $dir) { throw 'Occupied profile.' }
            $item=[ordered]@{id=[guid]::NewGuid().ToString();kind='profile';path=$profile
                revision=$store.revision;files=@()}
            $store.items += $item
            $null=[IO.Directory]::CreateDirectory($dir)
        }
    }
    $rows=@()
    if ($item) {
        $dir=Assert-OcmiPath "$root\$($item.path)"
        $file=Assert-OcmiPath "$dir\.ocmi\facts.json"
        if ([IO.File]::Exists($file)) {
            $record=Read-OcmiRecord $file facts 'itemId records'
            if ($record.itemId -cne $item.id -or $record.records -isnot [array]) { throw 'Wrong owner.' }
            $rows=$record.records
            $known=@{}
            foreach ($row in $rows) {
                Assert-OcmiFields $row 'id candidate'
                Assert-OcmiId $row.id
                if ($known[$row.id] -or $known[$row.candidate.key] -or
                    ($store.deletions | Where-Object id -CEQ $row.id) -or
                    $row.candidate.scope -cne $Scope -or (Test-OcmiFactPolicy -Candidate $row.candidate) -cne 'accept') {
                    throw 'Corrupt facts.'
                }
                $known[$row.id]=$true
                $known[$row.candidate.key]=$true
            }
        } elseif ($item.files | Where-Object path -CEQ '.ocmi/facts.json') { throw 'Missing facts.' }
    }
    if (!$write) {
        # Search and summaries derive from the same source. No persistent text index.
        if ($Mode -eq 'Search') {
            if ([string]::IsNullOrWhiteSpace($Query)) { throw 'Missing query.' }
            $rows=@($rows | Where-Object { $_.candidate.value.Contains($Query,'OrdinalIgnoreCase') })
        }
        if ($Mode -eq 'Summary') {
            $rows=@(foreach ($row in $rows) { [ordered]@{id=$row.id;key=$row.candidate.key;value=$row.candidate.value} })
        }
        ConvertTo-Json -InputObject $rows -Depth 8 -Compress
        return
    }
    if (!$item -or ![IO.Directory]::Exists($dir)) { throw 'Unknown item.' }
    if ($Mode -eq 'Remember') {
        $prior=$rows | Where-Object { $_.candidate.key -ceq $Candidate.key }
        if ($prior) {
            if ($prior.candidate.value -ceq $Candidate.value -and $prior.candidate.kind -ceq $Candidate.kind) {
                Write-Outcome unchanged $prior.id
                return
            }
            throw 'Use explicit correction.'
        }
        $FactId=[guid]::NewGuid().ToString()
    } else {
        $prior=$rows | Where-Object id -CEQ $FactId
        if (!$prior) { throw 'Unknown fact.' }
        if ($Mode -eq 'Correct') {
            if ($prior.candidate.key -cne $Candidate.key -or $prior.candidate.kind -cne $Candidate.kind) { throw 'Changing scope or key requires a separate choice.' }
            if ($prior.candidate.value -ceq $Candidate.value) { Write-Outcome unchanged $FactId; return }
        }
        $rows=@($rows | Where-Object id -CNE $FactId)
    }
    if ($Mode -eq 'Forget') {
        $store.deletions += [ordered]@{id=$FactId;revision=[guid]::NewGuid().ToString()}
    } else { $rows += [ordered]@{id=$FactId;candidate=$Candidate} }
    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($file))
    Write-OcmiRecord $file ([ordered]@{kind='facts';schemaVersion=1;itemId=$item.id;records=$rows})
    if ($Scope -eq 'common') { Save-CommonView $binding $rows }
    Save-OcmiStore -Root $root -Store $store -ChangedId $item.id
    Write-Outcome ($Mode -eq 'Forget' ? 'forgotten' : 'saved') $FactId
} catch {
    throw 'Review the selected memory scope, current fact ID and inventory before retrying. No candidate content is logged.'
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
