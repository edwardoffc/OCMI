# Shared OCMI skills

Choose workflows by deliverable and apply them at the relevant step using project rules and available tools. Check optional add-ons only for a matching outcome, such as product maps, user or technical scenarios, wireframes, interface copy, usability reviews or substantial design work. Use the shared workflows below for routine code work and keep any shared checks that apply.

Look for enabled selections in `addons/<id>/selection.json` next to this catalog. Match the ID and `home` or `project` scope, then match the task to the summary in `versions/<generation>/addon.json`. Open only the matching `SKILL.md` under the verified `workflowPath` from the add-on report. Without a local delivery location, use `versions/<generation>/files/SKILL.md` within that same add-on. Require a generation of 64 lowercase hexadecimal characters and skip missing, invalid, redirected or known failing selections.

| Work | Workflow |
| --- | --- |
| Update OCMI in the selected home or projects | [OCMI update](ocmi-update/SKILL.md) |
| Write or edit finished prose in a file | [Writing](ocmi-writing/SKILL.md), then [text-file cleanup](ocmi-text-file-clean/SKILL.md) before delivery |
| Create or substantially revise documentation for people | [Documentation](ocmi-docs/SKILL.md), then writing and file cleanup |
| Change or review code | [Code review](ocmi-code-review/SKILL.md) and the relevant project checks |
| Prepare a calculation, analysis or export | [Data validation](ocmi-data-check/SKILL.md) |
| Create a raster image | Available `imagegen` workflow, then [artifact processing](ocmi-watermarks/SKILL.md) when the generated file and configured mark type are supported |
| Create a cover, poster or static layout | [Static design](ocmi-canvas-design/SKILL.md). Apply the relevant file workflow before delivery |
| Create or materially revise a web screen | [Frontend design](ocmi-frontend-design/SKILL.md), [Impeccable review](ocmi-impeccable/SKILL.md) and [browser checks](ocmi-browser-check/SKILL.md) for changed interactions |
| Edit translation files | [Localization checks](ocmi-localization/SKILL.md) using the project's formats |
| Find an existing implementation or diagnose a failed check | [Search first](ocmi-search-first/SKILL.md) or [CI triage](ocmi-ci-triage/SKILL.md) |

Use a specialist tool's workflow when it fits. Record checks you could not run as unverified. Run file cleanup separately from code review, only on named deliverables.
