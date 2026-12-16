# Agent memory guide

Use plain files. Keep project purpose, stable rules and primary entry points in `AGENTS.md`. For a question alone, consult the relevant source. Open sections of this guide as needed.

Treat about 200 lines in `AGENTS.md` as a review threshold, not a truncation limit. Keep human-facing guidance concise and maintain it when behavior changes; agents use topic memory as their technical working source. Preserve accepted decisions until an authorized superseding decision records the reason and scope. A proposal alone does not supersede an accepted decision.

## Human documents

Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance.

## Project topics

Keep one authoritative source per fact. Start with existing project materials. Distinguish proposed behavior from what the team approved, what the code implements and what tests verified. Where useful, use stable IDs to link product decisions, scenarios, screens, PLAN items, contracts and test evidence. Keep contracts and tests with the project.

For material maintained elsewhere, keep only entry links, essential decisions needed offline and the scope of verification in existing memory. Check the relevant source on demand. If it moves, verify the links and make sure only one copy remains authoritative. No registry, polling or full document mirror is required.

- `STATE.md` records the current PLAN link, agreed endpoint, authority and limits, WIP or STOP, operations and owners, last relevant check, pending checks, and next action.
- `PLAN.md` holds the single project plan, from ordered major outcomes to the active block’s next ready bundle. Reuse an existing authoritative tracker by reference.
- `DECISIONS.md`: accepted decisions, their reason and scope, and the basis. Mark proposals as proposals; state when a decision supersedes another.
- `BUGS.md`: known product defects, symptom or reproduction, impact, status, and fix/check or issue reference. Use an existing issue tracker instead of duplicating live status.
- `LESSONS.md`: verified reusable prevention from a mistake; link a defect when relevant. Do not use as a diary or failure-log copy.
- `STYLE.md`: project conventions not already defined by formatter, linter, or design settings; link those settings.
- Use `CODEMAP.md` for code entry points, contracts, checks and commands. Verify them against source.
- Use `topics/` for focused notes when warranted. Link the relevant section from the task or related topic. Use an existing `CODEMAP.md` for a larger map.

For a new local queue, start with the project entry and one STATE and PLAN pair. Keep each decision’s reason and evidence once and link the exact passage from STATE when needed. Leave logs with their owner. During a separately assigned adoption, reconcile decisions, WIP and STOP, preserve the original records and update active links.

## Accepting memory updates

When results, decisions, scope, authority, STOP, operations or the next step change, update only the affected record. Replace stale facts in place and preserve the rationale and history link. Leave unchanged files and their modification times intact, even when repeating a check.

Write durable facts and check details in the relevant topic, PLAN item or authoritative tracker. Update PLAN for a change to the queue or acceptance and STATE for a change to continuation. Link to the exact item or evidence needed to resume. Record one next action or the specific blocker and who owns the pending action or operation.

Read back the changed passage and follow the affected links. Confirm that the recorded fact, check result and next action match the evidence and current authority. A memory update does not require a full scan or counters. To check the address, run `pwsh -File <delivery>/tools/Test-OcmiMemoryLink.ps1 -ProjectPath <project>` from the verified delivery. For a shared queue the command uses the project receipt. Before adoption supply `-SharedContinuation` with the absolute shared PLAN.md path. Resolve links from STATE’s own directory. Keep one current link such as `[BUNDLE-A](PLAN.md#bundle-a)`. Put earlier links under a History heading or on a line starting with “History:”. The command checks the anchor and explicit ID. Exit 1 indicates a conflict and 2 requires targeted readback. Exit 0 confirms only the address or an empty queue.

## Planning and task bundles

Read this section before creating or revising PLAN, including changes to its structure or queue.

Keep one PLAN for starting, resuming, or revising a project. Record goals, scope, constraints, and major dependencies. Order blocks by their major outcomes and dependencies. Give each block acceptance criteria and identify decisions for the owner. Link changes to their reasons and preserve earlier criteria. After accepting the required results and block-wide checks, summarize the closed block with its date, outcome, evidence, and outstanding exceptions. Keep its detailed history accessible by reference.

On entering the active block, arrange its task bundles in the order their outcomes are needed. A **task bundle** combines related tasks into one integrated, verifiable outcome and is the normal assignment. An explicitly selected standalone task is also valid. When a bundle would require keeping too many separate decisions, changes, or verification results in one chat, split it at outcomes that can be accepted independently. Size bundles by context, scope, and risk. A long required check can belong to the same bundle. Each **task** has one independently verifiable result and can include a checklist of implementation steps.

Detail the nearest bundles first. Give each a stable ID, outcome, status, and acceptance for the integrated result. Give each near-term task a stable ID, expected result, status, observable acceptance, and relevant dependencies. Apply project-wide quality requirements. Record significant dependencies and opportunities to work in parallel. Keep one exact next ready bundle in PLAN or record the specific blocker. In STATE, link to the active PLAN item by heading anchor, or to the next ready bundle or blocker when idle. Keep queue status and acceptance criteria in PLAN. In STATE, record progress needed to resume and link to the relevant criteria.

