# Every edit in Figma Design

## Find the project and file

Follow [Figma workflows](../SKILL.md#figma-workflows) to resolve the project and active file.

## Preferences and language

For working pages, covers and navigation, apply the request, confirmed page or cover preferences, file preferences, project preferences and defaults in that order. For recurring work, check `Figma preferences` in `.ocmi/memory/DECISIONS.md` or the existing decision record. Record confirmed durable overrides with their scope and keep one-off variants within the request. Use product tokens in screens, cover motifs and accents and apply the product palette to the canvas only when requested or confirmed for that scope.

Name files, pages, sections, frames and layers in English. Use the project language for visible titles, navigation, labels, scenarios and interface copy. Preserve the intended language of quotes and dialogue. Ask once if the content language is unclear or serves mixed audiences, then reuse the choice for that file.

## Layout and edits

Use the native Design canvas, leave space between independent groups and add section links on large pages. Defaults are canvas `#101111`, card `#1B1D1C`, border `#303831`, primary text `#F0F2ED`, secondary text `#B7BFB9`, links and markers `#C6DEC2`, and open status `#E5BF87`. Pair status colors with text. Use Manrope Bold for headings, Inter for body and IBM Plex Mono Medium for IDs and statuses. Start with 24 px card insets, 24–32 px gaps and wider section gaps.

Set the Design page background on new pages and on existing pages in scope for restyling. Keep the canvas open between groups. Use transparent or page-colored layout containers and apply product surfaces inside screen frames. Read back the page background separately from frame fills. After a background change, check contrast for text, links and cards, then zoom out to check continuity and gaps. Report the applied style, its source and any tool limit on changing or checking the page background.

Use vertical Auto Layout with fixed card width, wrapping text and height set to Hug contents. Group adjacent cards and steps to preserve gaps through edits, insertion and reordering. Where growth can reach a neighbor, use a parent layout that absorbs it or check the gap after editing. Keep target screen viewports fixed, make content responsive and allow scrolling when needed. [Figma Auto Layout](https://help.figma.com/hc/en-us/articles/360040451373-Guide-to-auto-layout-in-Figma)

Show meaningful flow with smooth, editable Design vectors. Share a line where it clarifies a branch. Center repeated cards with their curves in Auto Layout rows where practical. After any resize, move, insertion or reorder, check that curves still reach the intended nodes and clear neighboring content. Adjust endpoints and curves as needed.

Inspect the visual and target layers before editing. Use native editable elements, keep unrelated layers in place and preserve IDs, links and manual changes. Check each affected link against its intended target. Use a recoverable version or draft copy for broad changes. After an interrupted or uncertain write, read back the targets and retry only pending changes. Test applicable text growth, reordering, insertion or removal, and long screen labels. Verify gaps, fixed viewports, readable branches and preserved links and edits on readback.
