# Design file structure

Use one main Design file by default when Figma is the selected medium. Add a page when it has material of its own. For a small file, keep the index and map together if that helps navigation. Use a separate `Start Here` when navigation needs more room. Use [Canvas layout](canvas-layout.md) for working canvas conventions and [File cover](file-cover.md) when adding the cover.

## Working pages

| Page | What belongs there |
| --- | --- |
| `Start Here` | A short product summary and a linked index of the current working pages and key sections. |
| `Product Map` | The combined discovery entry for the brief, journeys, product structure and economics. |
| `Scenarios and Criteria` | Goals, roles, important branches and acceptance criteria. |
| `Wireframes` | Static screen structure grouped by function. |
| `Designs` | Final screens grouped by function. |
| `Prototypes` | Interactive paths grouped by journey. |
| `Design System` | Jump links to foundations, tokens, typography, components, states and variants. Keep these on one page by default and split when needed. |
| `Handoff` | Links to approved work, responsive behavior, exceptions and open implementation questions. Keep decisions with the material they govern. |
| `Archive` | Retired material grouped by origin, with a date, reason and replacement link when known. Keep archive links distinct from working navigation and product interactions. |

In a no-screen project, use the applicable overview, scenario and handoff material. Omit screen pages and add a `Design System` only if there are foundations or components to maintain. Identify existing pages by their contents. For example, `Prototype and States` can hold prototypes, `Handoff and Testing` can link checks and `Decisions and Archive` can contain both current and retired decisions. Reorganize legacy combined pages only on request. Keep current decisions in context and route retired material to `Archive`. See [Working views](working-views.md) for scenarios, screens and prototypes.

## Reuse a template

Work in an authorized copy. Before editing, inventory its pages, variables, text styles, bound instances, placeholders, links and prototype actions. If you compare a populated reference with a clean template, use each copy's own starting inventory.

Replace sample text and images only in the copy. Use project content or neutral, editable placeholders. Check nested instances, hidden layers, Web and App frames and the archive for leftover examples. Preserve reusable pages, dependencies and manual edits. After restructuring, run [Linked checks](linked-checks.md).

## Build the Product Map

Put the product name and a short description in the center. Connect that overview to compact linked headings for existing branches. Arrange detail around the overview on both sides by purpose. Leave room where each branch is likely to grow and preserve the user's arrangement. Branches can grow at different rates.

Keep the combined map as the discovery entry. Choose topics that serve the project from audience, positioning, principles, brand, voice, structure, journeys, technology, business model, economics, constraints, success criteria and the initial brief. Keep the initial prompt when useful. In economics, distinguish delivery costs and recurring costs from what the customer pays for custom work, subscriptions, licenses or full product transfer. Mark assumptions explicitly.

Start `Tone of Voice` on the map. Capture the approved vocabulary, audience, tone by situation and examples. Apply them to UI copy, notifications, email and user docs. Give each decision one authoritative location and link to it from other views. Keep what is needed to work offline in the existing project memory. See [Interface copy](interface-copy.md) when applying the voice to content.

## Give a branch its own page

Start on a dedicated or custom page if the user asks for one. Give a branch its own page when it needs independent editing or its detail overwhelms the overview. On an approved move, leave a short summary and a link to the new location on `Product Map`. Adapt the page's internal layout to its purpose. Preserve navigation, language, canvas style, editable objects and manual changes during the move.

In a small file, check that every existing branch is reachable through the index and map. In a growing file, check at overview zoom that uneven expansion leaves the center and headings readable. Follow the affected links from the index and map to their intended sections after a move. See [Linked checks](linked-checks.md) for verifying affected links and material across pages.
