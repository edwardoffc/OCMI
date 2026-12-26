# Check a linked edit

Use [reconciliation](reconciliation.md) to confirm the file, read manual changes and resolve conflicting decisions before writing. Start with the affected scenario or screen ID, or the map branch or section being edited. Follow its incoming and outgoing links and the shared components, instances and overrides the change can affect. Leave unrelated pages closed. If you cannot inspect a dependency, name the gap.

Use a current dependency list to read the target, shared source and affected consumers together. Widen inspection if that list is uncertain. Batch compatible changes at their source. Verify unchanged overrides, affected renders and both platforms in one readback where possible. Reuse that readback for several checks unless a new edit or stale result requires another look.

## Match the IDs

Compare the entire ID with its source, including case and suffix. Check that each character is ASCII. In the [appointment example](working-views.md#example-of-rescheduling-an-appointment), `T-17A` ends in Latin A (`U+0041`). A Cyrillic А (`U+0410`) in that position points to a different ID. Flag a mismatch before following or repairing the link. Preserve existing IDs until the intended target and any rename are confirmed.

## Follow the path

1. Locate the owning scenario and criterion. For a screen flow, match the actor, goal and platform to the intended screen ID and state. Trace the main action, the relevant failure and the recovery step. Check what the user sees and what data survives the retry. Check the applicable variant and instance binding. A valid link to the wrong role, platform, state or archived screen fails.
2. Find the matching project check and evidence through Handoff or directly by ID. Trace back to the same decision using the IDs. For a flow without screens, follow the event or dialogue to its outcome, contract and check. Keep the specification with its owner.

## Check navigation separately

An index link opens a working section, a prototype action changes the experience and an archive link opens history. Start at the visible source of each affected link. From a role or function index, open the named section. From the work itself, follow links to the related screen, recovery path and check where they apply. Exercise links on the same page and across pages. Confirm that index links open the intended compact section or frame with its title and relevant material. Use the destination's return link to verify the way back. After a move or reorder, recheck affected entry points, summaries and return links.

Check the landing view separately from the target. Record whether readers can see the title, relevant material and return link on arrival. Note any zooming or panning needed even when the link opens the correct node. If guest access is available and in scope, repeat the affected transitions as a guest. Report any viewer restrictions and which transitions you could verify.

For a [Product Map detail section](file-structure.md#compose-a-detail-section), open it from the short branch and check that the heading and card groups are easy to find. Follow shared links below the cards and any card link to its specific destination. Use the section's single return link to reach the originating branch. At overview zoom, check that the tree, curves and neighboring section headings remain readable. At working zoom, check card text, links and spacing.

In a template copy, follow the intended use of each link. Retarget internal links to the corresponding nodes in the copy, including links written as full Figma URLs. Update or remove navigation to deleted sample nodes. Preserve intentional reference links, including links to the original template.

## Verify the change

For structural work keep the original and recovery material. Before editing, capture the affected nodes in authorized private evidence keyed by stable ID. Include parent and order, position, text, style and variable bindings, instances and overrides, link targets, starts, triggers, actions and transition settings. Compare the same fields by ID afterwards. An agreed move may change a parent or position. An override can vanish without changing counts. Investigate unexpected differences before claiming equivalence.

Recheck neighboring work and walk changed paths both ways at overview, on arrival and at working zoom. After interruption reconcile first and retry only missing changes.

Test growth on a copy of the affected Product Map section. For example, add a participant card and lengthen its description. Verify text wrapping and independent card heights. Check that neighboring cards remain readable, later rows and links have room, and branch, shared and return links still reach their intended targets.

After restructuring a template copy, compare it with its starting inventory. Check variable and text style bindings, component instances and their overrides, editable placeholders, link destinations and retained prototype triggers and targets. In a clean starting copy, check for leftover channels, roles, sample records, archive entries and example IDs, including in hidden layers and nested instances. Confirm that planned removals left no dangling links or actions.

If the tool shows no action on a control, inspect the relevant component instance, parent layer or hotspot before drawing a conclusion. Cross-check against observed playback when available and leave the outcome open if the evidence is inconclusive.

Report link destinations, visual inspection, editability, actual prototype playback and project test results separately. An inspected action shows its configured destination. Claim playback only for the steps you ran and saw. Identify unchecked branches.
