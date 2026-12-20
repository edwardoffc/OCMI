function Test-OcmiFactPolicy {
    param($Candidate, [switch]$NoSave)

    if ($NoSave) { return 'skip' }
    $fields = 'kind','scope','key','value','source','confirmed','sensitive','consent'
    if ($Candidate -isnot [Collections.IDictionary] -or
        $Candidate.psbase.Count -ne $fields.Count) { return 'forbidden' }
    foreach ($field in $fields) {
        if ($field -cnotin $Candidate.psbase.Keys) { return 'forbidden' }
        if ($field -in 'confirmed','sensitive','consent') {
            if ($Candidate[$field] -isnot [bool]) { return 'forbidden' }
        } elseif ($Candidate[$field] -isnot [string]) { return 'forbidden' }
    }

    if ($Candidate.kind -ceq 'secret') { return 'forbidden' }
    if ($Candidate.kind -cin 'question','guess' -or !$Candidate.confirmed) { return 'skip' }
    $id = [guid]::Empty
    $key = $Candidate.key
    $value = $Candidate.value
    if ($Candidate.kind -cnotin 'decision','preference','ongoing' -or
        $Candidate.scope -cnotin 'topic','project','personal','common' -or
        $key -cnotmatch '\A[A-Za-z][A-Za-z0-9_-]{0,47}\z' -or
        $value.Length -lt 1 -or $value.Length -gt 256 -or $value.Trim() -cne $value -or
        $value -match '[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]' -or
        $Candidate.source.Length -ne 36 -or
        ![guid]::TryParseExact($Candidate.source,'D',[ref]$id) -or
        $id -eq [guid]::Empty) { return 'forbidden' }

    # Additional guard for obvious credentials misclassified by the caller.
    $credential = 'password|passwd|pwd\b|secret|token|credential|bearer|(?:api|private|access)[ _-]*key|authorization\s*:|(?:\bsk-|gh[pousr]_|github_pat_|AKIA|xox[baprs]-)[a-z0-9_-]+|://[^/\s]+:[^/\s]+@'
    if ($key -match $credential -or $value -match $credential) { return 'forbidden' }
    if ($Candidate.sensitive) {
        if ($Candidate.scope -cne 'personal') { return 'forbidden' }
        if (!$Candidate.consent) { return 'consentRequired' }
    }
    if ($Candidate.scope -ceq 'common') {
        $allowed = @{
            language = 'en','ru'
            style = 'modern','formal','neutral'
            detail = 'short','standard','full'
        }
        if ($Candidate.kind -cne 'preference' -or $key -cnotin $allowed.Keys -or
            $value -cnotin $allowed[$key]) { return 'forbidden' }
    }
    return 'accept'
}
