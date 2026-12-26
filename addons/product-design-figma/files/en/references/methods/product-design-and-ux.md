# Product behavior and UX

Use this method to work out structure, navigation, task flows, screen states and recovery once the goal and enough evidence are established.

1. List the roles, objects, permissions and entry points relevant to the goal. Group navigation by the work people need to do. Preserve established product terms.
2. Trace each important path from trigger to a visible outcome. Record decisions, handoffs and state changes. Add interruptions or failure paths when they change the next action or risk. State how people resume, retry or verify completion.
3. Choose the least expensive way to settle each open question. Start with a static wire for uncertain layout. Note a data change. Use a component variant for a recurring local difference such as a disabled action. Add a separate view where layout, decisions or risk change, such as a desktop table becoming phone cards or a failed submission needing correction. Show what survives and how to recover. Stop when only values vary.
4. Give observable acceptance checks for each relevant role, including denial, pending and partial outcomes. Keep calculations, retry conditions, contracts and exhaustive test matrices in their project sources. Link the relevant checks.

## Prototype scope

For a simple read-only path, a note and a wire can suffice. Prototype key journeys and difficult transitions where interaction matters, such as preserving input after an interruption. Identify the start, actions, decisions, exits and recovery. A fully clickable product requires an explicit request. When asked, cover every agreed function and platform end to end, including meaningful exceptions and navigation back. State which data, delays, payments or integrations are simulated. Confirm coverage against the request before stopping.

[Upstream method](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/product-design-and-ux/SKILL.md).
