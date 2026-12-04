# Working pages in Figma Design

## Preferences and language

These are defaults. Apply the current request, confirmed file preferences, then confirmed project preferences. Follow established conventions when editing an existing file. For recurring work, look for `Figma preferences` in `.ocmi/memory/DECISIONS.md` or the project's existing decision record. Save only confirmed durable overrides, with their project or file scope. Update that entry when the decision changes. Keep one-off variants scoped to the request.

Use English for file, page, section, frame and layer names. Use the project language for visible titles, navigation, labels, scenarios and interface copy. Keep the intended language of quotations and dialogue. Ask once if the content language is unclear or serves mixed audiences, then reuse the choice for that file.

## Structure a working file

Use one main Design file by default. Start substantial files with `Start Here`, a project summary and links to the working pages. For a custom thumbnail, place a 1920 × 1080 editable `File Cover` to the left of the index, aligned at the top, with space for the index to grow right. Assign it as the thumbnail when the available tools and permissions allow. [Figma thumbnails](https://help.figma.com/hc/en-us/articles/360038511413-Set-custom-thumbnails-for-files)

- **Product Map** can combine the brief, core journeys and information architecture. Start with product purpose and a short map of the main areas. Link branches to detail sections. Include economics and the first prompt when useful. Keep delivery costs, recurring costs and client pricing distinct. Match the model to custom delivery, licensing, subscription access or transfer of the whole product.
- **Scenarios and Criteria** is a compact catalog. Group by role when responsibilities change the flow or by goal when the same actors follow distinct paths. Record stable ID, actor, goal, outcome, criterion and evidence. Mark observed or proposed behavior. Give shared routes one home and link the roles to it. Detail important paths and variants, including where they diverge.
- **Wireframes and Designs** group screens by journey, with device or state variants as needed. Keep screens editable and sized for their view. Use project components, tokens and styles inside the screens. **Design System** can hold foundations, components and state samples on one page with jump links. Split it as it grows.
- **Prototype and States** can show the main path, significant alternatives and recovery. For chat products, dialogue examples can carry the scenario. Add a clickable prototype for a specific question. Link scenario IDs across screens, prototype, handoff and acceptance checks. Use an archive to keep superseded decisions and variants accessible.

Add pages when there is material for them. When a template is available and authorized, duplicate it, replace the sample content and verify that internal links point within the copy. Keep the editable layout and navigation.

## Layout and edits

Use the native Design canvas with space between independent groups. Add section links on large pages. Default colors are canvas `#101111`, card `#1B1D1C`, border `#303831`, primary text `#F0F2ED`, secondary text `#B7BFB9`, link and marker `#C6DEC2`, open status `#E5BF87`. Pair status colors with text. Use Manrope Bold for headings, Inter for body and IBM Plex Mono Medium for IDs and statuses. Start with 24 px card insets, 24–32 px gaps and more space between sections.

Use vertical Auto Layout with fixed card width, wrapping text, and height set to Hug contents. Group adjacent cards and steps so edits, insertion and reordering preserve gaps. Keep screen viewports fixed to their target size and let content scroll when needed. Make screen content respond to changes. [Figma Auto Layout](https://help.figma.com/hc/en-us/articles/360040451373-Guide-to-auto-layout-in-Figma)

Draw meaningful relationships as smooth, editable Design vectors. Use a shared line where it clarifies a branch. Center a repeated card and its curve in an Auto Layout row when it fits. Check endpoints after resizing or moving nodes. Adjust freely positioned vectors manually as needed. [FigJam connectors](https://developers.figma.com/docs/plugins/api/properties/figma-createconnector/)

Inspect the visual and target layers before editing. Use native editable elements and keep unrelated layers in place. Preserve IDs, links and manual changes within the requested scope. Use a recoverable version or draft copy for broad changes. Test applicable text growth, reorder, insertion or removal, and long screen labels. Verify gaps, fixed viewports, readable branches and the preserved links and edits on readback.
