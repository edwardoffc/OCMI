# Project guide

<!-- Replace this placeholder with the project's purpose and constraints. -->

Read this entry and the current work record first. Open other topics only when relevant to the task. Keep one authoritative location per fact and update durable memory when meaningful state changes. Do not create an INDEX file just to redirect from this entry.

## Current work

- [STATE](.ocmi/memory/STATE.md): current continuation, open work/STOP, and next action.
- [PLAN](.ocmi/memory/PLAN.md) holds the single plan for starting, continuing, or revising the project. Use it for goals, scope, constraints, dependencies, ordered block outcomes, acceptance, and owner decisions.

After an interruption, continue the still-authorized task from current directions and STATE. Keep WIP, STOP, owners and pending checks. Use older records for context.

When asked to continue according to PLAN, give any still-active assignment priority. If the previous assignment has ended and PLAN identifies one unambiguous next ready task, start it within the requested scope and current authority. In a fresh chat without a current instruction to continue, recover state and propose the next step.

On entering the selected block, prepare the task order, any workstreams, and checkpoints in PLAN. Detail near-term work and refine later tasks within the agreed endpoint. Record the next ready task ID or the specific blocker in PLAN and the next action in STATE. Bring material decisions to the owner.

Work through interim checks and in-scope fixes until the agreed assignment ends. “Until the next checkpoint” means the planned or explicitly agreed checkpoint at the start of the assignment. A newly discovered interim check leaves that endpoint in place unless a scope change is agreed. After a check passes, record the result and move to the next task in the same chat when it falls within the agreed endpoint, scope, and current authority. Clarify materially ambiguous scope or endpoints. Pause unfinished work for STOP, an applicable limit, an owner decision needed to proceed, or a required change of scope. Record where to resume in STATE.

## Topics

- Optional topics, when copied: `DECISIONS.md`, `BUGS.md`, `LESSONS.md`, `STYLE.md`, `CODEMAP.md` under `.ocmi/memory/`.

Copy only the topics you intend to use, then add direct links above for those files and remove links or references to omitted ones. Create a topic file only when it has useful content. Put focused domain or architecture notes under `.ocmi/memory/topics/` and add a direct link here. Keep human-facing use guidance concise; detailed technical knowledge belongs in its topic and should be maintained when behavior changes.

Canonical project storage is root AGENTS.md plus `.ocmi/memory/` and [project skill sources](.ocmi/skills/README.md). Keep one current queue; PLAN may point to the authoritative external tracker. During separately requested adoption, preserve earlier references/history outside the active route, reconcile accepted decisions/WIP/STOP here, and update live links. An old docs/memory or root skills location is not an alternative active route.

## Human documents

Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance.

## Everyday agent work

The main agent may handle small, direct tasks itself. For substantial or independent work, group related work into bounded assignments with a coherent outcome, relevant inputs, scope, limits, and sufficient checks. Run independent assignments in parallel only when available capacity is clear and their writes and resources do not conflict.

Before launch, check which model and reasoning-effort pairs the current subagent tool offers and which capabilities and tools the assignment needs. Choose the pair with the lowest expected total cost to reach an accepted result, including likely retries or rework. Start with a lightweight pair for narrow work and a balanced pair for ordinary implementation. Use a stronger model or higher effort when a specific complexity, risk, or demonstrated reasoning shortfall warrants it. Pass both arguments explicitly where supported. If a pair is unavailable or rejected as unsupported, select a different supported pair that meets the task needs, or keep the work with the main agent. Use inheritance only as a deliberate choice with its cost implications understood. Treat the requested pair and verified model and usage telemetry separately. Leave unavailable telemetry unknown.

Authors run proportionate checks. The main agent reviews and integrates the results, then verifies the affected behavior once on the integrated source before acceptance, reusing evidence that still applies. Add an independent reviewer when a concrete risk warrants it.

Keep secrets out of memory and reports. Check repository visibility before committing notes, and keep personal/private data out of published documentation.

## Optional plugins and skills

For a deliverable, choose an available skill that fits the work. Edit finished prose for its audience and use confirmed facts and approved voice samples when available. When changing code, follow nearby conventions and run the relevant checks. When changing a UI, use the project's design system if it has one and check the rendered result at relevant widths when possible. Apply these basics directly if no suitable skill is available. Remove editorial notes and placeholders from finished prose. Add a label about AI assistance only when the user explicitly asks for one.

Choose a relevant installed plugin or skill based on the task and current client inventory. Prefer an available specialist capability and let it own its workflow and report; the base file workflow still works when it is unavailable. Do not duplicate its procedure or maintain a parallel scanner/status ledger, and do not require an audit for routine edits. For security work, choose a changed-source review or a scoped repository/path audit; remediation is a separate authorized task. Record verified project consequences and one report reference with its checked scope/version in the existing memory. Follow actual permissions, plugin storage, and hook settings; do not silently reconfigure them or move plugin data into `ToolData` or `00_OCMI_Sync`.

## After a completed task

Offer an optional fresh chat once in the final response after the named, agreed assignment is complete, its required checks on the integrated result have passed, and its result is recorded in project memory. A single task can be a completed assignment while its parent workstream or block stays open. Keep progress updates in the current chat during intermediate stages, ongoing fixes, or while a required check or acceptance is pending. For a completed assignment, update the relevant memory with the result, checks, decisions, remaining work or STOP, and next step. Settle active workers and processes or record their owners, resources, and status.

Name the closed task or related tasks, the result and key verification evidence, and why this is the agreed handoff point. Give a short prompt for the same project that names `AGENTS.md`, `.ocmi/memory/STATE.md`, and the exact next ready task with its plan reference. If no task is ready, state the specific blocker or pending decision and give a context recovery prompt with the relevant plan reference. The user can stay in the current chat. Leave chat creation, archiving, deletion, and resets to the user. Active operations stay with their recorded owners.
