<!-- ocmi-project -->
# Project guide

Follow local rules.

For a new document, spreadsheet or presentation, check Office **before the first design suggestion**, including planning questions and no-save requests. For a connected project add `-ProjectPath $project`. For an autonomous project use its own `.ocmi/system` home. Run `base/tools/Invoke-OcmiLibrary.ps1 -HomePath $homePath -Mode Verify -Id office` in the selected home. Open `workflowPath` only on `verified` and honor disabled choices and local rules.

When Office is verified and the style is open, offer two or three visually distinct styles, recommend one for the task and ask which to use. Wait for the user's choice before creating or formatting the file. Proceed with a chosen style, a template that determines the design or a delegated choice. Preserve the style of existing files on edits, conversions and exports unless the user requests a redesign.

For other questions read only the relevant source. For prior decisions start with `.ocmi/memory/DECISIONS.md` when present. If it answers the question, stop without loading home settings, skills or the queue. Leave the queue unchanged.

To save or review ideas, or for a strong project suggestion worth keeping, see “Project ideas” in the verified `base/guide.md`. When the OCMI version matters, verify the project and home with `base/tools/Resolve-OcmiBase.ps1` and use `release.version` only with verified status. Report missing or conflicting records. Keep version numbers out of standing instructions.

{{queue}} For an assignment check scope, status, STOP, owner, current authority, WIP and unfinished checks. Open only the linked section and needed dependencies. An empty queue starts no work. Preserve pending work across interruptions. Verify the outcome and update changed facts and the next step in their owning records.

Even at STOP keep one active PLAN link in STATE for the current item. Use plain IDs for dependencies and History for past links. After edits check STATE and PLAN with the verified base’s `tools/Test-OcmiMemoryLink.ps1` per its guide.

For assignments prefer local `.ocmi/skills/` and check the mode in `.ocmi/project.json`. For autonomous work use the base under `.ocmi/system/base/`. Otherwise use the selected home's verified project binding and base. Follow its memory guide and skill catalog for the task. If unavailable, say which capabilities are missing. Keep working within local rules and memory where possible. Never substitute a different home or queue. Get separate explicit approval before desktop control or shared input.
Before planning read “Planning and task bundles” in the verified `base/guide.md`. Keep a project-wide sequence for each prefix, including BLOCK, BUNDLE and TASK. Start each at 001, then 002 and 003. Continue from one above the highest number ever used for that prefix in the plan and history. Never reset under a new parent or reserve gaps. Use 1000 after 999. Preserve existing IDs and links. Check order separately from uniqueness.

For repeated searches or dependencies see “Project index” in the verified `base/guide.md`. Read known sources directly. After a pause start from current STATE, the linked task and its receipts. Recheck authority and STOP. Apply a log or prerequisite only when linked to this task.
<!-- /ocmi-project -->
