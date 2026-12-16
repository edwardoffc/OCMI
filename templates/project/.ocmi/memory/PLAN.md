# Example project plan

This example shows how an existing project can expand its single queue.

Publish a one-page opening-hours timetable for the six library branches.
Use the owner-approved branch roster and keep this assignment within draft review.
The owner approves publication after print review.

## BLOCK-1000 Opening-hours timetable

Active. Requires [BLOCK-999](#block-999-branch-roster).
Accept the block when the owner approves a print proof that lists all six
branches, their Saturday hours and their Sunday closure.

Bundle order — draft and check the timetable, then obtain print approval.
Next ready — [BUNDLE-1000](#bundle-1000-timetable-draft).

### BUNDLE-1000 Timetable draft

Ready. Accept when the draft shows all six branches exactly once, matches
the approved schedule for weekdays and Saturday, and marks each branch
closed on Sunday. Compare the draft with the independent check table, fix
any differences and repeat the comparison before queuing print review.

The draft and check table can be prepared in parallel from the approved
roster and schedule. The editor owns `draft/timetable.md`, the reviewer owns
`checks/expected-hours.csv`, and the project lead owns the integrated check.

#### TASK-1000 Draft the opening hours

Ready after [TASK-999](#task-999-verify-roster). The draft uses one row per
approved branch and labels weekday, Saturday and Sunday hours separately.

#### TASK-1001 Prepare the check table

Ready after [TASK-999](#task-999-verify-roster). The table records one
expected weekday, Saturday and Sunday value per branch from the approved schedule.

### BUNDLE-1001 Print approval

Pending [BUNDLE-1000](#bundle-1000-timetable-draft). Accept when all hours
are legible on one A4 page and the owner approves the proof.

## BLOCK-999 Branch roster

Accepted 10 December 2026. The approved roster covers all six branches.

### BUNDLE-999 Approved branch roster

#### TASK-999 Verify roster

Acceptance record — compared the roster with the owner’s branch list.
All 6 of 6 branches matched and no branch codes were duplicated.
