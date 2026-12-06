# Coordinator and portable topics

This guide supports the entry in the selected home's `00_OCMI_Sync/coordinator/AGENTS.md`. Use the section that matches the current request.

## Coordinate project work

Use the project's single PLAN for ordered blocks, task bundles and individual tasks. “Complete the next task bundle according to PLAN” resumes a still-authorized active assignment first. If none is active, select the unambiguous next ready bundle within current authority. In a fresh chat without a continuation request, recover context and propose the next step.

Keep scope, acceptance, dependencies and material owner decisions visible. Run suitable independent tasks in parallel within capacity, with separate write paths and clear resource ownership. Specify a supported model and effort where available, considering the total cost through acceptance. The main agent integrates the work and verifies the result. Continue through checks and fixes within the agreed assignment in the same chat. Record the reason and resumption point when an explicit stop, STOP, a limit, an owner decision or new authority pauses dependent work.

Recover with current authority, WIP, STOP, owners and pending checks. Treat earlier recovery prompts and old or unissued STARTs as history. After the integrated result is verified and recorded, offer a fresh chat once. Name the completed work and key check, then give a short prompt with AGENTS.md, STATE and the exact next PLAN bundle, or name the specific blocker and give a context recovery prompt. See [planning and task bundles](agent-memory.md#planning-and-task-bundles).

## Portable records

Coordinator STATE.md holds portable coordination decisions and continuation. Keep project facts with the project. For personal work, use the selected topic or project under `00_OCMI_Sync/personal/` and open only relevant authorized files. Keep machine binding, credentials, client state, caches and bulky originals outside portable records. [Personal topics and projects](agent-memory.md#personal-topics-and-projects)

## Manage add-ons

On the first coordinator visit after home setup, give a compact overview with the selected OCMI home path, known projects and their adoption status, and enabled and compatible available add-ons. Use project roots already authorized for this work or selected by the user. Offer adoption for known eligible projects and add-ons for the applicable scope. Give details on request. On later visits, refresh the catalog when asked what is available or new, or when choosing add-ons to connect or update. Continue unrelated work through its normal entry.

To check current availability, obtain the latest official numbered plain-file release through [Bootstrap](BOOTSTRAP.md#verify-the-numbered-delivery). Verify it in task-owned staging outside the home, independently of the installed release identity in `LOCAL.md`. From the verified extraction in PowerShell 7, run `Invoke-OcmiAddon.ps1 -Mode Catalog -Delivery <delivery>` without `-Scope` or `-Root`. On `catalogued`, use the manifest names, purposes, versions and scopes. For a selected or authorized root, run read-only `Inventory` from the same delivery for local selections and compatibility with the installed base. Show enabled selections and compatible offers separately, including newer versions of enabled add-ons. Flag dependency availability when relevant. A compatible add-on can be offered even if the installed base is unchanged.

When reporting what is new, compare against a previous verified catalog if available. If the current catalog cannot be verified, report current availability and compatibility offers as unknown. Use the selected or authorized root's [selection records](ADDONS.md#manage-a-selected-home-or-project) to show locally recorded enabled choices. Check only the add-on store in that root. Distinguish a checked empty set of enabled choices from missing, unreadable or conflicting evidence. A user-supplied offline copy verified through Bootstrap can support inventory or an explicitly selected operation for that release. Identify its release and keep the current catalog status unknown unless current availability was independently verified. Connect or update only a compatible package for the root the user chose.

For add-on operations in the selected home or project, use the [add-on guide](ADDONS.md). For task-specific workflows, use the [home skills catalog](../skills/README.md) or the project catalog at `.ocmi/system/skills/README.md`.

## Setup, placement and resources

Use [Bootstrap](BOOTSTRAP.md) for installation, adoption or home repair. The home is the permanent installation. Its top-level directories are `instructions/`, `skills/` and `00_OCMI_Sync/`. The root files are `AGENTS.md`, `LOCAL.md`, `README.md`, `VERSION.md` and `LICENSE`. Obtain templates and release assets as needed in task-owned staging outside the home. Keep recovery evidence in its own location outside staging and the home. Bootstrap governs layout acceptance, staging cleanup and cleanup HOLD. Adopt projects separately with `AGENTS.md`, `.ocmi/memory/` and optional `.ocmi/skills/`.

Use `LOCAL.md` from the explicitly selected home for its machine binding, active release identity, recovery locations, actual program/data/cache paths and approval references. The active release record holds the version, tag, `sourceCommit` and archive SHA-256. Obtain that exact release through Bootstrap when a later task needs it. Keep staging paths in task evidence. When useful, record owners, providers, dependencies and keep/remove conditions once per resource family. On another machine verify the new binding and actual tools and data.

After setup, offer optional ToolData with a concrete location or supported defaults. Before separate installations, moves or configuration, show supported paths and settings and confirm the applicable placement authority. Record actual stores even when defaults are used. Verify effective paths when setup, changes or uncertainty warrant it. Use available skills suited to the task and the client's supported plugin stores. Skill source folders require host-supported configuration for automatic registration. Base work can proceed without optional plugins. Preserve outputs, unique WIP and shared or unknown data. Remove only verified owned disposable resources within authority and safe conditions. Record owners and next actions for deferred cleanup.

Keep relevant approvals and actual tool settings in the human notes in `LOCAL.md`. Manage ToolData and personal access through the [add-on workflow](ADDONS.md#personal-memory-and-tooldata).

## Manual backup and restore

Save the project's Git snapshot with tracked memory, necessary non-Git WIP, selected authorized portable topics and the verified release ZIP with release.json and SHA256SUMS to user-selected independent storage. Verify readability and sufficiency. Exclude reproducible caches, installed tools, client state and bulky media unless separately required. Reading real user stores requires applicable authority. Perform these steps manually.

Restore to user-selected roots using [Bootstrap's conflict-preserving rules](BOOTSTRAP.md). Keep local rules, WIP and STOP. Establish a fresh LOCAL.md binding and verify actual tools and data, files, links and work checks. Report missing items and the scope tested, including when the restore covered only same-host files. Resume through the current entry and state.
