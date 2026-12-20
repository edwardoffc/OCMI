---
name: product-design-figma
description: "Research and design a product, scenario, interface or prototype and prepare handoff locally or in Figma."
---

# Product Design and Figma

Use the workflow verified by the OCMI library for the current task. Check the applicable rules and decisions. In a project, start with `AGENTS.md` and `.ocmi/memory/STATE.md`. Choose the medium for each item. Follow the request, then the project's established choice. A screen can live in Figma while its scenario stays in the repository.

For local work, answer in the requested format. For a lasting change, use the existing project document by default. No account, subscription, plugin or new file is required. Skip link requests and canvas checks. A local draft leaves the approved source in place.

Open only the methods needed for the audience and outcome.

| Work | Method |
| --- | --- |
| Evidence and decisions | [Discovery](references/methods/product-discovery.md) |
| Journeys across channels | [Journey mapping](references/methods/customer-journey-map.md) |
| Roles, flows and states | [Product behavior and UX](references/methods/product-design-and-ux.md) |
| System interactions or acceptance | [Technical scenarios](references/technical-scenarios.md) or [Acceptance scenarios](references/methods/test-scenarios.md) |
| Interface notes, voice or copy | [Interface design](references/methods/interface-design.md) or [Interface copy](references/interface-copy.md) |
| Participant study or accessibility | [Usability testing](references/usability-testing.md) or [Web accessibility](references/methods/web-accessibility.md) |
| Gestures or motion review | [Apple design](references/methods/apple-design.md) or [Animation review](references/methods/review-animations.md) |

For handoff, link approved scenarios and screens by ID to project contracts and checks. Separate proposals, approved behavior, implementation and test results. Flag open questions.

## Figma workflows

For work in a linked file or a move between sources, follow [reconciliation](references/reconciliation.md). Even for a single label, reuse the confirmed file link and check the target and its current edits. If the file is inaccessible, state that its current contents are unchecked, identify blocked actions and continue independent work from confirmed project materials.

For authorized Figma operations use the available official plugin and Figma MCP. Use `figma-create-new-file` only for requested creation and `figma-use` before canvas operations or `use_figma`. Desktop takeover or shared mouse or keyboard input requires separate permission.

Before **every Design canvas edit**, including a single label, component or cover, apply [canvas layout](references/canvas-layout.md). Resolve workspace choices in order of priority from the current request through confirmed page or cover choices, file preferences and project preferences to the defaults. Preserve manual edits outside the requested change. Use the product design system for the UI and the plugin guides for tool operations.

For a new product file, read [file structure and map](references/file-structure.md), [file cover](references/file-cover.md) and the [visual examples](references/examples.md) before laying out the pages. An ordinary product brief calls for a full file even for a small product. Start with an editable cover and grouped index on `Start Here` and a connected tree on a separate `Product Map`. Simplify for an explicitly limited brief or a confirmed exception.

On `Product Map`, link short branches to transparent detail sections. Give each section a heading on the canvas and arrange editable, single-topic cards in rows using the style of the `Start Here` index. Place shared links and one return link below the cards.

| When needed | Guide |
| --- | --- |
| Reuse a template, plan pages, build the Product Map or move a branch | [File structure](references/file-structure.md) |
| Organize scenarios, wireframes, final screens, prototypes or handoff in Design | [Working views](references/working-views.md) |
| Change or audit links, shared states, instances or dependencies across views | [Linked checks](references/linked-checks.md) |
| Create or review a cover or thumbnail | [File cover](references/file-cover.md) |

| Work | Figma workflow |
| --- | --- |
| Composed layouts and working maps in Design | `figma-generate-design` |
| Components, variants, variables | `figma-generate-library` |
| FigJam and diagrams | `figma-use-figjam` for FigJam, `figma-generate-diagram` for supported diagrams |
| Import, implement or map code | `figma-code-workflows` for authorized imports, `figma-design-to-code` for implementation and before `get_design_context`, `figma-code-connect` for component mapping |
| Specs or motion | `figma-spec`, `figma-use-motion` for Figma motion, `figma-implement-motion` for implementation |

## Verify and deliver

Read back changes in the chosen medium. For affected flows, check the main path and relevant empty, error, loading and access states. For canvas changes, check affected page backgrounds at overview zoom and any changed cover at thumbnail size. For rendered web work, use `ocmi-frontend-design`, `ocmi-impeccable`, `ocmi-browser-check` and `ocmi-code-review` where applicable. Name the evidence surface and separate observed results from pending checks.

[Method sources](references/SOURCES.md)
