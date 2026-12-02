# Agent memory guide

Use plain files and keep each fact in one authoritative place. The project `AGENTS.md` states the purpose and constraints and links directly to current work and relevant topics. Consult the applicable section of this guide when the assignment calls for it.

Treat about 200 lines in `AGENTS.md` as a review threshold, not a truncation limit. Keep human-facing guidance concise and maintain it when behavior changes; agents use topic memory as their technical working source. Preserve accepted decisions until an authorized superseding decision records the reason and scope. A proposal alone does not supersede an accepted decision.

## Human documents

Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance.

## Project topics

- `STATE.md` records the current PLAN link, agreed endpoint, authority and limits, WIP or STOP, operations and owners, last relevant check, pending checks, and next action.
- `PLAN.md` holds the single project plan, from ordered major outcomes to the active block’s next ready bundle. Reuse an existing authoritative tracker by reference.
- `DECISIONS.md`: accepted decisions, their reason and scope, and the basis. Mark proposals as proposals; state when a decision supersedes another.
- `BUGS.md`: known product defects, symptom or reproduction, impact, status, and fix/check or issue reference. Use an existing issue tracker instead of duplicating live status.
- `LESSONS.md`: verified reusable prevention from a mistake; link a defect when relevant. Do not use as a diary or failure-log copy.
- `STYLE.md`: project conventions not already defined by formatter, linter, or design settings; link those settings.
- `CODEMAP.md`: concise component and entry-point orientation, important contracts, and relevant tests or commands. Verify locations against current source.
- `topics/`: optional focused knowledge files only when a topic warrants one; link each directly from the project entry.

Small projects can begin with only the project entry and current work. Link useful optional files directly from the entry as they are added. Keep detailed logs and history at their retained locations. During a separately assigned adoption, reconcile existing decisions, WIP and STOP, preserve the original records and update the active links.

## Accepting memory updates

At a verified result, accepted decision, or change to scope, authority, STOP, an owned operation or the next action, update the affected record. If current facts and continuation still hold, leave the memory files byte-for-byte as they are. Replace obsolete current facts in place and keep any needed history at its existing location.

Write durable facts and check details in the relevant topic, PLAN item or authoritative tracker. Update PLAN for a change to the queue or acceptance and STATE for a change to continuation. Link to the exact item or evidence needed to resume. Record one next action or the specific blocker and who owns the pending action or operation.

Read back the changed passage and follow the affected links. Confirm that the recorded fact, check result and next action match the evidence and current authority. A memory update does not require a full scan or counters. For an optional structural check of the local STATE link to a PLAN heading, run `pwsh -File <delivery>/tools/Test-OcmiMemoryLink.ps1 -ProjectPath <project>` from the verified delivery. Use targeted readback for shared, external or manual routes.

## Planning and task bundles

Read this section before creating or revising PLAN, including changes to its structure or queue.

Keep one PLAN for starting, resuming, or revising a project. Record goals, scope, constraints, and major dependencies. Order blocks by their major outcomes and dependencies. Give each block acceptance criteria and identify decisions for the owner. Link changes to their reasons and preserve earlier criteria. After accepting the required results and block-wide checks, summarize the closed block with its date, outcome, evidence, and outstanding exceptions. Keep its detailed history accessible by reference.

On entering the active block, arrange its task bundles in the order their outcomes are needed. A **task bundle** combines related tasks into one integrated, verifiable outcome and is the normal assignment. An explicitly selected standalone task is also valid. When a bundle would require keeping too many separate decisions, changes, or verification results in one chat, split it at outcomes that can be accepted independently. Size bundles by context, scope, and risk. A long required check can belong to the same bundle. Each **task** has one independently verifiable result and can include a checklist of implementation steps.

Detail the nearest bundles first. Give each a stable ID, outcome, status, and acceptance for the integrated result. Give each near-term task a stable ID, expected result, status, observable acceptance, and relevant dependencies. Apply project-wide quality requirements. Record significant dependencies and opportunities to work in parallel. Keep one exact next ready bundle in PLAN or record the specific blocker. In STATE, link to the active PLAN item by heading anchor, or to the next ready bundle or blocker when idle. Keep queue status and acceptance criteria in PLAN. In STATE, record progress needed to resume and link to the relevant criteria.

