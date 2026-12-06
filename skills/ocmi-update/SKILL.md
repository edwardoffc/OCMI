---
name: ocmi-update
description: "Update or verify the installed OCMI home, the OCMI layer in named projects, or both when requested."
---

# Update installed OCMI

“Update base OCMI” selects the installed home. A project request selects only the named project roots. Resolve their absolute paths from the request and established bindings. Clarify material ambiguity before writing. For verification only, use the read-only checks.

For an update, use the requested numbered [OCMI release](https://github.com/edwardoffc/OCMI/releases), or the latest published numbered release by default. For verification of an installed release, select the identity in home `LOCAL.md` or the project's `.ocmi/system/project-install.json`. Use an explicitly requested release for a comparison. Read the installed home's `instructions/BOOTSTRAP.md` or the official release's Bootstrap guide for verification. Obtain and verify the release in task-owned staging outside the selected roots. A user-supplied offline copy is usable after verification under the same guide. Report when current availability could not be checked.

Use the verified ZIP and its matching extracted tools. Compare the version, tag, `sourceCommit` and archive SHA-256 against the recorded identity wherever those fields are available. The same tag or version can identify a replacement. If exact verification is required and the recorded identity cannot be established, report the affected verification as unavailable. Stop before writing if the selected update delivery fails verification.

Before changing any selected root, run the PowerShell 7 preflight in the target Bootstrap guide. Use the verified executable for project and add-on commands.

- **Home.** Use the preserving update in Bootstrap with the home and quality manifests. Follow its instructions for verified external originals, personal entry reconciliation, the active release identity in `LOCAL.md` and add-on migration before the home check. Keep the backup location separate from staging.
- **Each project.** Use `Invoke-OcmiProject.ps1 -Mode Update` with its own external backup path outside staging. Preserve the installed language, local rules, source, `STATE`, `PLAN` and shared continuation. Stop on a missing continuation or one requiring migration and report it. Retry an interruption with the same verified delivery identity and backup directory. Reacquire that exact delivery through Bootstrap if the staging copy is gone.

Use the `project-version-label` component when the selected delivery provides it. A sole `stale` result with all other components `verified` means the managed update passed and the label needs reconciliation, including after a no-op. On older deliveries, check for one explicit installed-version label outside the managed `ocmi-project` block in `AGENTS.md`. Report stale labels in verification-only mode and ambiguous labels without editing. Leave absent labels alone. In an authorized update, save and verify a separate external copy of the current file before replacing only the stale version token. Compare against the copy to confirm all other bytes are intact, then run `-Mode Verify` against the same delivery. For an unresolved label, report the component status as part of the project result.

For deliveries with add-ons, use the target delivery's ADDONS guide for each selected root. After the base update and any migration, use `Inventory` when supported to select enabled add-ons, update them, then use `Verify`. On older deliveries use the documented inventory command. For verification only, go directly to `Verify`. Report add-on results and observed external dependencies separately.

Use Bootstrap's report guidance for supported deliveries. Retain each full report and its original exit code in task evidence outside staging. Read the compact result first and open details for exceptions. An unreadable report or failed summary still needs review of the original command result. Follow Bootstrap for cleanup of task-owned staging.

Report the delivery identity and each selected root. Confirm an update only after exit `0` and status `verified`. Report a successful read-only check as verified. For a failure give the exact path, status, any saved recovery location and the next recovery step.

Original OCMI instructions under [MIT](../../LICENSE).
