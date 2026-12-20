# Working views in Figma Design

Apply [canvas layout](canvas-layout.md) for each edit. Consult [file structure](file-structure.md) only when choosing or reorganizing pages. Keep behavior, screen decisions and implementation rules with the material they govern. Link to those decisions from other views.

## Find a section

On a small page, use headings and direct links. When sections are hard to scan, add a short index with role or function names where applicable. Link each entry to a compact destination that includes its title, relevant work and a link back to the index. Put the title and work first.

| Page | Group the index by |
| --- | --- |
| Scenarios and Criteria | Role when responsibilities change the path, otherwise goal |
| Wireframes and Designs | Function, using matching section names on both pages |
| Design System | Component family, with separate links to shared foundations, tokens and typography |
| Prototypes | Journey, with a link to its starting point |

Add direct links where readers need them. From a scenario, link to its related screen, recovery state and check. From Wireframes, link to the matching Designs section. Give each destination a direct return path to its source. Keep one entry for a shared flow and link to it from each relevant group. Split an existing page only on request, for example when platforms diverge or sections need room to grow.

## Start with project material

Keep filled examples separate from the reusable template. Leave channels, team roles, sample records, archive entries and scenario IDs out of the starting copy. Keep reusable styles, components and editable placeholders. Add only what the project uses.

Assign stable ASCII IDs to actual scenarios and screens in layer names and references. Translate visible labels and keep IDs identical across languages, links and project checks. Preserve IDs when reordering sections. Use readable titles in navigation and show IDs only where they help readers look up the work.

## Scenarios and Criteria

For each scenario, record the actor, goal, outcome, observable acceptance criterion and evidence. Mark the flow as observed, proposed or accepted. Link the observation or decision and record a pending check when evidence is still due. Cover the main path and applicable loading, empty, error, access, alternative and recovery states. Show what triggers each material branch and where it ends or rejoins the main path.

Diagram the main journeys, significant branches and recovery. Use lines where they clarify relationships. Even in a catalog of hundreds, secondary cases can stay in compact entries with criteria, evidence and links to details.

Include user, technical and mixed scenarios. For chat products, show representative dialogue at the turns that determine the outcome. For technical behavior, link to the owning repository contract and checks under the same scenario ID. See [Technical and cross-system scenarios](technical-scenarios.md).

## Screens and prototypes

For new files, follow the page order in [Working pages](file-structure.md#working-pages). Keep existing layouts unless asked to change them. Show structure in Wireframes and final screens in Designs. Identify the platform and relevant states for each screen. When a platform or channel applies to a whole group, name it once at group level. Model data changes as screen states and reusable visual or interactive differences as component variants. Use linked instances. Keep states and variants with their component family in Design System.

Choose wireframes or final screens to suit the question the prototype tests. Link the journey to the scenario and screens by ID. Show the actions, branches and recovery steps. Keep navigation between working sections separate from prototype controls and archive links.

## Handoff and Archive

In Handoff, link the approved criterion to the project check. Include the relevant screens, states, prototype and recovery path. For a flow without screens, link the event or dialogue to its expected outcome and contract. Include responsive behavior, exceptions and open implementation questions where applicable. In Archive, group retired material by origin and record the date, reason and replacement link when known.

## Example of rescheduling an appointment

- **Criterion.** In `S-17`, the original booking stays in place until the customer confirms a new time. Link to `SCR-08` Choose a time and the journey prototype.
- **Failure and recovery.** On `SCR-08`, another customer takes the selected slot. Show “Time unavailable”. The “Choose another time” action returns to the available slots.
- **Check.** From Handoff, open the unavailable state and project check `T-17A`. Reproduce the conflict, verify the original booking remains while the customer chooses again and confirm that only the new booking remains after success. Link the check back to `S-17`.

For changes across views, use [linked checks](linked-checks.md) on the affected path.
