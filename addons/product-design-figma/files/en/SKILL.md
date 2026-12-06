---
name: product-design-figma
description: "Design a product, user flow, interface, prototype, or Figma artifact in a project with this add-on enabled."
---

# Product Design and Figma

Confirm the project, artifact, audience and outcome. Use relevant evidence, decisions and design assets. Open only the matching methods.

| Work | Method |
| --- | --- |
| Evidence and decisions | [Discovery](references/methods/product-discovery.md) |
| Journeys across channels | [Journey mapping](references/methods/customer-journey-map.md) |
| Roles, flows and states | [Product behavior and UX](references/methods/product-design-and-ux.md) |
| System interactions or acceptance | [Technical scenarios](references/technical-scenarios.md) or [Acceptance scenarios](references/methods/test-scenarios.md) |
| Interface or copy | [Interface design](references/methods/interface-design.md) or [Interface copy](references/interface-copy.md) |
| Participant study or accessibility | [Usability testing](references/usability-testing.md) or [Web accessibility](references/methods/web-accessibility.md) |
| Gestures or motion review | [Apple design](references/methods/apple-design.md) or [Animation review](references/methods/review-animations.md) |
| Working pages, maps or scenario catalogs | [Canvas layout](references/canvas-layout.md) |
| Cover or thumbnail | [File cover](references/file-cover.md) |

Link Figma scenario IDs to the project contracts and tests. Show the user-visible behavior in Figma.

## Figma workflows

Use the requested project or worktree, its `AGENTS.md`, `.ocmi/memory/STATE.md` and enabled add-on generation. Use the requested Figma link or the active link confirmed in project state or design decisions. Distinguish archives and copies by file key. Ask if the target is missing or ambiguous. Use Figma MCP and check access to the target and operation. If blocked, report it and continue authorized local work. Desktop takeover or shared mouse or keyboard input requires separate permission.

Use `figma-create-new-file` for new files and `figma-use` before canvas operations or `use_figma`.

| Work | Figma workflow |
| --- | --- |
| Composed layouts and working maps in Design | `figma-generate-design` |
| Components, variants, variables | `figma-generate-library` |
| FigJam and diagrams | `figma-use-figjam` for FigJam, `figma-generate-diagram` for supported diagrams |
| Import, implement or map code | `figma-code-workflows` for authorized imports, `figma-design-to-code` for implementation and before `get_design_context`, `figma-code-connect` for component mapping |
| Specs or motion | `figma-spec`, `figma-use-motion` for Figma motion, `figma-implement-motion` for implementation |

## Verify and deliver

Read back changes, including page backgrounds at overview zoom and covers at thumbnail size. Check the main path and relevant empty, error, loading and access states. For rendered web work, use `ocmi-frontend-design`, `ocmi-impeccable`, `ocmi-browser-check` and `ocmi-code-review` where applicable. Name the evidence surface and separate observed results from pending checks.

[Method sources](references/SOURCES.md)
