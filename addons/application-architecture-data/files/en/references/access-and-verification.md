# Access and architecture verification

For each important operation, name the actor, action, resource and owner. Include human users, service identities and workers. Record where the system obtains trusted tenant or ownership information and where it enforces the rule. Scope permissions to the actions and resources each actor needs. Apply the rule at every supported path to the resource, including background work and indirect access through derived views.

## Turn boundaries into checks

Write each invariant in terms of a condition the system can demonstrate. For a tenant-owned record, show that an authorized actor can act within its tenant and a similarly privileged actor from another tenant is denied. Check resulting writes and emitted events as well as the response. For an ownership transfer, identify who can initiate it, when the new authority takes effect, and which previously permitted actions change. Use requirements relevant to the change when the project adopts a standard. [OWASP Application Security Verification Standard](https://asvs.owasp.org/)

Use the project's existing checks at the boundary they can verify. A structural test can enforce dependency direction or prevent a module from bypassing the component that owns writes. An integration test can verify that an authorization rule holds for a stored resource reached through more than one entry point. For each architecture rule worth enforcing, name its owner and the failure the check must detect. Prefer the repository's existing dependency tooling or test framework. [dependency-cruiser](https://github.com/sverweij/dependency-cruiser) · [ArchUnit user guide](https://www.archunit.org/userguide/html/000_Index.html)

## Verify the result in operation

Choose a service-level indicator that reflects the claimed result, such as the share of accepted jobs that finish by the caller's deadline. Define the eligible operations, what counts as success, the observation window and the target SLO. Use metrics to evaluate the target and traces or structured logs to explain a missed result. Include enough context to follow an operation across boundaries while keeping secrets and private payloads out of telemetry. [Google SRE on service-level objectives](https://sre.google/sre-book/service-level-objectives/) · [OpenTelemetry signals](https://opentelemetry.io/docs/concepts/signals/)
