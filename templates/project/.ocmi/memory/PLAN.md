# Work plan

<!-- Keep one plan. If an authoritative tracker already exists, link to it here and point to its active block and next ready bundle. -->

## Project and block order

- Goals — [what the project should achieve]
- Scope and constraints — [agreed boundaries and applicable limits]
- Major dependencies — [prerequisites that affect the order of work]
- Owner decisions — [decision needed, affected blocks, and status or reference]

List the active and future blocks in the order their major outcomes are needed. Preserve accepted criteria and link the reason when the plan changes.

Use the ID formats shown below for new entries and titles that describe their results. IDs are unique and stable within the project. PLAN records ordering, membership and dependencies. Preserve existing IDs and references.

1. **BLOCK-001 [Major outcome]** — [status]
   - Acceptance — [required results and any block-wide checks]
   - Dependencies and owner decisions — [relevant prerequisites and decision references]

## Active block

Selected block — [block ID and outcome]

Bundle order — [bundle IDs and outcomes in the order they are needed]

Next ready bundle — [exact ID and outcome of the one bundle to start, or the specific blocker]

Plan the active block as ordered **task bundles**. Each bundle has one integrated, verifiable outcome and normally forms one assignment. An explicitly selected standalone task is also valid. Use separate bundles for independently acceptable outcomes or when context, scope, or risk calls for separate acceptance. A long required check can stay in the same bundle. Each **task** has one independently verifiable result. Keep implementation steps in its checklist.

### BUNDLE-001 [Integrated outcome]

- Status — [planned, active, blocked, or accepted]
- Acceptance — [observable criteria and checks for the integrated result]
- Dependencies and owner decisions — [prerequisites, constraints, and links, when relevant]
- Parallel work, when feasible — [independent tasks, nonconflicting paths, isolated or owned resources, and capacity]

1. **TASK-001 [Expected result]** — [status]
   - Acceptance — [observable criteria alongside project-wide requirements]
   - Dependencies — [relevant tasks or decisions]
   - Checks, when useful — [what to prove, how to check it, and what follows]
   - Steps, when useful
     - [ ] [Implementation step]

Detail the nearest work first. A bundle is ready when its required inputs and decisions allow it to start within current authority. Once the integrated result passes its checks, record acceptance and update the next ready bundle or blocker. Use [STATE](STATE.md) for the active assignment and point of resumption, and [AGENTS.md](../../AGENTS.md) for execution and handoff.

## Completed blocks

Close a block after its required results and block-wide checks are accepted. Preserve earlier criteria and detailed history by reference.

- **[Block ID]** — [acceptance date and result]. [Evidence and earlier criteria or history]. [Outstanding exceptions, if any].
