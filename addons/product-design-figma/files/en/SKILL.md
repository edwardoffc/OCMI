---
name: product-design-figma
description: "Design a product, user flow, interface, prototype, or Figma artifact in a project with this add-on enabled."
---

# Product Design and Figma

Identify the target project, artifact, audience and outcome. Start from the available evidence. For existing work, inspect relevant decisions, behavior and design assets. Open only the methods needed for the deliverable.

| Work | Open when needed |
| --- | --- |
| Clarify a problem | [Discovery](references/methods/product-discovery.md) for evidence and decisions. [Journey mapping](references/methods/customer-journey-map.md) for experiences across channels or outside the product. |
| Define behavior | [Product design and UX](references/methods/product-design-and-ux.md) for roles, paths and states. [Technical scenarios](references/technical-scenarios.md) for system interactions. [Acceptance scenarios](references/methods/test-scenarios.md) for observable checks. |
| Shape an interface | [Interface design](references/methods/interface-design.md) for structure and components. [Interface copy](references/interface-copy.md) for actions, states and recovery. |
| Validate an experience | [Usability testing](references/usability-testing.md) for a planned or authorized study. [Web accessibility](references/methods/web-accessibility.md) for targeted checks. |
| Design or review motion | [Apple design](references/methods/apple-design.md) for gestures and transitions. [Animation review](references/methods/review-animations.md) for implemented motion. |
| Prepare or edit a Design working page or file cover | [Canvas layout](references/canvas-layout.md) for page backgrounds, cover previews, maps, scenario catalogs and editable layouts. |

Link Figma scenario IDs to their authoritative contracts and tests in the project. Show the relevant user-visible behavior in Figma.

## Figma workflows

For an existing file, [resolve the project and file](references/canvas-layout.md#find-the-project-and-file) before opening it. Check access to the selected file and operation. Use `figma-create-new-file` for a new file and `figma-use` before canvas operations or calling `use_figma`. Pair it with the applicable official workflow.

| Work | Official workflow |
| --- | --- |
| Composed Design layouts | `figma-generate-design`. Keep working maps on the Design canvas. |
| Components, variants, variables | `figma-generate-library`. |
| Separate FigJam board | `figma-use-figjam`. For supported diagrams use `figma-generate-diagram`. |
| Code and design | `figma-code-workflows` for an authorized code-to-Figma transfer. `figma-design-to-code` for implementation from Figma and before `get_design_context`. `figma-code-connect` for mapping components to code. |
| Native spec and motion | `figma-spec` for specs, `figma-use-motion` for canvas motion, `figma-implement-motion` for implementing it. |

If Figma access is unavailable, continue authorized local design work. Report the pending Figma step and the checks performed locally.

## Verify and deliver

Read back changed frames or components. For working-file changes, check changed page backgrounds at overview zoom and review any changed cover at thumbnail size. Cover the main path and relevant empty, error, loading and access states. For rendered web work, apply `ocmi-frontend-design`, `ocmi-impeccable`, `ocmi-browser-check` and `ocmi-code-review` at their applicable stages. Reuse shared evidence. State what was checked in the design, browser, assistive technology or participant session, and distinguish proposed checks from observed results.

[Method sources](references/SOURCES.md)