For new IDs use `BLOCK-`, `BUNDLE-` or `TASK-` followed by at least three digits from 0 to 9. Start each heading with its ID and name the result. Each series continues from 999 to 1000, for example `TASK-999` to `TASK-1000`. Before delivery check the type and project-wide uniqueness of each new ID, including history. Repeated references are fine. Keep existing IDs, including letters, and their links.

For ID-first headings in the expanded plan, add `-NewId BLOCK-001,BUNDLE-001,TASK-001` to the address check with your comma-separated new IDs. Each must start exactly one heading in the single PLAN. Review other declaration formats and external trackers in place. Routine continuation only needs the current item.

Plan checks where evidence can confirm a result or change the next action. For a meaningful check, record what to prove, how to check it, and what follows. Continue in the same chat through intermediate checks and fixes within the agreed endpoint and authority. Pause dependent work at an agreed stopping point or STOP, at an applicable limit, or when an owner decision or required approval is pending. A newly added check leaves the agreed stopping point in place. Record the reason, what remains open, and where to resume in STATE.

## Executing and verifying work

Use dependencies to decide which tasks can run in parallel. Give suitable helpers bounded results, separate write paths and isolated or explicitly owned resources within available capacity. Check which model and reasoning effort pairs are supported and specify both where possible. Minimize expected cost through acceptance, including retries. Use lighter pairs for narrow work and stronger pairs for demonstrated complexity or risk. If a pair is unavailable, choose a supported pair or keep the work with the main agent. Distinguish requested settings from verified model and usage telemetry.

Give helpers the exact assignment and references they need. Ask for a short handoff with the outcome, changed paths, checks and evidence links, and open blockers or owned operations. Keep detailed output at its recorded location. Before transferring work, check operation status separately from helper status.

Task owners run applicable checks. The main agent reviews and integrates their work, then checks affected behavior on the integrated result against acceptance criteria. Reuse evidence where the relevant source, inputs, tools, and environment still apply. Rerun checks for changed behavior or gaps in coverage and seek independent review for a specific risk.

Follow long checks through their result with bounded waits or brief status reports. After a wait expires, check the same run with its owner. Report meaningful changes, failures and completion. Read details for diagnosis or acceptance.

Write source and deliverables in the selected project or topic using its conventions. Use an operation-owned temporary directory for disposable work. Take persistent tool and backup paths from the selected home's local placement settings or an explicit user choice. Check the absolute destination and its ancestors before writing. If a required permanent location is unknown, continue the work that fits the known locations and ask only about the missing destination. Keep files needed for recovery or resumption and clean up the operation's disposable files when they are no longer in use.

## Continuing an active assignment

For a question alone, answer from the relevant source without writing or offering a handoff. In a fresh chat without an assignment, recover context and propose a step. On “continue”, resume active work first. If idle, take one ready bundle within scope. An empty queue needs a concrete request.

Check the request against STATE and the linked PLAN or tracker section for status, dependencies, scope, owners, authority and STOP. Resolve stale links by ID or heading. Follow affected dependencies on conflict or cross-cutting changes. Read the whole plan for project planning or queue restructuring. Keep one queue and its history. If the tracker is unavailable, name the missing check and its owner.

After interruption, a long wait or compaction, keep owners, WIP, decisions and endpoint. Under current authority resume at the first pending step through required checks without a new START. Old recovery prompts and unissued replacement STARTs neither cancel the assignment nor authorize a replacement.

Reconcile STATE with results and receipts. Never repeat a completed effect. After a one-use operation, finish only authorized records and checks. Before handoff confirm WIP, STOP and each operation with its owner. Verify closure by result and resource release even for an idle or finished helper. Leave independent work with its owners.

Honor new STOPs immediately. Pause affected actions on expired authority, unclear scope or missing proof. Record blocker, owner and resumption conditions. Respect tool permissions. Stay in this chat through acceptance.

## Personal topics and projects

Check the `personal-memory` selection under `skills/addons/personal-memory/selection.json` in the selected home, even on direct entry. Check the home binding and selection without following redirects. If unsure, run the home’s read-only `skills/tools/Resolve-OcmiPlacement.ps1 -HomePath <home>`. Require a current selection and `personal` set to `enabled`. A missing, invalid or disabled selection stops automatic routing, resumption and setup. Keep the files in place. The owner can still request work on named files within existing permissions. When the selection is valid and enabled, use `00_OCMI_Sync/personal/AGENTS.md` to resolve or create one requested topic or project before writing. Ask only when ambiguity materially affects the destination or assignment. Use the selected folder's own `AGENTS.md` when opening a chat there, including outside Git. Open other topics only when relevant and authorized. Access, file visibility and synchronization depend on the client's actual settings and permissions.

