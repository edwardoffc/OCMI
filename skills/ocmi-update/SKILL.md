---
name: ocmi-update
description: "Update or verify the installed OCMI home, the OCMI layer in named projects, or both when requested."
---

# Update installed OCMI

“Update base OCMI” selects the installed home. “Update OCMI in these projects” selects only the named project roots. Do both only when the request selects both. Resolve the exact absolute roots from the request and established local bindings. Clarify any material ambiguity before writing to the affected root. For a verification-only request, run the read-only checks below and skip update steps.

Select the latest published numbered plain-file release from the [official OCMI releases](https://github.com/edwardoffc/OCMI/releases), or the exact published release requested. Apply release verification and staging from that release's `docs/BOOTSTRAP.md` or `locales/ru/docs/BOOTSTRAP.md`. Use the pinned tag, verified ZIP and its matching extracted tools. If delivery verification fails, stop before writing to any selected root. Compare `sourceCommit` and archive SHA-256 as well as the version. A changed delivery can require an update at the same version.

- **Home.** Follow Bootstrap's preserving home update using `home-components.json` and `quality-components.json`. Keep the installed language, local guidance and coordinator state. Retain the personal and ToolData choices in `LOCAL.md`. When enabled, update the personal entry, check its route and preserve the store. Limit the ToolData check to the configured directory binding. Save and verify external originals before changing files and record the verified delivery in `LOCAL.md`. Run `Test-OcmiHome.ps1` from that delivery against the selected home.
- **Each project.** Preserve the installed language, local rules, project source, `STATE`, `PLAN` and any shared continuation. If the existing continuation is missing or needs migration, stop work on that root and report the issue without creating or rewriting a plan. Use `Invoke-OcmiProject.ps1 -Mode Update` from the verified delivery with that project's own external backup path. It uses `project-components.json` and `quality-components.json`. For an interrupted project update, use the same verified delivery and backup directory for the retry.

Check the local part of each selected project's `AGENTS.md` outside the `<!-- ocmi-project -->` and `<!-- /ocmi-project -->` markers for a single clear installed OCMI version label and compare it with the verified release version. Report stale labels without writing in verification-only mode. To fix a stale label in an authorized Update, wait for the managed Update to succeed, then save and verify a separate external copy of the current `AGENTS.md` before editing it, even if the managed Update changed nothing. Replace only the stale version token with the verified release version and compare against the copy to confirm that local rules, history and other version references were preserved. Report ambiguous version notes without editing them. If the label is absent, leave the local part as is. Run `-Mode Verify` for each selected project against the same verified delivery after the label check and any edit.

Report the delivery identity and the result for each selected root. Confirm “updated and verified” after writes only on exit `0` with `verified` for that root. Report a successful no-write check as verified. On a conflict or failed check, report the exact path, status, saved recovery location if available and next recovery step. Leave unrelated roots and client settings outside the update.

Original OCMI instructions under [MIT](../../LICENSE).
