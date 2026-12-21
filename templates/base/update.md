---
name: ocmi-update
description: Verify the selected OCMI home and preserve existing installations.
---

# Verify the home

On request, obtain the exact numbered release recorded in the home. Follow its bootstrap to verify the tag, commit, ZIP and checksums before running its tools. Run `Test-OcmiInstallation.ps1 -Full` with the verified delivery, selected home, language and current bindings. On a repeat request verify the existing setup. Never replay Apply or Resume on a completed installation. Report discrepancies. Do not replace an existing home with a fresh install. Preserve existing files and wait for an authorized migration procedure.

For 0.2.0 check the revision tag in `config/home.json` too. Store format 2 requires `v0.2.0-r2`. For an original personal folder follow Bootstrap to verify a separate copy. Keep the original files intact.
