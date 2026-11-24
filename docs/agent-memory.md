# Agent memory guide

Use plain files and keep each fact in one authoritative place. The project `AGENTS.md` is the direct entry: it states the project purpose and constraints and links to the current work and relevant topics. Do not add a mandatory index hop.

Treat about 200 lines in `AGENTS.md` as a review threshold, not a truncation limit. Keep human-facing guidance concise and maintain it when behavior changes; agents use topic memory as their technical working source. Preserve accepted decisions until an authorized superseding decision records the reason and scope. A proposal alone does not supersede an accepted decision.

## Human documents

Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance.

## Project topics

- `STATE.md`: current continuation, unfinished work or STOP, owned active operations, last relevant check, and next action.
- `PLAN.md` holds the single project plan, from ordered major outcomes to the active block’s next ready bundle. Reuse an existing authoritative tracker by reference.
- `DECISIONS.md`: accepted decisions, their reason and scope, and the basis. Mark proposals as proposals; state when a decision supersedes another.
- `BUGS.md`: known product defects, symptom or reproduction, impact, status, and fix/check or issue reference. Use an existing issue tracker instead of duplicating live status.
- `LESSONS.md`: verified reusable prevention from a mistake; link a defect when relevant. Do not use as a diary or failure-log copy.
- `STYLE.md`: project conventions not already defined by formatter, linter, or design settings; link those settings.
- `CODEMAP.md`: concise component and entry-point orientation, important contracts, and relevant tests or commands. Verify locations against current source.
- `topics/`: optional focused knowledge files only when a topic warrants one; link each directly from the project entry.

Small projects can begin with only the project entry and current work. Add topic files when they contain useful information. During continuation, read the entry, current work, and relevant topics; do not load every topic or archive by default. Update durable records after meaningful changes, not after each command. Keep detailed logs and history in their appropriate retained locations and link them when needed.

## Planning and task bundles

Keep one PLAN for starting, resuming, or revising a project. Record goals, scope, constraints, and major dependencies. Order blocks by their major outcomes and dependencies. Give each block acceptance criteria and identify decisions for the owner. Link changes to their reasons and preserve earlier criteria. After accepting the required results and block-wide checks, summarize the closed block with its date, outcome, evidence, and outstanding exceptions. Keep its detailed history accessible by reference.

On entering the active block, arrange its task bundles in the order their outcomes are needed. A **task bundle** combines related tasks into one integrated, verifiable outcome and is the normal assignment. An explicitly selected standalone task is also valid. When a bundle would require keeping too many separate decisions, changes, or verification results in one chat, split it at outcomes that can be accepted independently. Size bundles by context, scope, and risk. A long required check can belong to the same bundle. Each **task** has one independently verifiable result and can include a checklist of implementation steps.

Detail the nearest bundles first. Give each a stable ID, outcome, status, and acceptance for the integrated result. Give each near-term task a stable ID, expected result, status, observable acceptance, and relevant dependencies. Apply project-wide quality requirements as well. Record significant dependencies and opportunities to work in parallel. Parallel tasks need independent, nonconflicting paths, isolated or explicitly owned resources, and enough capacity. The main agent integrates the results and runs the required checks. Keep one exact next ready bundle in PLAN or record the specific blocker. Record the chosen assignment, endpoint, authority, WIP, and pending checks in STATE.

Plan checks where evidence can confirm a result or change the next action. For a meaningful check, record what to prove, how to check it, and what follows. Continue in the same chat through intermediate checks and fixes within the agreed endpoint and authority. Pause dependent work at an agreed stopping point or STOP, at an applicable limit, or when an owner decision or required approval is pending. A newly added check leaves the agreed stopping point in place. Record the reason, what remains open, and where to resume in STATE.

## Continuing an active assignment

After an interruption or context compaction, recover the active assignment from current directions, the task and `STATE.md`, and any relevant retained scope or approval records. If the authority still applies, continue from the next pending action without asking for the same authorization again. Carry forward current constraints, WIP, STOP, active operations with their owners, and pending checks. Earlier recovery-only prompts and STARTs that are historical or were never issued do not replace a current assignment.

“Complete the next task bundle according to PLAN” resumes the still-active assignment first. With no active assignment, start the one next ready bundle in PLAN within the requested scope and current authority. Carry it through its required checks and record the result without repeated handoffs. Resolve a materially unclear assignment or endpoint before undertaking the affected work.

Honor a STOP or expired authority. If conflicting or missing information prevents you from establishing authority for an action, clarify that point before acting. Follow actual tool permissions and required approvals. In a fresh chat without a current instruction to continue, recover the relevant state and propose the next step. Leave active operations with their recorded owners.

## Personal topics

Personal memory is optional and separate from project memory. `00_OCMI_Sync/coordinator/` holds shared coordinator topics; `00_OCMI_Sync/personal/` holds private personal topics. Each topic should say what it is for and contain only its facts, decisions, and current next step. Open a topic only when relevant and authorized. A folder name or cloud copy does not grant access, expose files to a chat, synchronize chats, or authorize another agent.

Skills are optional aids for a demonstrated task need. Select relevant skill sources explicitly; these plain files neither install skills nor make arbitrary skill folders discoverable.

## Plugin results

Use the selected plugin's own workflow and supported report storage. Add only verified project consequences to the existing memory; keep one report reference with its checked scope and version. Do not copy full reports into memory or create a second scanner/status ledger. Plugin permissions, storage, account data, and hooks are controlled by the client/provider: follow their actual settings and do not silently reconfigure them or move plugin data into `ToolData` or `00_OCMI_Sync`. If an optional plugin is unavailable, continue with the supported base workflow where it fits and state any capability gap.

## After a completed assignment

Offer a fresh chat once after the agreed assignment is complete, its required checks have passed, and the result is recorded. Update the relevant records with the results and checks, decisions or changes to the plan and bug status, any remaining WIP or STOP, and the next action. Finish active operations or record their owners, resources, and status.

In the final response, name the completed tasks or assigned result and its key verification. Give the exact next ready bundle from PLAN, or name its blocker and offer a context recovery prompt. Provide one short, copyable prompt for the same project with `AGENTS.md`, `.ocmi/memory/STATE.md`, and the relevant PLAN reference. The user decides whether to switch chats and controls chat creation, archiving, deletion, and resets. Keep progress, intermediate checks, and pending acceptance of the same assignment in the current chat.

Prompt with a ready bundle — `Read AGENTS.md, .ocmi/memory/STATE.md, and [PLAN reference]. Complete [bundle ID and outcome] under the current constraints, carrying forward any unfinished work.`

Prompt when blocked — `Read AGENTS.md, .ocmi/memory/STATE.md, and [PLAN reference]. Recover context for [bundle ID and outcome] and identify what can proceed while [specific blocker] remains open.`

Canonical project storage is AGENTS.md + .ocmi/memory/ + .ocmi/skills/. STATE is the current continuation; PLAN is the one queue or an entry to its authoritative tracker. Optional topic templates are prompts for useful content, not a requirement to instantiate empty ledgers. Adopt old active routes preserving history, references, accepted decisions, WIP and STOP; update active links into .ocmi. Home instructions/, optional shared skills/ and portable 00_OCMI_Sync stay separate; machine binding lives at home root LOCAL.md.