Use `BLOCK-001`, `BUNDLE-001` and `TASK-001` as the formats for new block, bundle and task IDs, with titles that describe their results. Before delivering the plan, verify that each new ID uses the correct prefix and exactly three digits and is unique within the project. Keep IDs stable. Preserve existing IDs and references when revising PLAN or updating status. Record ordering, membership and dependencies in PLAN.

Plan checks where evidence can confirm a result or change the next action. For a meaningful check, record what to prove, how to check it, and what follows. Continue in the same chat through intermediate checks and fixes within the agreed endpoint and authority. Pause dependent work at an agreed stopping point or STOP, at an applicable limit, or when an owner decision or required approval is pending. A newly added check leaves the agreed stopping point in place. Record the reason, what remains open, and where to resume in STATE.

## Executing and verifying work

Use dependencies to decide which tasks can run in parallel. Give suitable helpers bounded results, separate write paths and isolated or explicitly owned resources within available capacity. Check which model and reasoning effort pairs are supported and specify both where possible. Minimize expected cost through acceptance, including retries. Use lighter pairs for narrow work and stronger pairs for demonstrated complexity or risk. If a pair is unavailable, choose a supported pair or keep the work with the main agent. Distinguish requested settings from verified model and usage telemetry.

Give helpers the exact assignment and references they need. Ask for a short handoff with the outcome, changed paths, checks and evidence links, and open blockers or owned operations. Keep detailed output at its recorded location.

Task owners run applicable checks. The main agent reviews and integrates their work, then checks affected behavior on the integrated result against acceptance criteria. Reuse evidence where the relevant source, inputs, tools, and environment still apply. Rerun checks for changed behavior or gaps in coverage and seek independent review for a specific risk.

Follow long checks through their required result. Use a bounded wait or a status summary when available. Report a meaningful change, failure, completion, or needed action and read detailed logs when needed for diagnosis or acceptance.

## Continuing an active assignment

Start with current directions and `STATE.md`. Read the linked PLAN section, its required dependencies, and any relevant retained scope or approval records. If an older STATE lacks an exact link or the link is stale, locate the item in the single PLAN using its existing ID or heading. Read more of PLAN if the item or its dependencies remain unclear. Review the full PLAN for project planning or changes to the overall queue or its structure.

After an interruption or context compaction, carry forward the agreed endpoint, current constraints, WIP, STOP, active operations with their owners, and pending checks. If the authority still applies, continue from the next pending action without asking for the same authorization again. Earlier recovery-only prompts and STARTs that are historical or were never issued do not replace a current assignment.

“Complete the next task bundle according to PLAN” resumes the still-active assignment first. With no active assignment, start the one next ready bundle in PLAN within the requested scope and current authority. Carry it through its required checks and record the result without repeated handoffs. Resolve a materially unclear assignment or endpoint before undertaking the affected work.

Honor a STOP or expired authority. If conflicting or missing information prevents you from establishing authority for an action, clarify that point before acting. Follow actual tool permissions and required approvals. In a fresh chat without a current instruction to continue, recover the relevant state and propose the next step. If the project has no agreed first outcome, use the current request to establish it before adding the first PLAN entries. Leave active operations with their recorded owners.

## Personal topics and projects

Check the `personal-memory` selection under `skills/addons/personal-memory/selection.json` in the selected home. When it is valid and enabled, use `00_OCMI_Sync/personal/AGENTS.md` to resolve or create one requested topic or project before writing. Ask only when ambiguity materially affects the destination or assignment. Use the selected folder's own `AGENTS.md` when opening a chat there, including outside Git. Open other topics only when relevant and authorized. Access, file visibility and synchronization depend on the client's actual settings and permissions.

Use the compact personal template for conversation topics, with their purpose, facts, decisions and current next step. Start an explicitly requested project under `00_OCMI_Sync/personal/10-projects/` with the ordinary project template, including `.ocmi/memory/PLAN.md` and `.ocmi/memory/STATE.md`. A small project can start with one block and one bundle.

Keep editable source and final deliverables in the selected folder by default. Use a bounded task scratch area for reproducible temporary work. If the user names a different delivery path, record that exception and check the exact destination before writing. Record delivery paths and any retained temporary files or evidence needed to resume.

