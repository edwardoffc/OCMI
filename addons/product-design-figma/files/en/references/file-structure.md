# Design file structure

When Figma is chosen, keep one main Design file where practical. Add only destinations that help someone work. One timer may need a single view. For a larger file, use Start Here for navigation and Product Map for shared context. Combine them when that is clearer. Respect [canvas preferences](canvas-layout.md).

## Start Here

“Check a booking” opens User Flows. Choose the scenario there or in a platform catalog. Leave requested, urgent or frequently used shortcuts on Start Here and state their purpose. For unexplained partial lists propose moving the entries to the local index, checking incoming links and approval first. Never fill out a second directory. Add a journey locally and find it from the existing entry. Change Start Here only for a new reader need.

Place the editable 1920 × 1080 [File Cover](file-cover.md) on the left and the grouped index on the right, with their top edges aligned. Open the index with the product name and a short introduction that says who it serves and what it helps them do. Group the cards under headings that reflect the reader's tasks. Use one card per destination, with a clear heading, a useful description and a discreet direct link to the relevant page or section.

- **Understand the product**. Open `Product Map` for the brief, audience and goals.
- **Describe behavior**. Open `User Flows` for flows, states and acceptance criteria.
- **Build the interface**. Open `Wireframes` for screen structure, `Design System` for reusable elements and `Designs` for final screens.
- **Test and hand off**. Open `Prototypes` for interactive paths and `Handoff` for approved work and implementation checks.

List `Design System` before `Designs` when both are present. Keep archive links apart from current work.

## Working pages

| Page | What belongs there |
| --- | --- |
| `Start Here` | The editable cover and grouped index of working material. |
| `Product Map` | The combined discovery entry for the brief, journeys, product structure and economics. |
| `User Flows` | Goals, roles, important branches and acceptance criteria. |
| `Wireframes` | Static screen structure grouped by function. |
| `Design System` | When the team needs identity assets, place [Brand](brand.md) above Foundations. Link to tokens and type in Foundations, states and variants in Components, and recurring solutions in Patterns when useful. Keep these on one page by default. |
| `Designs` | Final screens grouped by function. |
| `Prototypes` | Interactive paths grouped by journey. |
| `Handoff` | Links to approved work, responsive behavior, exceptions and open implementation questions. Keep decisions with the material they govern. |
| `Archive` | Retired material grouped by origin, with a date, reason and replacement link when known. Keep archive links distinct from working navigation and product interactions. |

This is a menu. Keep only actual destinations, in this order where useful. Skip screen pages for a service without screens. Use the target platform names in place of Designs where layouts diverge. Keep a single User Flows page grouped by task. When a reader cannot find a branch or teams maintain different parts, propose splitting by domain or into User Scenarios, User Flows and Acceptance Criteria. Explain the benefit and keep a direct path from goal to outcome and back.

Keep existing Scenarios and Criteria, local names, IDs and manual layout. Reorganize only by agreement. After a move, verify the overview, landing at working zoom, return paths, checks and prototype entry points.

Existing pages can serve more than one purpose. For example, `Prototype and States` can hold prototypes, `Handoff and Testing` can link checks and `Decisions and Archive` can contain both current and retired decisions. Keep current decisions with the work they govern. See [Working views](working-views.md) for scenarios, screens and prototypes.

## Reuse a template

Work in an authorized copy. Before editing, inventory its pages, variables, text styles, bound instances, placeholders, links and prototype actions. If you compare a populated reference with a clean template, use each copy's own starting inventory.

Replace sample text and images only in the copy. Use project content or neutral, editable placeholders. For a [reusable starting point](working-views.md#start-with-project-material), check for leftover examples in nested instances, hidden layers, platform frames and the archive. Preserve reusable pages, dependencies and manual edits. After restructuring, run [Linked checks](linked-checks.md).

## Build the Product Map

Before drawing, group decisions a reader makes together. Give each large topic the same short name on the tree and above its editable area. At overview zoom, find those areas by headings and space even without reading cards. Link to each area and directly to deeper topics where useful, with a way back. Let a dense topic expand independently. Keep positioning and tone principles distinct from the linked glossary and worked copy. Edit a changed rule once at its source and check its uses.

Build a compact overview tree with the product name and purpose at the center. Use editable curves to connect the center to short branch summaries. Link each branch directly to its detail section.

Place detail sections around the tree by topic, near their branches where space allows. Use the lower center when it fits material shared across branches or any topic that belongs there. A shared journey can sit below the center, or all sections can sit beside the tree if they fit better there. Let the content determine the placement and leave room for branches to grow at different rates. Keep the existing arrangement unless a layout change is requested.

Choose [questions, content and update scope](product-map.md) before laying out cards.

### Compose a detail section

Place a specific section heading directly on the canvas above a transparent group of cards. Give each independently editable card a specific title and one subject a reader can understand on its own. Use a wide card for a coherent brief or source quotation. Put related peers, such as participant roles, in rows of separate cards. Use subsection headings when a larger topic contains several meaningful groups. Follow the [card layout](canvas-layout.md#product-map-sections) and compare the [visual examples](examples.md).

Use plain language to identify assumptions, proposed behavior and open questions. Reserve amber for an issue that needs attention. Put shared source and follow-up links below the cards, followed by one discreet return link to the originating branch. Add a link inside a card only for a destination specific to that card.

## Give a branch its own page

Start on a dedicated or custom page if the user asks for one. Propose a separate page when a branch needs independent editing or its detail overwhelms the overview. On an approved move, keep the branch summary on `Product Map` and update the links in both directions. Adapt the page's internal layout to its purpose. Preserve navigation, language, canvas style, editable objects and manual changes during the move.

Compare the [two map examples](examples.md) and choose a layout that fits the brief. Allow for a longer branch. At overview zoom check that the center, curves and other branch headings stay readable. Follow each branch to its detail and back. Check that index cards open their intended destinations. Repeat the affected checks after a move. See [Linked checks](linked-checks.md).
