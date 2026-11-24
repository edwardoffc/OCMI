# Agent memory guide

Use plain files and keep each fact in one authoritative place. The project `AGENTS.md` is the direct entry: it states the project purpose and constraints and links to the current work and relevant topics. Do not add a mandatory index hop.

Treat about 200 lines in `AGENTS.md` as a review threshold, not a truncation limit. Keep human-facing guidance concise and maintain it when behavior changes; agents use topic memory as their technical working source. Preserve accepted decisions until an authorized superseding decision records the reason and scope. A proposal alone does not supersede an accepted decision.

## Human documents

Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance.

## Project topics

- `STATE.md`: current continuation, unfinished work or STOP, owned active operations, last relevant check, and next action.
- `PLAN.md` holds the single project plan, from ordered major outcomes to the active block's next task. Reuse an existing authoritative tracker by reference.
- `DECISIONS.md`: accepted decisions, their reason and scope, and the basis. Mark proposals as proposals; state when a decision supersedes another.
- `BUGS.md`: known product defects, symptom or reproduction, impact, status, and fix/check or issue reference. Use an existing issue tracker instead of duplicating live status.
- `LESSONS.md`: verified reusable prevention from a mistake; link a defect when relevant. Do not use as a diary or failure-log copy.
- `STYLE.md`: project conventions not already defined by formatter, linter, or design settings; link those settings.
- `CODEMAP.md`: concise component and entry-point orientation, important contracts, and relevant tests or commands. Verify locations against current source.
- `topics/`: optional focused knowledge files only when a topic warrants one; link each directly from the project entry.

Small projects can begin with only the project entry and current work. Add topic files when they contain useful information. During continuation, read the entry, current work, and relevant topics; do not load every topic or archive by default. Update durable records after meaningful changes, not after each command. Keep detailed logs and history in their appropriate retained locations and link them when needed.

## Planning and checkpoints

Use the same plan when starting a project, taking up an existing project, or revising its direction. Put project goals, scope, constraints, and major dependencies in the plan. Order the blocks by their intended outcomes and dependencies. Give each block acceptance criteria and record decisions the owner needs to make. Update future blocks as decisions and dependencies change, preserving accepted criteria and the reasons for changes. Close a block after accepting its required results and any block-wide checks. Keep a compact entry with the acceptance date, result, evidence reference, and outstanding exceptions. Keep earlier criteria and history accessible through references.

On entering the selected block, turn its outcome and criteria into an ordered set of tasks and checkpoints in the plan. The agent prepares this breakdown and seeks owner input for material decisions or changes in scope or authority. Group related tasks into a workstream when they share an intermediate outcome and acceptance criteria. Give each task one assignable, independently verifiable result and keep implementation steps in a checklist. A step warrants its own task if it has a separate outcome, owner, or downstream dependency.

Give near-term tasks a stable ID, expected result, status, observable acceptance criteria, and relevant dependencies. Apply project-wide quality requirements alongside task criteria. Detail the immediate work first and refine later tasks under the same agreed endpoint. Identify the exact next ready task by ID, or record the specific condition blocking progress. Record the selected plan item, agreed endpoint, progress, applicable limits, pending checks, and next action in STATE.

Assess implementation difficulty, uncertainty, and the impact of a mistake. Put checkpoints where evidence could confirm the outcome or change what comes next. Related routine tasks can share a check. Use an early experiment for consequential technical uncertainty and check affected components together when they interact. At each checkpoint, record what to prove, how to check it, and what follows.

“Work until complete” applies to the selected task, workstream, or block and its agreed criteria. “Until the next checkpoint” binds to the existing planned or explicitly agreed checkpoint at the start of the assignment. If new evidence calls for another interim check, carry it out within scope and retain the agreed endpoint unless a scope change is agreed. Resolve an unnamed target from an unambiguous active assignment in STATE and clarify when the scope or endpoint is materially unclear.

After an interim check passes, record the result, update the successor in the plan, and continue in the same chat when the next task is within the agreed endpoint, scope, and current authority. Fix technical failures within scope. Pause the affected work at STOP, at an applicable time or quota limit, or when proceeding requires an unresolved owner decision or authorization to change scope. Leave unfinished work open and record where to resume.

