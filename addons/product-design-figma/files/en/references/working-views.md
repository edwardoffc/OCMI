# Working views in Figma Design

Apply [canvas layout](canvas-layout.md) for each edit. Consult [file structure](file-structure.md) only when choosing or reorganizing pages. Keep behavior, screen decisions and implementation rules with the material they govern. Link to those decisions from other views.

## Find a section

On a small page, use headings and direct links. When sections are hard to scan, add a short index with role or function names where applicable. Link each entry to a compact destination that includes its title, relevant work and a link back to the index. Put the title and work first.

| Page | Group the index by |
| --- | --- |
| User Flows | User task, with roles where responsibilities change the path |
| Wireframes and Designs | Function, using matching section names on both pages |
| Design System | Component family, with separate links to shared foundations, tokens and typography |
| Prototypes | Journey, with a link to its starting point |

Add direct links where readers need them. From a scenario, link to its related screen, recovery state and check. From Wireframes, link to the matching Designs section. Give each destination a direct return path to its source. Keep one entry for a shared flow and link to it from each relevant group. Split an existing page only on request, for example when platforms diverge or sections need room to grow.

## Start with project material

Keep filled examples separate from the reusable template. Leave channels, team roles, sample records, archive entries and scenario IDs out of the starting copy. Keep reusable styles, components and editable placeholders. Add only what the project uses.

Assign stable ASCII IDs to actual scenarios and screens in layer names and references. Translate visible labels and keep IDs identical across languages, links and project checks. Preserve IDs when reordering sections. Use readable titles in navigation and show IDs only where they help readers look up the work.

## User Flows

Keep a simple task on one card. Name the role, goal, trigger, starting conditions, main steps and observable acceptance criterion. Mark proposed, observed or agreed behavior and link evidence or a pending check. Include loading, empty, error and access states where applicable. Share common steps across roles. Link the governing rule.

Diagram decisions, branch outcomes and recovery when order matters. For a rental request, show the selected tool and dates → submit once → confirmed reservation. If another renter wins, preserve the input, mark the conflict and let the user revise dates. If the response is lost, show pending → check the same request ID → show its confirmed result or allow retry only when the service says it is safe. A pending lookup stays pending. Check that only one reservation exists.

Include user, technical and mixed scenarios. For chat products, show representative dialogue at the turns that determine the outcome. For technical behavior, link to the owning repository contract and checks under the same scenario ID. See [Technical and cross-system scenarios](technical-scenarios.md).

## Screens and prototypes

Use the [coverage decision](methods/product-design-and-ux.md) for wires, states and prototype scope. In [working pages](file-structure.md#working-pages), pair wires with detailed views by function. Label the platform once per group. Link journeys to flows and screens by ID. Keep workspace navigation, prototype actions and archive links distinct.

Keep Foundations, Components and, for recurring solutions, Patterns together on one Design System page. Bind instances to shared components and group states with each family. Propose splitting only for a concrete navigation, reuse, ownership or performance issue.

## Replace a draft

Compare each platform separately. A detailed form can replace the layout while an interactive wire still demonstrates draft recovery. Preserve unique behavior. Before retirement, redirect and verify incoming and return links, start points and actions using [linked checks](linked-checks.md). Keep anything uncertain or on hold. Within authority, remove only redundant, unaccepted drafts made by you in this assignment without user edits. User work, earlier or approved material and manual changes require owner approval. A keep request prevails.

## Handoff and Archive

Follow [review and handoff](review.md) for delivery scope and readiness. In Archive, group retired material by origin and record the date, reason and replacement link when known.

## Example of rescheduling an appointment

- **Criterion.** In `S-17`, the original booking stays in place until the customer confirms a new time. Link to `SCR-08` Choose a time and the journey prototype.
- **Failure and recovery.** On `SCR-08`, another customer takes the selected slot. Show “Time unavailable”. The “Choose another time” action returns to the available slots.
- **Check.** From the flow or Handoff, open the unavailable state and project check `T-17A`. Reproduce the conflict, verify the original booking remains while the customer chooses again and confirm that only the new booking remains after success. Link the check back to `S-17`.

For changes across views, use [linked checks](linked-checks.md) on the affected path.
