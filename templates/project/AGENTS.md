# Project guide

Apply the local rules in this entry. Read [STATE](.ocmi/memory/STATE.md), then its linked PLAN section and the dependencies needed for the current assignment. If the link is absent or stale, locate the item in [PLAN](.ocmi/memory/PLAN.md) using the [resume procedure](.ocmi/system/agent-memory.md#continuing-an-active-assignment).

## Plan and continue

Before creating or revising PLAN, including changes to its structure or queue, read [Planning and task bundles](.ocmi/system/agent-memory.md#planning-and-task-bundles). Check new IDs before delivering the plan.

On a continuation request, resume authorized work first. If none is active, start the next ready bundle within scope and authority. In a fresh chat without that request, recover context and propose the next step.

Keep the agreed endpoint through checks and in-scope fixes in the same chat. Pause affected work at an agreed stop, STOP, a limit or a needed owner decision or authorization. Record the reason and resumption in STATE.

## Execute and verify

Use task-scoped tools under the current authority. Before taking over the entire desktop or using shared mouse or keyboard input, describe the specific step and obtain separate explicit user approval. Return control when the step ends. See [desktop control](.ocmi/system/agent-memory.md#desktop-control).

Use dependencies to identify work that can run in parallel. Follow the [execution procedure](.ocmi/system/agent-memory.md#executing-and-verifying-work) for helpers with separate write paths and clear owners. The main agent checks affected behavior on the integrated result against acceptance criteria.

For an update to OCMI itself, use the [update skill](.ocmi/system/skills/ocmi-update/SKILL.md).

## Project records

Keep knowledge in AGENTS.md, source and relevant `.ocmi/memory/` topics and local skills in `.ocmi/skills/`. Choose [shared skills](.ocmi/system/skills/README.md) by deliverable and run applicable file checks before delivery. Follow local conventions, approved voice samples and the design system as applicable. Label AI assistance only on explicit request. Update the README and human docs when behavior changes. Follow tool and plugin permissions and record verified outcomes in existing memory. Keep secrets out of records and private data out of publications.

## Close the assignment

Record the result, checks, decisions, remaining work or STOP and next step. Close operations or record owners and status. Once verified and recorded, name the completed work and key check, then offer a fresh chat once with a short [handoff prompt](.ocmi/system/agent-memory.md#after-a-completed-assignment). Name AGENTS.md, STATE and the exact next PLAN bundle or the blocker for context recovery. The user decides whether to switch.
