# Application architecture

Use this method when assessing an application, choosing where a change belongs or planning a replacement. Start with one representative flow. Read its entry points, callers, dependency declarations, state writes and available deployment configuration. Trace the flow to its observable result. Link the files, tests or runtime evidence behind each finding. Mark separately what you observed, what remains unknown and what you propose.

Identify the people and external systems the application serves. For each affected module, state its responsibility, allowed dependencies and owner of writes. Show where control and data cross boundaries. List the deployable units and the parts that must release or recover together. A module boundary can stay inside one deployable unit. Consider domain-driven design or a separate service when a concrete problem calls for it and the project can support the added coordination or operating cost.

Compare the smallest viable change within the current structure with a plausible alternative. Use the same measurable quality targets for both. For example, compare request latency at the expected load, time to restore service or how many consumers need coordinated releases. State the baseline or mark it unknown. Name the trade-off and the check that could change the decision.

Draw a C4 system context or container diagram when it helps settle a boundary question. Add a component or deployment view only if it answers a remaining question. Label views as current or proposed. For a consequential choice, use the existing architecture decision record or decision log to capture context, alternatives, the decision, consequences and a condition for revisiting it.

For incremental modernization, choose one capability with a boundary where old and new paths can coexist. Establish the expected behavior and write owner during coexistence. Define the cutover check, rollback conditions and evidence required to retire the old path.

[C4 diagrams](https://c4model.com/diagrams) · [Documenting architecture decisions](https://www.cognitect.com/blog/2011/11/15/documenting-architecture-decisions) · [Strangler Fig](https://martinfowler.com/bliki/StranglerFigApplication.html)
