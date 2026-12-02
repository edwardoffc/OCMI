---
name: product-design-figma
description: "Design a product, user flow, interface, prototype, or Figma artifact in a project with this add-on enabled."
---

# Product Design and Figma

Identify the requested result, the people and tasks it serves, and the exact project and artifact. For a new project, start from known goals and evidence. For an existing project, inspect the relevant implementation, design system, decisions and accepted behavior before changing them. Choose the matching steps below and open only their linked methods. Use the project's shared checks for routine code work.

## Choose the work

| Result | Methods and deliverables |
| --- | --- |
| Clarify a product problem | [Product discovery](references/methods/product-discovery.md) for evidence, assumptions and decisions. Use a [customer journey map](references/methods/customer-journey-map.md) when the experience spans channels or the product boundary. |
| Define behavior | [Product design and UX](references/methods/product-design-and-ux.md) for user goals, roles, routes and states. Apply [technical scenarios](references/technical-scenarios.md) when the system or integrations affect the outcome. Turn accepted behavior into [test scenarios](references/methods/test-scenarios.md). |
| Shape an interface | Use [interface design](references/methods/interface-design.md) for layout, hierarchy and component choices. Work from project tokens, components and content. Use [interface copy](references/interface-copy.md) for visible actions, states and recovery. |
| Validate an experience | Use [usability testing](references/usability-testing.md) to plan a study or capture observations from an authorized participant session. Use [web accessibility](references/methods/web-accessibility.md) for focused web checks. |
| Design or review movement | Use [Apple design](references/methods/apple-design.md) for gestures and transitions and [animation review](references/methods/review-animations.md) when reviewing implemented motion. |

Use one main Figma Design file per project by default. Add pages for the map, scenarios, wireframes, design, components and prototype as needed. Keep repository contracts and tests authoritative for technical behavior. Link their IDs from the affected Figma frames and describe the user-visible consequences there.

For a working Design page with a map, scenarios, wireframes or screens, open [canvas layout](references/canvas-layout.md) for layout, scenario coverage and editing an existing page.

## Work in Figma

Confirm that the official Figma plugin can perform the needed operation for the selected file or destination. Follow its current workflows and permissions. Use `figma-create-new-file` when creating a file and `figma-use` when editing the canvas or otherwise calling `use_figma`.

| Work | Official workflow |
| --- | --- |
| Map in the main Design file, wireframes or screens | Use the Design canvas. Use `figma-generate-design` alongside `figma-use` for composed screens. Verify that the result is editable and uses the project's available components. |
| Components and variables | Use `figma-generate-library` for component, variant or variable work alongside `figma-use`. |
| Separate FigJam work | Use `figma-use-figjam` with `figma-use` when working on a selected board. Use `figma-generate-diagram` for a supported FigJam diagram. Keep the primary Design map on its Design canvas. |
| Transfer between design and code | Use `figma-code-workflows` for an authorized code-to-Figma transfer and `figma-design-to-code` for implementation from a design or before calling `get_design_context`. Use `figma-code-connect` when mapping design assets to existing code components. |
| Native specification or animation | Use `figma-spec` for a selected Figma spec, `figma-use-motion` for motion on the canvas, and `figma-implement-motion` to implement motion from Figma. Check feature availability before claiming a result. |

When Figma access is unavailable, continue authorized local work on scenarios, interface notes or repository contracts. Identify the exact Figma step pending and which parts were checked locally.

## Verify and deliver

Read back changed frames or components when Figma is available. Check the main path and applicable empty, error, loading and access states. For a rendered web implementation, apply the shared `ocmi-frontend-design`, `ocmi-impeccable`, `ocmi-browser-check` and `ocmi-code-review` checks at their relevant stages. Reuse the same evidence for overlapping checks. Report which checks used a design artifact, a browser, an assistive technology or a participant. Keep proposed tests and unobserved results explicit.

[Method sources](references/SOURCES.md)
