# Design file structure

Use one main Design file by default when Figma is the selected medium. Start a new full product file with separate `Start Here` and `Product Map` pages, then add working pages as needed. A brief that explicitly limits the work to a small set of materials may use a combined page or another simpler layout. In an existing file, find material by purpose and keep the approved layout unless the task calls for a change. Follow the [canvas conventions and preferences](canvas-layout.md).

## Start Here

Place the editable 1920 × 1080 [File Cover](file-cover.md) on the left and the grouped index on the right, with their top edges aligned. Open the index with the product name and a short introduction that says who it serves and what it helps them do. Group the cards under headings that reflect the reader's tasks. Use one card per destination, with a clear heading, a useful description and a discreet direct link to the relevant page or section.

- **Understand the product**. Open `Product Map` for the brief, audience and goals.
- **Describe behavior**. Open `Scenarios and Criteria` for flows, states and acceptance criteria.
- **Build the interface**. Open `Wireframes` for screen structure, `Design System` for reusable elements and `Designs` for final screens.
- **Test and hand off**. Open `Prototypes` for interactive paths and `Handoff` for approved work and implementation checks.

List `Design System` before `Designs` when both are present. Keep archive links apart from current work.

## Working pages

| Page | What belongs there |
| --- | --- |
| `Start Here` | The editable cover and grouped index of working material. |
| `Product Map` | The combined discovery entry for the brief, journeys, product structure and economics. |
| `Scenarios and Criteria` | Goals, roles, important branches and acceptance criteria. |
| `Wireframes` | Static screen structure grouped by function. |
| `Design System` | Jump links to foundations, tokens, typography, components, states and variants. Keep these on one page by default and split when needed. |
| `Designs` | Final screens grouped by function. |
| `Prototypes` | Interactive paths grouped by journey. |
| `Handoff` | Links to approved work, responsive behavior, exceptions and open implementation questions. Keep decisions with the material they govern. |
| `Archive` | Retired material grouped by origin, with a date, reason and replacement link when known. Keep archive links distinct from working navigation and product interactions. |

For a new file, use this order for the pages you need. For a product without screens, skip `Wireframes` and `Designs`. Keep the overview, scenarios and handoff as needed. Add a `Design System` only for foundations or components you maintain. Add `Prototypes` and `Archive` only when there is material for them.

Existing pages can serve more than one purpose. For example, `Prototype and States` can hold prototypes, `Handoff and Testing` can link checks and `Decisions and Archive` can contain both current and retired decisions. Keep current decisions with the work they govern. See [Working views](working-views.md) for scenarios, screens and prototypes.

## Reuse a template

Work in an authorized copy. Before editing, inventory its pages, variables, text styles, bound instances, placeholders, links and prototype actions. If you compare a populated reference with a clean template, use each copy's own starting inventory.

Replace sample text and images only in the copy. Use project content or neutral, editable placeholders. For a [reusable starting point](working-views.md#start-with-project-material), check for leftover examples in nested instances, hidden layers, platform frames and the archive. Preserve reusable pages, dependencies and manual edits. After restructuring, run [Linked checks](linked-checks.md).

## Build the Product Map

Build a compact overview tree with the product name and purpose at the center. Use editable curves to connect the center to short branch summaries. Link each branch directly to its detail section.

Place detail sections around the tree by topic, near their branches where space allows. Use the lower center when it fits material shared across branches or any topic that belongs there. A shared journey can sit below the center, or all sections can sit beside the tree if they fit better there. Let the content determine the placement and leave room for branches to grow at different rates. Keep the existing arrangement unless a layout change is requested.

Keep the combined map as the discovery entry. Choose topics that serve the project from audience, positioning, principles, brand, voice, structure, journeys, technology, business model, economics, constraints, success criteria and the initial brief. Keep the initial prompt when useful. In economics, distinguish delivery costs and recurring costs from what the customer pays for custom work, subscriptions, licenses or full product transfer. Mark assumptions explicitly.

Start `Tone of Voice` on the map. Capture the approved vocabulary, audience, tone by situation and examples. Apply them to UI copy, notifications, email and user docs. Give each decision one authoritative location and link to it from other views. Keep what is needed to work offline in the existing project memory. See [Interface copy](interface-copy.md) when applying the voice to content.

### Compose a detail section

Place a specific section heading directly on the canvas above a transparent group of cards. Give each independently editable card a specific title and one subject a reader can understand on its own. Use a wide card for a coherent brief or source quotation. Put related peers, such as participant roles, in rows of separate cards. Use subsection headings when a larger topic contains several meaningful groups. Follow the [card layout](canvas-layout.md#product-map-sections) and compare the [visual examples](examples.md).

Use plain language to identify assumptions, proposed behavior and open questions. Reserve amber for an issue that needs attention. Put shared source and follow-up links below the cards, followed by one discreet return link to the originating branch. Add a link inside a card only for a destination specific to that card.

## Give a branch its own page

Start on a dedicated or custom page if the user asks for one. Propose a separate page when a branch needs independent editing or its detail overwhelms the overview. On an approved move, keep the branch summary on `Product Map` and update the links in both directions. Adapt the page's internal layout to its purpose. Preserve navigation, language, canvas style, editable objects and manual changes during the move.

Compare the [two map examples](examples.md) and choose a layout that fits the brief. Allow for a longer branch. At overview zoom check that the center, curves and other branch headings stay readable. Follow each branch to its detail and back. Check that index cards open their intended destinations. Repeat the affected checks after a move. See [Linked checks](linked-checks.md).
