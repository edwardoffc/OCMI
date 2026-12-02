# Technical and cross-system scenarios

Keep user steps and visible outcomes in the product flow. Keep detailed API, event and storage rules beside the owning implementation or technical specification. Use one scenario ID to link the flow, the repository contract and the acceptance checks.

For a cross-system scenario, record these details where they affect the result.

- The initiating role or process, its trigger, required permissions and starting state.
- The participating systems, the owner of each state change and what confirms that it happened.
- The expected result and material alternatives, such as denial, a delay, partial success, duplicate delivery or an interrupted connection.
- The recovery action, its retry conditions and the user-visible response when the outcome is unknown.
- One observable acceptance check for the normal path and each material alternative.

Use a sequence diagram to clarify ownership and order, or a state diagram to clarify legal transitions. Include the variant that matters to the design. The examples depict a proposed submission contract.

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
    Unknown --> Ready: Status lookup allows retry
```

In Figma, label the corresponding screens or states with the scenario ID and a link to the repository. Before handoff, check that every visible branch maps to a supported behavior or an explicitly open decision. [Sequence diagrams](https://mermaid.js.org/syntax/sequenceDiagram.html) · [State diagrams](https://mermaid.js.org/syntax/stateDiagram.html)

For a scenario catalog or flow on a working Design page, use [canvas layout](canvas-layout.md).
