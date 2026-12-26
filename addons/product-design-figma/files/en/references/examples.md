# A court booking workspace

Players can move a booking. If someone else takes the new time, the original booking must survive. Use this fictional brief to compare layouts. Keep its roles, channels, IDs and content out of reusable templates.

Open each SVG directly to follow the local links. If your viewer only shows a preview, read the SVG as text. Match the fragment in `xlink:href` to the group’s `id` in the named file or the current one. The drawings show workspace navigation. Build native editable elements in Design and check actual interactions separately.

## Start Here

![Cover aligned with two groups of cards](examples/start.svg)

The editable 1920 × 1080 cover is shown at reduced scale. The index grows independently. Each card explains what the reader will find. Open User Flows to choose a task, or Designs to go straight to the time picker.

## Product Map

![A shared journey below the center](examples/map.svg)

The journey below the tree connects a change of plans with the rule for keeping the original booking. Follow Rules to the section on rescheduling. Use the links below its cards to open the scenario, compare prices or return to Rules.

![The journey on the left and a second row of rules on the right](examples/map-side.svg)

This alternative shows navigation within the tree and its sections. The journey sits beside the tree. The cancellation rule has its own card in a new row. In both layouts, each detail section has a subtle fill behind its heading, cards and shared links. The card groups stay transparent, with open canvas between sections.

Try adding a coach to the participants in an editable copy. Give the coach a separate card in the next row. Extend its description until the text wraps. Let the return link move down with the row. In the side layout, move the journey section down if needed. Check the other cards, curves and links at overview and working zoom.

## Pricing a change

![A wide quotation and two rows comparing prices and changes to prepaid bookings](examples/sections.svg)

Read the club’s request as one quotation. Follow Rates to compare the two hourly prices. The list shows what each price includes. These rates are assumptions. Moving from 14:00 to 19:00 would cost an extra 400 ₽. Showing the charge before confirmation is a proposal. The club still needs to decide how to refund the difference for a move in the opposite direction. Use the links below both rows to reopen the club request, check the booking rules on the main map or return to Rates.

## From a task to a check

![Task index with linked excerpts from the scenario, screens and check](examples/roles.svg)

Choose Reschedule, then Choose a time. Open Time unavailable and follow Pick another time back to the picker. Return to Reschedule, open the booking check and follow its link back to the decision. The drawing places excerpts side by side so you can trace the links across working pages. The scenario and check keep their IDs in the source.

## A growing workspace

![Task entry, local choices, map detail and a slot family](examples/workspace.svg)

Find the booking rule from the overview and return. Locate a value, the slot states and their use. Add a cancellation journey to the local flow and platform catalogs. Can someone find it without a new front-page card?

![Decision after an interrupted booking change](examples/retry.svg)

Trace the [proposed contract](technical-scenarios.md) for a lost response. The original booking stands until confirmation. Keep the choice, look up the same request and try a second interruption. No branch from pending may submit again. Check the result against a single active booking.

## From wire to delivery

The player wants to move a Saturday booking without losing it. Open Rules on the map, then follow the rescheduling flow. On a static wire place the current time above the new choice, followed by the price difference and confirmation. At phone width stack the two times and keep the action reachable when a conflict wraps. In the detailed picker, reuse the time-slot component, aligned digits and a check mark. A disabled slot cannot be selected.

For a copy-only request, propose “12:00 is taken. Choose another time.” Add reassurance about 10:00 only when confirmed. In an older file keep the manually positioned help link and the existing flow ID.

For [handoff](review.md), let a designer follow Choose a time → Slot states to build another picker. Have a developer follow Reschedule → Booking rules → Reschedule → Check the booking → Reschedule. The player can change only their own booking. Validate availability at confirmation. In the proposed repository check `T-17A`, assert that the original survives a conflict and exactly one booking remains after retry. Verify the actual contract and access before claiming readiness. Label the approved picker separately from the draft refund path. A cheaper slot still needs a refund rule.

## Layouts to avoid

![A bare list, disconnected topics and prominent technical labels](examples/failures.svg)

Restore the cover and task groups. Connect each summary to the center and move details near their branch. Lead with the action and keep the channel at group level. Use amber only for issues that need attention.

At bottom left, the club’s request, a proposal, an open question and links compete for space in one panel. Try finding the time limit. On the right, the question has its own card. When the club answers, edit that card and leave the shared links below the group.
