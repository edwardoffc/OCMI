# Choose what travels with your personal folder

Use **Preview** to check the selection and destination before copying. Ask the agent to show the counts and exclusions privately. You can say “Copy my workbook and encrypted vault to the selected drive once. Keep the rest here.” A copy never grants the agent permission to use credentials, remember a secret, run scripts or follow instructions inside an attachment.

**A cloud client can send files before OCMI runs.** OCMI cannot filter that client or revoke its uploads. Choose a private folder outside its scope for local-only data, or check exclusions in the client itself. Use a local destination with appropriate access controls. Keep vault keys separate. A local copy does not enable cloud sync.

## Whole workspace or selected files

- A complete copy includes the store records, personal material, empty folders and file contents. Review included personal records and project references too. Use the verified handoff procedure for a new device. Confirm the same store ID and inventory hash before attaching. A copy by itself leaves the receiving home unchanged.
- A partial copy preserves selected files and their relative paths, including parent folder names. OCMI omits the root `README.md`, all `AGENTS.md` files and control records under `.ocmi` to avoid exposing omitted names or interpreting exclusions as deletions. Treat it as ordinary files. It cannot be attached or used for reconciliation.
- The tool recognizes some names such as `.env`, `credentials`, `.key` and `.kdbx`. It cannot detect every secret. Mark additional files or folders with `-Sensitive` on each operation. Use `-AllowSensitive` for the subset the owner explicitly chooses. `-Exclude` always wins. OCMI copies bytes without opening a vault or executing its contents.

## Check the exact selection

Use PowerShell 7. Set `$homePath` to the verified home. Choose an absent destination under an existing local directory. Use exact relative names with forward slashes. A folder includes its descendants. The default scope is the whole store. Never put secret values on the command line.

```powershell
$tool = Join-Path $homePath 'base/tools/Invoke-OcmiTransfer.ps1'
$copy = @{
    HomePath = $homePath
    Destination = 'E:\Private\Travel'
    Include = @('00_Inbox/Report.xlsx', '00_Inbox/Vault.kdbx')
    AllowSensitive = '00_Inbox/Vault.kdbx'
}
$view = & $tool @copy -Mode Preview | ConvertFrom-Json
$view
```

Check `files`, `folders`, `excluded` and `completeStore`. Exclusions count entries, including folders. For a local review only, add `-ShowNames` to Preview. File names can be private. Keep them out of chat and logs. If no files or folders qualify, change the selection or cancel.

Only after approval of this preview, run the copy.

```powershell
& $tool @copy -Mode Export -Reviewed -ApprovedHash $view.hash
```

A successful copy returns `verified`. Check the result before using it. Changes after preview require another review. Existing destinations are never overwritten. If interrupted, keep the source and any private `.ocmi-export-…` stage beside the destination until inspected. An unfinished stage can contain sensitive data.

## Reuse or revoke permission

The default is one use. For standing permission set `$copy.Duration = 'UntilRevoked'` **before preview**. For an expiry use `'Until'` and set `$copy.ExpiresUtc` to a future UTC timestamp such as `2030-01-15T12:00:00Z`. Approve and export once as above. Reuse covers updated contents of the same selected names. A different destination, expanded selection or changed rules require a fresh decision. Reuse requires the exact destination to be vacant again. Never delete a prior copy just to retry.

```powershell
& $tool @copy -Mode Export -Reuse
```

To revoke future use at that destination, run this instead. The private home keeps the decision as a digest and generation. Revocation leaves previous copies with the recipient.

```powershell
& $tool -HomePath $homePath -Mode Revoke -Destination $copy.Destination
```

Use `-Mode ClientInfo` to read the external-client warning without starting a transfer. With `-NoSave`, the command skips the operation. A disabled personal workspace cannot be exported.
