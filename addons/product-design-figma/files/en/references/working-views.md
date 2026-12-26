# Working views in Figma Design

Apply [canvas layout](canvas-layout.md) for each edit. Consult [file structure](file-structure.md) only when choosing or reorganizing pages. Keep behavior, screen decisions and implementation rules with the material they govern. Link to those decisions from other views.

## Find a section

On a small page, use headings and direct links. When sections are hard to scan, add a short index with role or function names where applicable. Link each entry to a compact destination that includes its title, relevant work and a link back to the index. Put the title and work first.

| Page | Group the index by |
| --- | --- |
| User Flows | User task, with roles where responsibilities change the path |
| Wireframes and Designs | Function, using matching section names on both pages |
| Design System | By purpose — Brand if present, Foundations, Components and Patterns when needed. Group components by family |
| Prototypes | Journey, with a link to its starting point |

From each criterion follow the same scenario ID to the exact screen, exception, recovery and prototype start on each relevant platform and back. Link wires to matching designs. Keep an unmatched wire clearly marked until its unique decisions are covered. Preserve approved shortcuts, external deep links and returns. A prototype action changes product state. Keep it distinct from workspace links.

For a growing “Resources” list, ask what decision each link helps here. Keep a shortcut to the equivalent phone state beside the desktop exception. Group references by use or propose relocating unrelated material. Check incoming paths before moving anything. Never prune by count. Maintain one shared flow across roles.

## Start with project material

Keep filled examples separate from the reusable template. Leave channels, team roles, sample records, archive entries and scenario IDs out of the starting copy. Keep reusable styles, components and editable placeholders. Add only what the project uses.

Assign stable ASCII IDs to actual scenarios and screens in layer names and references. Translate visible labels and keep IDs identical across languages, links and project checks. Preserve IDs when reordering sections. Use readable titles in navigation and show IDs only where they help readers look up the work.

## User Flows

Keep a simple task on one card. Name the role, goal, trigger, starting conditions, main steps and observable acceptance criterion. Mark proposed, observed or agreed behavior and link evidence or a pending check. Include loading, empty, error and access states where applicable. Share common steps across roles. Link the governing rule.

If an action can be safe or dangerous, draw a decision in the flow. Preserve the shared control and its bindings. Show conditions and permitted actions on the branches. Keep tool and dates through interruption. Link the [contract and check](technical-scenarios.md).

- Confirmed unsent → send once.
- Possibly sent → block resubmission. Look up the original ID. Still unknown → stay pending, check again or get help.
- Final rejection → show the conflict. Revise dates and submit anew only as the contract allows.
- Success → show the confirmed reservation and stop. Verify exactly one reservation even after reconnecting.

Include user, technical and mixed scenarios. For chat products, show representative dialogue at the turns that determine the outcome. For technical behavior, link to the owning repository contract and checks under the same scenario ID. See [Technical and cross-system scenarios](technical-scenarios.md).

## Screens and prototypes

Use the [coverage decision](methods/product-design-and-ux.md) for wires, states and prototype scope. In [working pages](file-structure.md#working-pages), pair wires with detailed views by function. Label the platform once per group. Link journeys to flows and screens by ID. Keep workspace navigation, prototype actions and archive links distinct.

On one Design System page, separate Foundations (values and variables), Components (reusable families with variants and states) and recurring Patterns (applied examples) into clearly titled areas. Use native sections where useful and compatible. At overview zoom point to each region. Mixed rows fail even with correct labels. Follow local links to a specific variable, family state and application. Check the title, binding, editable example and return on arrival. Keep simple libraries free of empty areas or redundant indexes. Split only for a concrete need.

When the file shows the product’s visual identity, place [Brand](brand.md) above Foundations. Give it a title visible at overview zoom and a separate link in any Design System index.

## Replace a draft

Compare each platform separately. A detailed form can replace the layout while an interactive wire still demonstrates draft recovery. Preserve unique behavior. Before retirement, redirect and verify incoming and return links, start points and actions using [linked checks](linked-checks.md). Keep anything uncertain or on hold. Within authority, remove only redundant, unaccepted drafts made by you in this assignment without user edits. User work, earlier or approved material and manual changes require owner approval. A keep request prevails.

## Handoff and Archive

Follow [review and handoff](review.md) for delivery scope and readiness. In Archive, group retired material by origin and record the date, reason and replacement link when known.

## Example of rescheduling an appointment

- **Criterion.** In `S-17`, the original booking stays in place until the customer confirms a new time. Link to `SCR-08` Choose a time and the journey prototype.
- **Failure and recovery.** On `SCR-08`, another customer takes the selected slot. Show “Time unavailable”. The “Choose another time” action returns to the available slots.
- **Check.** From the flow or Handoff, open the unavailable state and project check `T-17A`. Reproduce the conflict, verify the original booking remains while the customer chooses again and confirm that only the new booking remains after success. Link the check back to `S-17`.

For changes across views, use [linked checks](linked-checks.md) on the affected path.
