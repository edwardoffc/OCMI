# Project work

For a fresh project folder without OCMI records or AGENTS.md, use the verified delivery's `tools/Initialize-OcmiProject.ps1 -Delivery $delivery -ProjectPath $project -Language en -HomePath $root`. Use `-Autonomous` in place of HomePath for an independent local system. Keep existing entries for preserving adoption. Register the returned connected ID with `tools/Invoke-OcmiRegistry.ps1 -Mode Register -HomePath $root -ProjectPath $project -ProjectId $id`. Add `-Overview` only with permission. For a shared queue pass its agreed UUID as QueueId at creation and the approved absolute PLAN.md as QueuePath on both calls. Use `-Mode Rebind -PreviousPath $old` only after confirming a move. Never copy a project ID onto a namesake.

For a continuation check add `-CheckContinuation` to the resolver and confirm any shared QueuePath explicitly. The local route works without HomePath. An unavailable shared queue blocks resumption. Read the actual STOP and owner before acting.

Start with the selected project's AGENTS.md. Use its own rules, skills and memory. A connected project names its ID in `.ocmi/project.json`. Use the explicitly selected home and its reverse project binding. Run the verified `tools/Resolve-OcmiBase.ps1 -ProjectPath $project -HomePath $root` when needed. A successful lookup establishes a location only. With no confirmed binding, stay local. Never search drives, guess a parent or recreate an inaccessible shared queue.

For an assignment read STATE and the single linked PLAN section with relevant dependencies. Confirm authority, owner, scope, STOP and endpoint. Resume authorized work with its pending checks. Preserve work in progress. When blocked, record the reason, owner and resumption point. A question alone changes nothing.

Keep one queue. Give each bundle a verifiable outcome, stable ID and dependencies. Check affected behavior, then read back changed records and their links. Check operation status separately. For desktop or shared input, explain the step, get separate explicit approval and return control when done. Do not open personal files or share data across projects without authorization.

Before planning read [numbering and bundle rules](guide.md#planning-and-task-bundles). For acceptance use [check scope and stopping conditions](guide.md#executing-and-verifying-work). For interruptions see [recovery](guide.md#continuing-an-active-assignment).

For valuable suggestions, idea capture or review, see [project ideas](guide.md#project-ideas).

For repeated searches, impact and first connection see the [project index](guide.md#project-index). Offer a full pass only on first connection to an existing project.
