---
name: application-architecture-data
description: "Design or review software architecture, API contracts, data models and migrations, reliability, offline data flows, or application and test harness performance."
---

# Application Architecture and Data

Use the workflow verified by the OCMI library for this project or personal task. Identify the decision and how to check it. Trace the affected path in current source. For new systems, start from the workload and constraints. Separate observations, proposals and gaps in evidence.

| Work | Read when needed |
| --- | --- |
| Choose boundaries or evolve an existing system | [Application architecture](references/application-architecture.md) |
| Design or change an interface, service contract or event | [API and integrations](references/api-and-integrations.md) |
| Choose storage or model ownership, constraints and relations | [Data modeling](references/data-modeling.md) |
| Change stored data or prove a preserving upgrade or restore | [Migrations and recovery](references/migrations-and-recovery.md) |
| Design background work, delivery and recovery | [Background work and reliability](references/background-and-reliability.md) |
| Design local storage, offline behavior or synchronization | [Local and mobile apps](references/local-and-mobile.md) |
| Define access boundaries and verifiable architecture rules | [Access and verification](references/access-and-verification.md) |
| Diagnose slow application paths or expensive acceptance runs | [Performance and test harnesses](references/performance-and-test-harness.md) |

Open the relevant reference and follow another for a concrete dependency. Compare options by requirements, cost and observable risk. Record significant decisions in the existing project log. Keep contracts, migrations and checks with their owning source.

Keep tests and evidence in the project so they remain available when the add-on is disabled. Link affected scenarios by ID to project contracts and test results. Include a Figma link only if the project chose that file for the scenario and you have access. Continue code work from project sources without requiring design access.

Reuse project checks and shared code review, data validation, documentation or CI triage as needed. Route routine fixes through shared or project workflows. Use tools and environments within the assigned scope. Confirm access and permission for the requested operation before connecting to a database or external service.
