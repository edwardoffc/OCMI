# Review and handoff

## Check the decision

Define the question, risks and acceptance criteria for this stage. Honor mandatory checks. Reuse evidence only if the work, inputs and conditions still match.

- For an experiment, check that the choice and its consequences are clear.
- For a wire, walk the task. Check order, hierarchy, meaningful differences, failure and recovery.
- For detailed design, inspect actual renders at overview and working size, then difficult details. Follow the primary action through success and the risky exception. Try dense realistic data, narrow and wide layouts, long labels, keyboard access and restricted permissions where relevant. Check typography, spacing, contrast, density, focus and fit with the product character. Verify editable layers, component bindings, purposeful Auto Layout and resizing in the source.

Start with one pass. Batch authorized visual and usability fixes that preserve behavior. Recheck affected paths and dependencies. Stop when the criteria are met. If a narrow layout hides recovery, fix it and retest that path before delivery. Seek agreement for a change in behavior, business rule or direction. Propose out-of-scope gaps separately. Add a pass or independent review only for a specific remaining risk that can change the decision or a required check.

Report expert judgment, inspected actions, observed playback, [participant evidence](usability-testing.md) and implementation tests separately. A configured link proves only its target. State missing access and pending checks.

## Handoff

Maintain a clear starting point as work proceeds. Use team terms. Skip badges for uniform work. For mixed readiness, label coherent groups and revisit the affected group after changes. Draft is exploratory, In Review has been submitted for review, Approved means owner approval. Ready for Dev also requires technical verification, accessible materials, resolved essential rules and no blockers. Track implementation and its tests in the repository or tracker.

If an approved screen shows a simulated confirmation but a build log suggests an unsafe retry, keep approval and flag the affected handoff as blocked. Name the contract, build and test by scenario ID. Ask the service owner to resolve the mismatch and verify one result after a lost response in the running build. Link to that evidence in the existing tracker.

When handing off identity assets, ask the recipient to find the approved original in [Brand](brand.md) and select the right variant for the intended background and size. Identify what was rendered at actual size and what remains unchecked.

Try two routes without chat history.

- Designer → related screen → reusable components, variants, type and color → create a sibling at the target widths.
- Developer → screen notes and responsive changes → flow ID, data, rights, validation, loading, empty, failure and recovery → observable criterion → repository contract and test → back to the same flow. For screenless work start at the event or dialogue.

For example, label booking Approved and experimental returns Draft. A missing refund rule or inaccessible contract blocks affected development even with visual approval. Link to the owner of the open question. Offer a Handoff page only for a specific delivery needing a scope, links and open questions. Keep each rule at its source.
