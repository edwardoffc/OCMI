# Working views in Figma Design

Apply [canvas layout](canvas-layout.md) for each edit. Consult [file structure](file-structure.md) only when choosing or reorganizing pages. Keep behavior, screen decisions and implementation rules with the material they govern. Link to those decisions from other views.

## Scenarios and Criteria

Give each scenario a stable ID. Record its actor, goal, outcome, observable acceptance criterion and evidence. Mark the flow as observed, proposed or accepted. Link the observation or decision and record a pending check when evidence is still due. Cover the main path and applicable loading, empty, error, access, alternative and recovery states. Show what triggers each material branch and where it ends or rejoins the main path.

Group the catalog by role when responsibilities change the flow or by goal when paths diverge by intent. Give shared paths one entry and link to it from the relevant groups. Diagram the principal journeys, material branches and recovery. Use lines where they clarify relationships. Keep secondary cases in compact linked entries with criteria and evidence as the catalog grows to hundreds. Link the group index to sections and each entry to the details it needs.

Include user, technical and mixed scenarios. For chat products, show representative dialogue at the turns that determine the outcome. For technical behavior, link to the owning repository contract and checks under the same scenario ID. See [Technical and cross-system scenarios](technical-scenarios.md).

## Wireframes, Designs and Prototypes

- Use separate pages for Wireframes, Designs and Prototypes by default. Group Wireframes and Designs by function. Use Wireframes for structure and Designs for final screens. Give each screen a stable ID and show its relevant platform and states. Model data changes as screen states and reusable visual or interactive variations as component variants. Use linked component instances in screens.
- Group Prototypes by journey. Choose wireframe or final-screen fidelity for the question under review. Link the scenario and relevant screens by ID. Show the interactions that drive the journey, including meaningful branches and recovery. Keep working navigation, product interactions and archive links distinct.
- Split a working page when navigation gets crowded, sections need to grow independently or platforms diverge. Preserve links to the affected material.

## Design System, Handoff and Archive

Keep one navigable Design System by default. Index foundations, tokens, typography, components, states and variants. Split it when a group needs independent navigation or maintenance. Use the relevant foundations even for projects without screens.

In Handoff, link the approved scenario and screens, responsive behavior, exceptions, implementation checks and open implementation questions. In Archive, group retired material by origin and add its date, reason and replacement link when known. Move legacy combined pages only on request. Carry active decisions with their material and put retired content in Archive.

## Example

For `S-17` Reschedule an appointment, link the accepted criterion to `SCR-08` Choose a time and the journey prototype. In the prototype, selecting a time another customer just booked opens an unavailable state with an action to return to the available times. The Handoff entry links `S-17`, `SCR-08`, the prototype and the check that the original booking stays in place until a new time is confirmed. Keep the criterion under `S-17`.

For changes across views, use [linked checks](linked-checks.md) on the affected path.
