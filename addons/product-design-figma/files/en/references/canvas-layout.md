# Every edit in Figma Design

## Find the project and file

Follow [Figma workflows](../SKILL.md#figma-workflows) to resolve the project and active file.

## Preferences and language

For working pages, covers and navigation, apply the request, confirmed page or cover preferences, file preferences, project preferences and defaults in that order. For recurring work, check `Figma preferences` in `.ocmi/memory/DECISIONS.md` or the existing decision record. Record confirmed durable overrides with their scope and keep one-off variants within the request. Use product tokens in screens, cover motifs and accents and apply the product palette to the canvas only when requested or confirmed for that scope.

Name files, pages, sections, frames and layers in English. Use the project language for visible titles, navigation, labels, scenarios and interface copy. Preserve the intended language of quotes and dialogue. Ask once if the content language is unclear or serves mixed audiences, then reuse the choice for that file.

## Layout and edits

Use the native Design canvas, leave space between independent groups and add section links on large pages. Defaults are canvas `#101111`, card `#1B1D1C`, border `#303831`, primary text `#F0F2ED`, secondary text `#B7BFB9`, links `#C6DEC2`, and unresolved issues `#E5BF87`. Pair status colors with text and keep links visually distinct from unresolved issues. Use Manrope Bold for headings and Inter for body. Start with 24 px card insets, 24–32 px gaps and wider section gaps.

Lead with a readable title and the work itself. Place navigation nearby as short, descriptive links. Use spacing to separate groups. Omit automatic monospace headers, amber IDs, repeated category or channel labels, decorative numbering and separators, and captions that repeat a heading. Keep sequence numbers where order matters. Keep stable ASCII IDs in layer names and references and show them on the canvas only where readers use them for lookup.

Set the Design page background on new pages and on existing pages in scope for restyling. On working pages with several major sections, use one subtle section fill consistently across related pages. Give each peer section a single surface behind its heading and content, with clear inner padding and open canvas between sections. Use a tone distinct from the page and cards, such as `#131615` on the default dark canvas, and adapt it to the project's approved theme. Keep inner layout groups transparent and use the open canvas for simple pages and small groups. Preserve the existing styles for covers, navigation and screen frames.

Read back the page background separately from section and card fills. At overview zoom, check that the major section boundaries are clear and that the gaps hold as content grows. At working zoom, check text and link contrast, card readability and the destinations of affected links. Report the applied style, its source and any tool limit on changing or checking the page background.

Use vertical Auto Layout with fixed card width, wrapping text and height set to Hug contents. Group adjacent cards and steps to preserve gaps through edits, insertion and reordering. Where growth can reach a neighbor, use a parent layout that absorbs it or check the gap after editing. Keep target screen viewports fixed, make content responsive and allow scrolling when needed. [Figma Auto Layout](https://help.figma.com/hc/en-us/articles/360040451373-Guide-to-auto-layout-in-Figma)

Show meaningful flow with smooth, editable Design vectors. Share a line where it clarifies a branch. Center repeated cards with their curves in Auto Layout rows where practical. After any resize, move, insertion or reorder, check that curves still reach the intended nodes and clear neighboring content. Adjust endpoints and curves as needed.

Inspect the visual and target layers before editing. Use native editable elements, keep unrelated layers in place and preserve IDs, links and manual changes. Check each affected link against its intended target. Use a recoverable version or draft copy for broad changes. After an interrupted or uncertain write, read back the targets and retry only pending changes. Test applicable text growth, reordering, insertion or removal, and long screen labels. Verify gaps, fixed viewports, readable branches and preserved links and edits on readback.

## Product Map sections

Keep the inner layout of each detail section transparent. Place a separate heading on the canvas above the rows and within the section bounds when using a section fill. Reuse the type styles, card fills, insets and spacing from `Start Here`. Add subsection headings above their rows when needed.

Choose card widths and the number of columns to fit the content. Align neighboring cards at the top and let each size independently with wrapping text and height set to Hug contents. Use Auto Layout rows inside a vertical layout so a taller card pushes the next row and shared links down. Leave room for more cards and for the section to grow without crowding the tree or its neighbors.

Leave more space between groups that stand on their own. For a large map, use 24–32 px between cards, 56–64 px between subsections, 180–220 px between the tree and the detail sections, and 200–240 px between independent areas as starting points. Adjust the gaps to the scale of the map and leave room for growth.

Split crowded lists by topic and preserve stable links. Move reference material unrelated to the map's main content to a separate area and link to it from the map. Keep small maps simple.

## Keep changing details at their source

Keep a changing field only when it helps someone act or make a decision. Maintain it in one place and link directly to that source wherever readers need it. Omit routine update dates, versions, team rosters, current assignments, counters and progress badges by default. Keep dated archive entries, approvals, evidence and build references where a decision depends on them.

Check that a new screen or a team change calls for edits only where the affected information lives. For example, add a screen to its working section and update the index only if navigation changes. Record a team change where responsibilities are maintained.
