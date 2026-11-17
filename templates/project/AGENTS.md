# Project guide

<!-- Replace this placeholder with the project's purpose and constraints. -->

Read this entry and the current work record first. Open other topics only when relevant to the task. Keep one authoritative location per fact and update durable memory when meaningful state changes. Do not create an INDEX file just to redirect from this entry.

## Current work

- [STATE](.ocmi/memory/STATE.md): current continuation, open work/STOP, and next action.
- [PLAN](.ocmi/memory/PLAN.md): the single prioritized work queue.

## Topics

- Optional topics, when copied: `DECISIONS.md`, `BUGS.md`, `LESSONS.md`, `STYLE.md`, `CODEMAP.md` under `.ocmi/memory/`.

Copy only the topics you intend to use, then add direct links above for those files and remove links or references to omitted ones. Create a topic file only when it has useful content. Put focused domain or architecture notes under `.ocmi/memory/topics/` and add a direct link here. Keep human-facing use guidance concise; detailed technical knowledge belongs in its topic and should be maintained when behavior changes.

Canonical project storage is root AGENTS.md plus `.ocmi/memory/` and [project skill sources](.ocmi/skills/README.md). Keep one current queue; PLAN may point to the authoritative external tracker. During separately requested adoption, preserve earlier references/history outside the active route, reconcile accepted decisions/WIP/STOP here, and update live links. An old docs/memory or root skills location is not an alternative active route.

## Human documents

Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance.

## Everyday agent work

The main agent may handle small, direct tasks itself. For substantial or independent work, assign a bounded outcome with relevant inputs, scope, limits, and sufficient checks. Run independent assignments in parallel only when available capacity is clear and their writes/resources do not conflict. Explicitly select an economical available model and effort sufficient for the task; strengthen them when complexity, risk or demonstrated results require it. Distinguish the requested profile from verified applied-model/usage telemetry; unavailable telemetry stays unknown. Authors run proportionate checks; the main agent reviews and integrates the result. Add an independent reviewer when a concrete risk warrants it.

Keep secrets out of memory and reports. Check repository visibility before committing notes, and keep personal/private data out of published documentation.

## Optional plugins and skills

Choose a relevant installed plugin or skill based on the task and current client inventory. Prefer an available specialist capability and let it own its workflow and report; the base file workflow still works when it is unavailable. Do not duplicate its procedure or maintain a parallel scanner/status ledger, and do not require an audit for routine edits. For security work, choose a changed-source review or a scoped repository/path audit; remediation is a separate authorized task. Record verified project consequences and one report reference with its checked scope/version in the existing memory. Follow actual permissions, plugin storage, and hook settings; do not silently reconfigure them or move plugin data into `ToolData` or `00_OCMI_Sync`.

## After a completed task

After a coherent task or stage is complete, first update the relevant project memory once: result and checks, decisions, unfinished work or STOP, active operations/resources, and next step. In the final response, offer a fresh chat in this same project with a short prompt for the named next task and plan reference. If no next task is selected, offer context recovery and a next-step proposal instead. The user may stay here. Do not repeat this after minor steps or ongoing rework, or automatically create, archive, delete, or reset chats. Settle active workers/processes or record them explicitly; a fresh chat does not take them over.
