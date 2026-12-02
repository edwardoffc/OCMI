# Working pages in Figma Design

## Layout

Place independent groups directly on the native Design canvas. For a new working page, use a subdued dark neutral page background by default. Follow the project's existing canvas style or the user's chosen style where applicable. Leave room to move groups and add branches. Use sections where they help navigation and gentle curves where they make relationships or branching easier to follow.

Show relationships on the map, user paths and outcomes on the scenarios page, and screens on the wireframe and design pages. Give each screen an editable frame sized for its target device or view. Use existing project components, tokens and styles for the interface.

## Layout that responds to edits

Use vertical Auto Layout for text cards. Set a stable card width, let text wrap and grow vertically, and set card height to Hug contents. Put neighboring cards or steps in Auto Layout columns or rows so text edits, insertions, deletions and reordering preserve gaps. Keep these groups on the open canvas. Inside screens, make labels, controls, lists and sections respond to content changes. Keep the intended viewport and use scrollable content where the screen calls for it. [Figma Auto Layout guide](https://help.figma.com/hc/en-us/articles/360040451373-Guide-to-auto-layout-in-Figma)

In Design, place the card and curve in one centered Auto Layout row. A shared vertical line can stretch with the stack and meet each curve. A sequence can use a line that stretches behind its steps. Verify the endpoints after resizing and reordering. Free movement outside a group requires updating ordinary Design vectors. Native connectors for freely moved nodes are available in FigJam. [Figma connector API](https://developers.figma.com/docs/plugins/api/properties/figma-createconnector/)

## Scenario coverage

Keep a compact catalog of all in-scope scenarios. Give each a stable ID, an actor and goal, an outcome, and a link to the relevant evidence or decision. Show observed behavior and proposed behavior as such. Create full flows or screen sequences for the main paths and for variants with important, distinct or high-risk outcomes. Group variants around their shared steps and show where they diverge. Link to the relevant frames, contracts and checks by ID. Keep detailed wording at its source.

## Edit an existing page

Read the current visual and inspect the target nodes before writing. Make targeted changes in place on the user's canvas. Use native editable text, shapes, frames and components. Retain existing node IDs and links, and keep manual placement, wording and styling where the requested change allows. Leave unrelated layers in place.

Move or rebuild a group only within the requested scope. For a broad edit, use a recoverable version or a draft copy of the affected group. In a draft, edit a card's text, reorder a card, insert or remove a scenario step, and lengthen a screen label as applicable. Verify that the layout responds immediately, spacing holds, and branches and links stay readable. Read back the affected layers and confirm that existing links and manual edits within the preservation scope survived.
