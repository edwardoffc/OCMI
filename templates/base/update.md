---
name: ocmi-update
description: Verify the selected OCMI home or update a verified 0.2.0, 0.2.1 or 0.2.2 installation to 0.2.3.
---

# Verify the home

Read the selected home's release and current bindings. Use the 0.2.3 kit and its `docs/BOOTSTRAP.md`. Verify the official tag `v0.2.3`, source commit and `ocmi-0.2.3.zip` against `release.json` and `SHA256SUMS` before running tools. For an installed 0.2.3 run `Test-OcmiInstallation.ps1 -Full` with the verified delivery, home, language and current bindings. Report discrepancies and preserve existing files. Never replay Apply or Resume to check a completed installation.

## Update from 0.2.0, 0.2.1 or 0.2.2

Use only the verified 0.2.3 updater for 0.2.2, 0.2.1 and supported 0.2.0 builds. The update runs directly from the installed release. Keep the installed records intact. Pause work and syncing. Run `Invoke-OcmiUpdate.ps1` from the kit's `source/tools` with `-Delivery`, the existing `-HomePath` (the autonomous project's `.ocmi\system` when applicable), a vacant private `-RecoveryPath` on the same disk outside home, project and store, and `-Mode Preview`. Require `preview` and review the separate conversion for format 1. Preserve the original and verify the copy before switching. Confirm format 2 support on both devices.

Follow Bootstrap for approval and offline recovery. Keep one private recovery set, the verified 0.2.3 kit and an independently protected record of the arguments and approved `planHash`. With the same paths and `-PlanHash`, choose Apply once, Resume after interruption or Rollback to return. Require `verified` and a full installation check after updating, or `reversed` and a check of restored files after rollback. Stop on unexpected changes. Preserve later edits and all recovery evidence.

Report `versionWarnings` from preview and the completed update. Preserve local instructions. Request separate approval for edits.
