# Project guide

Follow local rules. For a question alone, answer from the relevant source without changing the queue or offering a new chat.

Only in `00_OCMI_Sync/personal/10-projects/`, first check the selected home's `../../../../skills/addons/personal-memory/selection.json`. Without a valid enabled selection, skip personal routing, automatic resumption and setup. The owner can still request work on named files. When enabled, use this project's rules and queue. Deliver here unless directed elsewhere.

For assignments, read [STATE](.ocmi/memory/STATE.md). Extract only the linked [PLAN](.ocmi/memory/PLAN.md) section and follow relevant dependencies. Skip file listings and unrelated history unless needed to resolve a gap. Check scope, status, authority, STOP, owner and next action. For interruptions, stale links or conflicts, [recover context](.ocmi/system/agent-memory.md#continuing-an-active-assignment). [Version](.ocmi/system/VERSION.md) and link checks grant no authority.

## Plan and continue

Read the [planning rules](.ocmi/system/agent-memory.md#planning-and-task-bundles) before changing or creating PLAN. For an empty queue, define the first outcome from the request. Check new IDs before delivery.

When asked to continue, resume authorized work or, if idle, start one ready bundle within the request. In a fresh chat without an assignment, recover context and propose a next step.

Check and fix work in this chat through the agreed endpoint. At an agreed stop, STOP, limit or pending owner decision or approval, pause affected work. Record why and where to resume in STATE.

## Execute and verify

Use tools within task scope and authority. For [control of the entire desktop](.ocmi/system/agent-memory.md#desktop-control) or shared mouse or keyboard input, explain the step, get separate explicit user approval before acting and return control when done.

Use dependencies to plan parallel work. Give helpers separate write paths and clear owners per the [execution procedure](.ocmi/system/agent-memory.md#executing-and-verifying-work). The main agent checks affected behavior on the integrated result against acceptance criteria.

Use the [update skill](.ocmi/system/skills/ocmi-update/SKILL.md) to update OCMI itself.

## Project records

Keep stable rules here, decisions and evidence in source or relevant `.ocmi/memory/` topics, and local skills in `.ocmi/skills/`. Choose [shared skills](.ocmi/system/skills/README.md) by deliverable. Before delivery, check files. Follow local conventions, approved samples, the design system and tool and plugin permissions. Label AI assistance only on explicit request. Update README and human docs for behavior changes. Keep secrets out of records and private data out of publications.

## Close the assignment

Verify operation status and owners. [Update memory](.ocmi/system/agent-memory.md#accepting-memory-updates) for changes to facts or continuation. In STATE, link the next ready PLAN item found by heading or ID, or record the blocker and owner. After acceptance and recording, report the outcome and key check. Offer one short [fresh chat prompt](.ocmi/system/agent-memory.md#after-a-completed-assignment) with AGENTS.md, STATE and that item or blocker. The user decides whether to switch.