When the user selects an entire topic to become a project, verify the resolved source and destination within the personal store, including links and redirects, check for destination collisions and affected consumers, and verify that the source is recoverable. If a collision or unresolved consumer blocks the move, keep the existing files and record the blocker. Move the whole folder under `10-projects/`, preserving files and history. Check the destination files against the original inventory and verify the old path before changing active instructions or references. If a move fails or is interrupted, use the retained inventory and recovery copy to reconcile both paths before retrying or rolling back. Retain the move and recovery evidence.

After a verified move, establish one active continuation in PLAN and STATE, carrying forward decisions, unfinished work and STOP. Keep superseded topic records reachable as history. Update and check existing catalog entries and affected links to the project.

When only part of a broader topic becomes a project, create the project in `10-projects/`, record the relevant decisions and copy the relevant materials with a reference to the original discussion. Keep the broader topic in place. Moving a project outside `personal/` or sharing it externally requires a separate assignment.

Choose the applicable workflow for the deliverable using the shared catalog named by the current entry. Project-local skills stay with the project. The client discovers native skills and plugins through its own configuration.

## Desktop control

Use task-scoped tools within the current authorization. An operation confined to an approved app, window, browser tab, file set or service can proceed within its scope. Treat any operation that takes over the entire desktop or sends shared mouse or keyboard input as desktop control, even if it is aimed at one window.

Before taking desktop control, describe the specific operation and obtain separate, explicit user approval for that step. A general instruction to work or continue leaves this approval pending. While waiting, continue independent work within the current scope. Use desktop control only for the approved step and return it to the user as soon as the step ends, is interrupted or the approval is withdrawn. Obtain fresh approval for any later takeover. Follow the tool's own permissions and handoff.

## Plugin results

Use the selected plugin's own workflow and supported report storage. Add only verified project consequences to the existing memory; keep one report reference with its checked scope and version. Do not copy full reports into memory or create a second scanner/status ledger. Plugin permissions, storage, account data, and hooks are controlled by the client/provider: follow their actual settings and do not silently reconfigure them or move plugin data into `ToolData` or `00_OCMI_Sync`. If an optional plugin is unavailable, continue with the supported base workflow where it fits and state any capability gap.

## After a completed assignment

Offer a fresh chat once after the agreed assignment is complete, its required checks have passed, and the result is recorded. Apply [memory acceptance](#accepting-memory-updates) to any changed results, checks, decisions, queue or defect status, WIP or STOP and next action. Finish active operations or record their owners, resources, and status.

Look up the next ready item in PLAN by heading or ID, even when the completed item has no successor link. Include existing items that use older names or IDs. Link the ready item directly from STATE. If none is ready, record the reason and who owns any action needed to proceed. Ask the owner to choose only when a decision is actually pending. Naming the next item leaves its start subject to the current authorization.

In the final response, name the completed tasks or assigned result and its key verification. Give the exact next ready item from PLAN, or name the blocker and offer a context recovery prompt. Provide one short, copyable prompt for the same project with `AGENTS.md`, `.ocmi/memory/STATE.md`, and the relevant PLAN reference. The user decides whether to switch chats and controls chat creation, archiving, deletion, and resets. Keep progress, intermediate checks, and pending acceptance of the same assignment in the current chat.

Prompt with a ready bundle — `Read AGENTS.md, .ocmi/memory/STATE.md, and [PLAN reference]. Complete [bundle ID and outcome] under the current constraints, carrying forward any unfinished work.`

Prompt when blocked — `Read AGENTS.md, .ocmi/memory/STATE.md, and [PLAN reference]. Recover context for [bundle ID and outcome] and identify what can proceed while [specific blocker] remains open.`

Project storage is `AGENTS.md`, `.ocmi/memory/` and optional `.ocmi/skills/`. The verified release maintains the common section of `AGENTS.md` and `.ocmi/system/`. STATE is the current continuation; PLAN is the one queue or an entry to its authoritative tracker. Adopt earlier routes preserving history, references, decisions, WIP and STOP. Home `instructions/`, shared `skills/` and portable `00_OCMI_Sync` stay separate; machine binding lives in home `LOCAL.md`.
