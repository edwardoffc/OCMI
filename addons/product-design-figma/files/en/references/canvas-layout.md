# Working pages in Figma Design

## Find the project and file

Use the requested project root or worktree. Read its `AGENTS.md` and `.ocmi/memory/STATE.md` and use the enabled add-on generation there. Use the requested link or the confirmed active file in that project's state and design decisions. Distinguish working files from archived links and copies by file key. Ask if the target is ambiguous. If the confirmed file is inaccessible, report that blocker. Open the confirmed file through Figma MCP when available. Desktop takeover and shared mouse or keyboard input require separate permission.

## Preferences and language

For the working canvas, cover and navigation, apply the current request, confirmed preferences for the affected page or cover, file preferences, project preferences and the defaults below, in that order. For recurring work, look for `Figma preferences` in `.ocmi/memory/DECISIONS.md` or the project's existing decision record. Product tokens can inform screens, the cover motif and accents. Apply the product palette to the working canvas when requested or confirmed for that scope. Save only confirmed durable overrides, with their scope. Keep one-off variants scoped to the request.

Use English for file, page, section, frame and layer names. Use the project language for visible titles, navigation, labels, scenarios and interface copy. Keep the intended language of quotations and dialogue. Ask once if the content language is unclear or serves mixed audiences, then reuse the choice for that file.

## Structure a working file

Use one main Design file by default. Start substantial files with `Start Here`, a project summary and links to the working pages. Place the [File Cover](#file-cover-and-thumbnail) to the left of the index, aligned at the top, with space for the index to grow right.

- **Product Map** can combine the brief, core journeys and information architecture. Start with product purpose and a short map of the main areas. Link branches to detail sections. Include economics and the first prompt when useful. Keep delivery costs, recurring costs and client pricing distinct. Match the model to custom delivery, licensing, subscription access or transfer of the whole product.
- **Scenarios and Criteria** is a compact catalog. Group by role when responsibilities change the flow or by goal when the same actors follow distinct paths. Record stable ID, actor, goal, outcome, criterion and evidence. Mark observed or proposed behavior. Give shared routes one home and link the roles to it. Detail important paths and variants, including where they diverge.
- **Wireframes and Designs** group screens by journey, with device or state variants as needed. Keep screens editable and sized for their view. Use project components, tokens and styles inside the screens. **Design System** can hold foundations, components and state samples on one page with jump links. Split it as it grows.
- **Prototype and States** can show the main path, significant alternatives and recovery. For chat products, dialogue examples can carry the scenario. Add a clickable prototype for a specific question. Link scenario IDs across screens, prototype, handoff and acceptance checks. Use an archive to keep superseded decisions and variants accessible.

Add pages when there is material for them. When duplicating an authorized template, identify working links whose targets should move into the copy, including full Figma URLs. Reconnect them to the corresponding pages or nodes and check their destinations. Keep intentional reference links, including links to the source template, and preserve editable layout and navigation.

## File cover and thumbnail

Use an editable `File Cover` frame at 1920 × 1080 (16:9). Match its background to the main working canvas, `#101111` by default, unless the project has a cover preference. Set the product name and one short line explaining its purpose on the left. Add one supporting line for the category or audience only if it helps recognition. Put one editable, product-specific motif on the right, such as a calendar for a scheduling product. Use the project accent on the motif or a small detail. Keep dates, milestones, statuses, versions and counts in the `Start Here` index.

Keep about 55% of the width for text and 28% for the motif, with roughly 96–120 px of safe margin. Starting sizes at 1920 px are 176–192 px Manrope Bold for the name, 64–72 px for the purpose and 56–64 px for optional supporting copy. Choose text colors that contrast with the actual background. If a font is unavailable, use an available font that supports the project language. Reflow long names before shrinking text. An approved short display name can go on the cover with the full name in `Start Here`.

Review a 240 px-wide render at actual size. The project name and purpose should be readable at a glance and the motif identifiable. At 320 px, check the optional line, clipping and contrast. Shorten or omit supporting copy that stays unreadable. Assign the cover as the thumbnail when the tool and permissions allow. Report whether it was assigned or is ready in the file. [Figma thumbnails](https://help.figma.com/hc/en-us/articles/360038511413-Set-custom-thumbnails-for-files)

When restyling a cover, preserve working content and link targets. If changing details or links are on the cover, carry them into the index or reuse their existing entry there. Keep the new arrangement within the user's requested scope.

## Layout and edits

Use the native Design canvas with space between independent groups. Add section links on large pages. Default colors are canvas `#101111`, card `#1B1D1C`, border `#303831`, primary text `#F0F2ED`, secondary text `#B7BFB9`, link and marker `#C6DEC2`, open status `#E5BF87`. Pair status colors with text. Use Manrope Bold for headings, Inter for body and IBM Plex Mono Medium for IDs and statuses. Start with 24 px card insets, 24–32 px gaps and more space between sections.

Set the canvas color on the Design page background when creating a page or applying the working-file style. Layout containers can be transparent or match the page so that the space between groups stays continuous. Apply product surfaces inside individual screen frames as specified by their design. After a background change, check that working-page text, links and cards retain contrast. Read back the page background separately from frame fills and zoom out to check the margins and gaps between groups. In the handoff, name the working-file style used and whether it came from an explicit preference or the package defaults.

Use vertical Auto Layout with fixed card width, wrapping text, and height set to Hug contents. Group adjacent cards and steps so edits, insertion and reordering preserve gaps. When a growing group can reach a neighboring group, let their parent layout absorb the growth or verify the gap between them after the edit. Keep screen viewports fixed to their target size and let content scroll when needed. Make screen content respond to changes. [Figma Auto Layout](https://help.figma.com/hc/en-us/articles/360040451373-Guide-to-auto-layout-in-Figma)

Draw meaningful relationships as smooth, editable Design vectors. Use a shared line where it clarifies a branch. Center a repeated card and its curve in an Auto Layout row when it fits. Check endpoints after resizing or moving nodes. Adjust freely positioned vectors manually as needed. [FigJam connectors](https://developers.figma.com/docs/plugins/api/properties/figma-createconnector/)

Inspect the visual and target layers before editing. Use native editable elements and keep unrelated layers in place. Preserve IDs, links and manual changes within the requested scope. Use a recoverable version or draft copy for broad changes. After an interrupted or uncertain write, read back the affected targets and retry only pending changes. Test applicable text growth, reorder, insertion or removal, and long screen labels. Verify gaps, fixed viewports, readable branches and the preserved links and edits on readback.