- If the agreed endpoint is checked integration through the normal migration and application paths, a new intermediate migration check can provide evidence and guide fixes. Continue until the integrated checks pass.
- If an assignment depends on who may confirm an overpayment after a reversal, explain the options and consequences to the owner and pause the dependent work for that decision.

## Continuing an active assignment

After an interruption or context compaction, recover the active assignment from current directions, the task and `STATE.md`, and any relevant retained scope or approval records. If the authority still applies, continue from the next pending action without asking for the same authorization again. Carry forward current constraints, WIP, STOP, active operations with their owners, and pending checks. Earlier recovery-only prompts and STARTs that are historical or were never issued do not replace a current assignment.

When the user asks to continue according to the plan, give priority to any still-active assignment. If the previous assignment has ended and the plan identifies one unambiguous next ready task, start that task within the requested scope and current authority.

Honor a STOP or expired authority. If conflicting or missing information prevents you from establishing authority for an action, clarify that point before acting. Follow actual tool permissions and required approvals. In a fresh chat without a current instruction to continue, recover the relevant state and propose the next step. Leave active operations with their recorded owners.

## Personal topics

Personal memory is optional and separate from project memory. `00_OCMI_Sync/coordinator/` holds shared coordinator topics; `00_OCMI_Sync/personal/` holds private personal topics. Each topic should say what it is for and contain only its facts, decisions, and current next step. Open a topic only when relevant and authorized. A folder name or cloud copy does not grant access, expose files to a chat, synchronize chats, or authorize another agent.

Skills are optional aids for a demonstrated task need. Select relevant skill sources explicitly; these plain files neither install skills nor make arbitrary skill folders discoverable.

## Plugin results

Use the selected plugin's own workflow and supported report storage. Add only verified project consequences to the existing memory; keep one report reference with its checked scope and version. Do not copy full reports into memory or create a second scanner/status ledger. Plugin permissions, storage, account data, and hooks are controlled by the client/provider: follow their actual settings and do not silently reconfigure them or move plugin data into `ToolData` or `00_OCMI_Sync`. If an optional plugin is unavailable, continue with the supported base workflow where it fits and state any capability gap.

## After a coherent task

Offer an optional fresh chat once in the final response after the named, agreed assignment is complete, its required checks on the integrated result have passed, and its result is recorded. It may be a single task, including one within an open workstream or block. A progress report, a completed stage within the same assignment, or a checkpoint awaiting a required check or acceptance belongs in the current chat. When closing the assignment, update relevant memory with the result and checks, decisions or changes to the plan and bug status, remaining work or STOP, and the next action. Settle active workers and processes or record their owners, resources, and status.

In the final response, name the task or related tasks closed and their result, give the key verification evidence, and explain why this is the agreed handoff point. Identify the exact next ready task from the plan. If none is ready, name the specific blocker or pending decision and ask the new chat to recover the current context. Include a short copyable prompt for the same project with `AGENTS.md`, `.ocmi/memory/STATE.md`, and the relevant plan reference. Leave the choice to switch or stay, and all chat creation, archiving, deletion, and resets, to the user. Active operations stay with their recorded owners. Keep the suggestion short enough to use directly from the answer and rely on existing project memory for details. Avoid promises of fixed token savings or usage reset.

Prompt with a ready task — `Read AGENTS.md and .ocmi/memory/STATE.md. Continue [task ID and result] from [plan reference], respecting current constraints and unfinished work.`

Prompt when a decision is pending — `Read AGENTS.md, .ocmi/memory/STATE.md, and [plan reference]. Recover the current context and identify what can proceed pending [specific decision]. Keep historical assignments closed.`

Canonical project storage is AGENTS.md + .ocmi/memory/ + .ocmi/skills/. STATE is the current continuation; PLAN is the one queue or an entry to its authoritative tracker. Optional topic templates are prompts for useful content, not a requirement to instantiate empty ledgers. Adopt old active routes preserving history, references, accepted decisions, WIP and STOP; update active links into .ocmi. Home instructions/, optional shared skills/ and portable 00_OCMI_Sync stay separate; machine binding lives at home root LOCAL.md.
