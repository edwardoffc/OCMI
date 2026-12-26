# Technical and cross-system scenarios

Show user steps and visible outcomes in the product flow. Keep API, event and storage rules with the owning implementation or spec. Link the flow, contract and acceptance checks by scenario ID.

- Record the actor, trigger, permissions and starting state.
- Name participating systems, state owners and what confirms each change.
- Include the expected result and consequential variants such as denial, delay, partial success, duplicate delivery or disconnect.
- Define recovery, retry conditions and what the user sees when the outcome is unknown.
- Give the normal path and each consequential variant an observable acceptance check.

A lookup number identifies the original request. It does not establish a safe retry key. Wait for a definitive outcome and check the contract before specifying how to resubmit. If still unknown, keep the input and offer status lookup or support.

Use a sequence diagram for order and ownership or a state diagram for legal transitions. Show variants that affect the design. The examples show a proposed contract.

```mermaid
sequenceDiagram
    participant App as Client
    participant Service as Service
    App->>Service: Submit with request ID
    alt Confirmation received
        Service-->>App: Submission confirmed
    else Connection interrupted
        App->>Service: Look up the same request ID after reconnecting
        Service-->>App: Current submission status
    end
```

```mermaid
stateDiagram-v2
    [*] --> Ready
    Ready --> Submitting: Submit
    Submitting --> Confirmed: Receipt received
    Submitting --> Unknown: Connection interrupted
    Unknown --> Confirmed: Status lookup confirms submission
    Unknown --> Unknown: Still pending, look up again
    Unknown --> Rejected: Final rejection
    Submitting --> Rejected: Final rejection
    Rejected --> Ready: Corrected and allowed by contract
    Unknown --> Ready: Service confirms nothing was sent and authorizes retry
```

Before handoff, map every visible branch to supported behavior or an open decision. If the project uses Figma for these screens, include the scenario ID and a permitted reference back to the project. For a Design catalog or flow, use [working views](working-views.md) and [canvas layout](canvas-layout.md). [Sequence diagrams](https://mermaid.js.org/syntax/sequenceDiagram.html) · [State diagrams](https://mermaid.js.org/syntax/stateDiagram.html)
