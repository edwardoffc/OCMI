---
name: ocmi-update
description: "Update or verify the installed OCMI home, the OCMI layer in named projects, or both when requested."
---

# Update installed OCMI

“Update base OCMI” selects the installed home. A project request selects only the named project roots. Resolve their absolute paths from the request and established bindings. Clarify material ambiguity before writing. For verification only, use the read-only checks.

For an update, use the requested numbered [OCMI release](https://github.com/edwardoffc/OCMI/releases), or the latest published numbered release by default. For verification of an installed release, select the identity in home `LOCAL.md` or the project's `.ocmi/system/project-install.json`. Use an explicitly requested release for a comparison. Read the installed home's `instructions/BOOTSTRAP.md` or the official release's Bootstrap guide for verification. Obtain and verify the release in task-owned staging outside the selected roots. A user-supplied offline copy is usable after verification under the same guide. Report when current availability could not be checked.

Use the verified ZIP and its matching extracted tools. Compare the version, tag, `sourceCommit` and archive SHA-256 against the recorded identity wherever those fields are available. The same tag or version can identify a replacement. If exact verification is required and the recorded identity cannot be established, report the affected verification as unavailable. Stop before writing if the selected update delivery fails verification.

Before changing any selected root, run the PowerShell 7 preflight in the target Bootstrap guide. Use the verified executable for project and add-on commands.

Before running any add-on client, check its verified ADDONS guide for `-CatalogDelivery`, `-Offline` and `-RollbackVersion`. Use a manager with these safeguards, even when the base target or catalog is older. If only an older client is available, stop the add-on step and report the blocker. If the base update requires a home migration, resolve its matching manager before changing the home.

Use the write-location rules in Bootstrap. When the delivery includes `Resolve-OcmiPlacement.ps1`, resolve the backup per scope with the selected `-HomePath`, `-Delivery` and a distinct `-OperationId`. Include `-ProjectPath` for a project. Apply an explicit `-BackupPath` for this operation when selected, or use the configured backup root or enabled ToolData. For an older delivery, resolve the path under the same rules and pass it explicitly. When a backup is required and no location is available, ask for that location before writing. Keep final recovery evidence outside staging.

On first import from 0.1.5, save and verify the original `VERSION.md` and `LOCAL.md` in the rollback directory and pass it to `Migrate` with `-LegacyBackup` as described in ADDONS. For a personal project, supply `-HomePath` for updates, verification and add-on commands even with an explicit rollback path. Select a direct child of `00_OCMI_Sync/personal/10-projects/` with personal memory enabled.

- **Home.** Where `Test-OcmiHome.ps1 -Mode Preview` is available follow Bootstrap's preview procedure. Save `planHash` and the exact recovery path. Pass the hash to `-Mode Update` for authorized changes. Resume with the same journal and ZIPs. Use `Recover` only for a selected rollback. For older deliveries preserve originals and follow their Bootstrap procedure. Check `home-release` separately from files and preserve local rules and add-on choices.
- **Each project.** Use `Invoke-OcmiProject.ps1 -Mode Update` with the selected `-HomePath` and `-OperationId` on a supporting delivery, or pass the exact `-BackupPath`. Preserve the installed language, local rules, source, `STATE`, `PLAN` and shared continuation. Stop on a missing continuation or one requiring migration and report it. Retry an interruption with the same verified delivery identity and exact backup directory. Reacquire that delivery through Bootstrap if the staging copy is gone.

Report continuation readiness separately. Inspect `continuation-route` and `project-entry-links`. For `readback`, compare the request, status, prerequisites, STOP, owner and next action with the selected section or authoritative tracker within current access. Never resume work on `verified` alone. Preserve local links and the single queue.

Use the `project-version-label` component when the selected delivery provides it. A sole `stale` result with all other components `verified` means the managed update passed and the label needs reconciliation, including after a no-op. On older deliveries, check for one explicit installed-version label outside the managed `ocmi-project` block in `AGENTS.md`. Report stale labels in verification-only mode and ambiguous labels without editing. Leave absent labels alone. In an authorized update, save and verify a separate external copy of the current file before replacing only the stale version token. Compare against the copy to confirm all other bytes are intact, then run `-Mode Verify` against the same delivery. For an unresolved label, report the component status as part of the project result.

For each selected root, follow the safeguarded manager's ADDONS guide. Pass its own verified delivery as `-Delivery`. To compare or install packages from another release, pass its separately verified extracted release directory as `-CatalogDelivery`. The default catalog is the manager's own delivery. Run `Migrate` only from the verified delivery matching the installed home, with that delivery as `-Delivery` and no `-CatalogDelivery`.

After the base update and any required migration, use `Inventory` to find enabled selections. Compare them with `List` before calling `Update`. Skip `older` unless a rollback was selected. Stop on unknown integrity or an invalid catalog. Update compatible enabled packages covered by the request and verify them against the selected catalog. Keep disabled selections and prior generations. For a specifically requested older version, use `Connect` or `Update` with `-RollbackVersion X.Y.Z` and the verified catalog containing that exact target, including on reconnect. Treat different bytes at the same selected version as a blocker. Repair missing files only from the exact selected generation.

For verification only, use `Verify` directly. If the request calls for a local check without catalog comparison, use `-Offline` with the manager's own verified delivery. Report the base result, the add-on selection, installed integrity, compatibility and catalog comparison, and any caller observations about dependencies. Confirm service access separately. An unavailable or invalid catalog returns code `2` with local selections and leaves the catalog-dependent step incomplete.

Where available, use `Get-OcmiResult.ps1` as described in Bootstrap for all selected roots with base and unfiltered add-on `Verify` reports. Identify unfinished actions separately. Use Bootstrap's report guidance for supported deliveries. Retain each full report and its original exit code in task evidence outside staging. Read the compact result first and open details for exceptions. An unreadable report or failed summary still needs review of the original command result. Follow Bootstrap for cleanup of task-owned staging.

Report the delivery identity and each selected root. Confirm an update only after exit `0` and status `verified`. Report a successful read-only check as verified. For a failure give the exact path, status, any saved recovery location and the next recovery step.

Original OCMI instructions under [MIT](../../LICENSE).
