# Project guide

<!-- Add the project's purpose and constraints. -->

## Plan and continue

Read [STATE](.ocmi/memory/STATE.md) for the active assignment, WIP, STOP, owners, pending checks and next action. Read the relevant part of the single [PLAN](.ocmi/memory/PLAN.md) for project scope and ordered blocks. Within a block, each task bundle delivers one integrated, checkable result. Individual tasks have their own verifiable outcomes. Detail the active block's nearest bundles and dependencies first. Keep the exact next ready bundle or its blocker in PLAN.

“Complete the next task bundle according to PLAN” resumes a still-authorized active assignment first. Otherwise start the unambiguous next ready bundle within the current scope and authority. In a fresh chat without a continuation request, recover context and propose the next step.

Work through checks and in-scope fixes in the same chat to complete the agreed assignment. For a bundle, verify that the integrated result meets its acceptance criteria. Pause dependent work at an explicitly agreed stop, STOP, an applicable limit, or when a material owner decision or new authority is required. Record the reason and where to resume in STATE.

## Execute and verify

Use dependencies to decide which tasks can run in parallel. Give suitable helpers bounded outcomes, distinct write paths and clear resource ownership within available capacity. Check the available model and reasoning-effort pairs and specify both where supported. Choose the lowest expected cost through acceptance, including retries. Use lighter pairs for narrow work and stronger pairs for concrete complexity or risk. If a pair is unavailable, choose a supported one or keep the work with the main agent. Distinguish the requested pair from verified model and usage telemetry.

Task owners run relevant checks. The main agent reviews and integrates their work, then checks affected behavior on the integrated result. Reuse evidence that still applies and seek independent review for a specific risk.

## Project records

Keep agent knowledge in AGENTS.md, source and relevant `.ocmi/memory/` topics. Keep reusable project skills in `.ocmi/skills/`. Add direct links for useful optional files when present. PLAN may point to the authoritative external tracker. For a separate adoption, reconcile existing decisions, WIP and STOP, preserve old records and update active links.

Maintain the root README and relevant human docs when behavior changes. Use an available skill suited to the deliverable and apply the same quality checks directly when no skill fits. Write for the audience using verified facts and approved voice samples when available. Label AI assistance only on explicit request. Follow local conventions and use the project design system and render checks when relevant. Keep secrets out of records and verify repository visibility before committing sensitive notes. Keep private data out of published material. Follow actual plugin permissions and placement approvals. Use the plugin's own workflow and record verified outcomes and report references in the existing memory.

## Close the assignment

Record the accepted result, checks, decisions and next action. Settle active work or record its owners and status. Once the integrated result is verified and recorded, offer a fresh chat once in the final response. Name what closed and the key check, then give a short prompt naming AGENTS.md, STATE and the exact next ready bundle in PLAN. If blocked, state the specific condition and give a context recovery prompt. The user decides whether to change chats.
