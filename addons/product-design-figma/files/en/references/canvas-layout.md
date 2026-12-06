# Working pages in Figma Design

## Find the project and file

Follow [Figma workflows](../SKILL.md#figma-workflows) to resolve the project and active file.

## Preferences and language

For working pages and navigation, apply the request, confirmed page preferences, file preferences, project preferences and defaults in that order. For recurring work, check `Figma preferences` in `.ocmi/memory/DECISIONS.md` or the existing decision record. Record confirmed durable overrides with their scope and keep one-off variants within the request. Use product tokens in screens and apply the product palette to the canvas only when requested or confirmed for that scope.

Name files, pages, sections, frames and layers in English. Use the project language for visible titles, navigation, labels, scenarios and interface copy. Preserve the intended language of quotes and dialogue. Ask once if the content language is unclear or serves mixed audiences, then reuse the choice for that file.

## Structure a working file

Use one main Design file by default. Start substantial files with a `Start Here` summary and links to the working pages. Place the [File Cover](#file-cover-and-thumbnail) to the left of the index, aligned at the top, with room for the index to grow right.

- **Product Map** can combine the brief, core journeys and information architecture. State the purpose, map the main areas and link branches to details. Include economics and the first prompt when useful. Separate delivery costs, recurring costs and client pricing. Match the model to custom delivery, licensing, subscription access or full product transfer.
- **Scenarios and Criteria** is a compact catalog grouped by role when duties change the flow or by goal when actors follow distinct paths. Record the stable ID, actor, goal, outcome, criterion and evidence. Mark behavior as observed or proposed. Give shared routes one entry and link roles to it. Detail important paths, variants and their divergence points.
- **Wireframes and Designs** groups editable, target-sized screens by journey, with device or state variants as needed. Use project components, tokens and styles. **Design System** can group foundations, components and state samples on one page with jump links and split as it grows.
- **Prototype and States** can show the main path, important alternatives and recovery. Use dialogue examples for chat scenarios and clickable prototypes for specific questions. Link scenario IDs across screens, prototypes, handoff and acceptance checks. Archive superseded decisions and variants.

Add pages as material warrants. In an authorized template copy, reconnect working links, including full Figma URLs, to the corresponding pages or nodes in the copy and verify their destinations. Preserve intentional reference links, including source-template links, along with editable layout and navigation.

## File cover and thumbnail

See [File cover and thumbnail](file-cover.md) for composition, preview checks and thumbnail assignment.

## Layout and edits

Use the native Design canvas, leave space between independent groups and add section links on large pages. Defaults are canvas `#101111`, card `#1B1D1C`, border `#303831`, primary text `#F0F2ED`, secondary text `#B7BFB9`, links and markers `#C6DEC2`, and open status `#E5BF87`. Pair status colors with text. Use Manrope Bold for headings, Inter for body and IBM Plex Mono Medium for IDs and statuses. Start with 24 px card insets, 24–32 px gaps and wider section gaps.

Set the Design page background when creating a page or applying working-file style. Keep containers transparent or page-colored for continuous space between groups. Apply specified product surfaces inside screen frames. After a background change, check contrast for text, links and cards. Read back page background separately from frame fills and zoom out to check margins and group gaps. In the handoff, name the style and whether it came from an explicit preference or the defaults.

Use vertical Auto Layout with fixed card width, wrapping text and height set to Hug contents. Group adjacent cards and steps to preserve gaps through edits, insertion and reordering. Where growth can reach a neighbor, use a parent layout that absorbs it or check the gap after editing. Keep target screen viewports fixed, make content responsive and allow scrolling when needed. [Figma Auto Layout](https://help.figma.com/hc/en-us/articles/360040451373-Guide-to-auto-layout-in-Figma)

Show meaningful flow with smooth, editable Design vectors. Share a line where it clarifies a branch. Center repeated cards with their curves in Auto Layout rows where practical. Check endpoints after moving or resizing nodes and adjust freely positioned vectors as needed. [FigJam connectors](https://developers.figma.com/docs/plugins/api/properties/figma-createconnector/)

Inspect the visual and target layers before editing. Use native editable elements, keep unrelated layers in place and preserve IDs, links and manual changes. Use a recoverable version or draft copy for broad changes. After an interrupted or uncertain write, read back the targets and retry only pending changes. Test applicable text growth, reordering, insertion or removal, and long screen labels. Verify gaps, fixed viewports, readable branches and preserved links and edits on readback.
