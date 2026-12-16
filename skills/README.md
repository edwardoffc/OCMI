# Shared OCMI skills

Route by the request's meaning in the user's language. Start with project rules and `.ocmi/skills/`, honoring local overrides and applicable shared checks. Routine code edits need no design access.

Beside this catalog, read valid, enabled `addons/<id>/selection.json` records for the selected home or project. Skip redirects. Route each outcome using only `id`, `scope`, `version` and `summary` from that generation's `addon.json`, including unfamiliar packages and summaries in other languages. [Check the generation](#generation-check) before opening its matching `SKILL.md`. Project materials stay accessible with the workflow disabled. See “Project topics” in the memory guide for where to keep results.

| Work | Workflow |
| --- | --- |
| OCMI home or project update | [OCMI update](ocmi-update/SKILL.md) |
| Finished prose in files | For new or substantially revised docs start with [documentation](ocmi-docs/SKILL.md). Use [writing](ocmi-writing/SKILL.md) with the same sources and audience. Before delivery [clean](ocmi-text-file-clean/SKILL.md) only designated prose, separately from code review. |
| Code changes or review | [Code review](ocmi-code-review/SKILL.md) and project checks |
| Calculation, analysis or export | [Data validation](ocmi-data-check/SKILL.md) |
| Raster creation | Available `imagegen`, then [artifact processing](ocmi-watermarks/SKILL.md) for supported files and configured marks |
| Cover, poster or static layout | [Static design](ocmi-canvas-design/SKILL.md), then applicable file checks |
| New or substantially revised web screen | Share a walkthrough across [design](ocmi-frontend-design/SKILL.md), [Impeccable](ocmi-impeccable/SKILL.md) and [browser checks](ocmi-browser-check/SKILL.md) for changed interactions. If Impeccable is unavailable, inspect the rendered screen directly. |
| Translation files | [Localization](ocmi-localization/SKILL.md) in project formats |
| Reuse or failure diagnosis | Share code and test references across [search](ocmi-search-first/SKILL.md) and [CI triage](ocmi-ci-triage/SKILL.md). Check causes against failure evidence. |

For code or data work that involves architecture, share contract and test evidence. Keep each criterion. Recheck affected results after changes. Use provider skills only where relevant, available and authorized. If tools are missing, report gaps and continue independent work.

## Generation check

Match root, `home` or `project` scope, ID, version, language and compatibility. Require exactly 64 lowercase hex characters in `generation`. Skip invalid or redirected records. Never substitute a catalog version.

Use a current `Verify` result, or run the verified add-on manager with `-Mode Verify -Offline -Id <id>` for that root and scope. Require `enabled`, `installedCompatible` true, `verified` files and a manifest-declared `SKILL.md` under the verified `workflowPath`. Without a delivery, use that add-on's `versions/<generation>/files/SKILL.md` only if the selection, generation inventory and bytes still match verified evidence. If uncertain, skip the workflow, report the gap and continue.