Use the compact personal template for conversation topics, with their purpose, facts, decisions and current next step. Start an explicitly requested project under `00_OCMI_Sync/personal/10-projects/` with the ordinary project template, including `.ocmi/memory/PLAN.md` and `.ocmi/memory/STATE.md`. A small project can start with one block and one bundle.

Keep editable source and final deliverables in the selected folder by default. Use a bounded task scratch area for reproducible temporary work. If the user names a different delivery path, record that exception and check the exact destination before writing. Record delivery paths and any retained temporary files or evidence needed to resume.

When the user selects an entire topic to become a project, verify the resolved source and destination within the personal store, including links and redirects, check for destination collisions and affected consumers, and verify that the source is recoverable. If a collision or unresolved consumer blocks the move, keep the existing files and record the blocker. Move the whole folder under `10-projects/`, preserving files and history. Check the destination files against the original inventory and verify the old path before changing active instructions or references. If a move fails or is interrupted, use the retained inventory and recovery copy to reconcile both paths before retrying or rolling back. Retain the move and recovery evidence.

After verifying the move, preserve the original topic entry and continuation as linked history outside active instructions. Reconcile local rules before running the project updater with `-HomePath`. It preserves existing instructions. Establish one active continuation in project PLAN and STATE, carrying forward decisions, unfinished work and STOP. Update and check existing catalog entries and affected links to the project.

For a split, apply the same path, collision and consumer checks before creating a project under `10-projects/` with `-HomePath`. Copy only the selected materials. Link the original discussion and transfer its relevant decisions, pending work and STOP. Keep the broader topic and its own next step in place. Point the extracted work to the project’s single continuation and check both links. Moving a project outside `personal/` or sharing it externally requires a separate assignment.

Choose the applicable workflow for the deliverable using the shared catalog named by the current entry. Project-local skills stay with the project. The client discovers native skills and plugins through its own configuration.

## Desktop control

Use task-scoped tools within the current authorization. An operation confined to an approved app, window, browser tab, file set or service can proceed within its scope. Treat any operation that takes over the entire desktop or sends shared mouse or keyboard input as desktop control, even if it is aimed at one window.

Before taking desktop control, describe the specific operation and obtain separate, explicit user approval for that step. A general instruction to work or continue leaves this approval pending. While waiting, continue independent work within the current scope. Use desktop control only for the approved step and return it to the user as soon as the step ends, is interrupted or the approval is withdrawn. Obtain fresh approval for any later takeover. Follow the tool's own permissions and handoff.

## Plugin results

Use the selected plugin's own workflow and supported report storage. Add only verified project consequences to the existing memory; keep one report reference with its checked scope and version. Do not copy full reports into memory or create a second scanner/status ledger. Plugin permissions, storage, account data, and hooks are controlled by the client/provider: follow their actual settings and do not silently reconfigure them or move plugin data into `ToolData` or `00_OCMI_Sync`. If an optional plugin is unavailable, continue with the supported base workflow where it fits and state any capability gap.

## After a completed assignment

Check operation results and resource release first. Record owners, resources and status for any ongoing operations. Apply [memory acceptance](#accepting-memory-updates) to changes. Offer a fresh chat once after completing the assignment, passing required checks and recording the result. Skip handoffs for questions, waits and intermediate checks.

Look up the next ready item in PLAN by heading or ID, even when the completed item has no successor link. Include existing items that use older names or IDs. Link the ready item directly from STATE. If none is ready, record the reason and who owns any action needed to proceed. Ask the owner to choose only when a decision is actually pending. Naming a successor grants no permission to start it.

In the final response, name the completed tasks or assigned result and its key verification. Give the exact next ready item from PLAN, or name the blocker and offer a context recovery prompt. Provide one short, copyable prompt for the same project with `AGENTS.md`, `.ocmi/memory/STATE.md`, and the relevant PLAN reference. For a shared queue, substitute the actual STATE path in the prompt. The user decides whether to switch chats and controls chat creation, archiving, deletion, and resets. Keep progress, intermediate checks, and pending acceptance of the same assignment in the current chat.

Prompt with a ready bundle — `Read AGENTS.md, .ocmi/memory/STATE.md, and [PLAN reference]. Complete [bundle ID and outcome] under the current constraints, carrying forward any unfinished work.`

Prompt when blocked — `Read AGENTS.md, .ocmi/memory/STATE.md, and [PLAN reference]. Recover context for [bundle ID and outcome] and identify what can proceed while [specific blocker] remains open.`

Project storage is `AGENTS.md`, `.ocmi/memory/` and optional `.ocmi/skills/`. The verified release maintains the common section of `AGENTS.md` and `.ocmi/system/`. STATE is the current continuation; PLAN is the one queue or an entry to its authoritative tracker. Adopt earlier routes preserving history, references, decisions, WIP and STOP. Home `instructions/`, shared `skills/` and portable `00_OCMI_Sync` stay separate; machine binding lives in home `LOCAL.md`.
