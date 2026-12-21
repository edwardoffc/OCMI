<!-- ocmi-project -->
# Project guide

Follow local rules. For a question read only its source. For prior decisions start with `.ocmi/memory/DECISIONS.md` when present. If it answers the question, stop without loading home settings, skills or the queue. Leave the queue unchanged.

For a new document, spreadsheet or presentation, check the add-on **before the first design suggestion**, including planning questions and no-save requests. For a connected project add `-ProjectPath $project`. For an autonomous project use its own `.ocmi/system` home. Run `base/tools/Invoke-OcmiLibrary.ps1 -HomePath $homePath -Mode Verify -Id office` in the selected home. On `verified`, read `workflowPath`. If style is open, offer two or three visual treatments and explain which best fits the task. Respect a chosen style, required template or delegated choice. Honor disabled choices and local rules.

{{queue}} For an assignment check scope, status, STOP, owner, current authority, WIP and unfinished checks. Open only the linked section and needed dependencies. An empty queue starts no work. Preserve pending work across interruptions. Verify the outcome and update changed facts and the next step in their owning records.

Even at STOP keep one active PLAN link in STATE for the current item. Use plain IDs for dependencies and History for past links. After edits check STATE and PLAN with the verified base’s `tools/Test-OcmiMemoryLink.ps1` per its guide.

For assignments prefer local `.ocmi/skills/` and check the mode in `.ocmi/project.json`. For autonomous work use the base under `.ocmi/system/base/`. Otherwise use the selected home's verified project binding and base. Follow its memory guide and skill catalog for the task. If unavailable, say which capabilities are missing. Keep working within local rules and memory where possible. Never substitute a different home or queue. Get separate explicit approval before desktop control or shared input.
Before planning read “Planning and task bundles” in the verified `base/guide.md`. Keep a project-wide sequence for each prefix, including BLOCK, BUNDLE and TASK. Start each at 001, then 002 and 003. Continue from one above the highest number ever used for that prefix in the plan and history. Never reset under a new parent or reserve gaps. Use 1000 after 999. Preserve existing IDs and links. Check order separately from uniqueness.
<!-- /ocmi-project -->
