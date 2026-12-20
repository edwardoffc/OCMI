# API and integrations

Use this method when adding or changing an interface between modules or systems. Read the current contract, provider implementation and representative consumer calls. Record which consumers and deployed versions you verified, and flag any gaps. Identify the provider and consumer owners, who validates input, and which system can confirm a committed change.

Keep one authoritative definition for each contract in the project’s existing format and location. Describe the operation or event, access requirements, required and optional inputs, defaults, success response and side effects. Define stable error codes or types, what the caller can do for each error, and how the caller can tell whether a write took effect. For timeouts and redelivery that can repeat an effect, use the [background work and reliability guidance](background-and-reliability.md).

Check changes from the consumer’s perspective. Include observed dependencies on ordering, defaults and error semantics. Prefer compatible extensions where older consumers can still send valid requests and handle new responses. When behavior must break, agree with owners on the supported overlap, migration check and condition for retiring the older contract. Verify old consumers with the new provider and new consumers with the old provider if those versions will coexist.

Choose tools that fit the interface and project workflow. Use OpenAPI to describe HTTP APIs where the project uses it. Compare specifications before consumer tests using the existing compatibility tool, or consider [oasdiff](https://github.com/oasdiff/oasdiff) if the check is missing. Use Pact for interactions consumers rely on where consumer-driven tests fit, and Buf breaking checks for Protobuf where Buf fits the toolchain. Pair these checks with representative behavior tests.

Keep examples next to the contract. At a minimum, pair a normal request or event and its outcome with a material failure and its expected response. Add a compatibility example where release order matters. Link examples to checks in the project’s existing test suite.

[API and interface design](https://github.com/addyosmani/agent-skills/blob/main/skills/api-and-interface-design/SKILL.md) · [OpenAPI Specification](https://spec.openapis.org/oas/latest.html) · [Pact documentation](https://docs.pact.io/) · [Buf breaking change detection](https://buf.build/docs/breaking/)
