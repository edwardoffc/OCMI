---
name: ocmi-search-first
description: "Find an existing in-scope implementation or suitable dependency before building a new capability."
---

# Search before building

Use when a task needs a capability whose existing implementation is uncertain. Reuse current evidence when it already locates the right implementation.

Read the relevant code-map entry and required task inputs, then search symbols, callers, tests and package manifests within the assigned root. Check the real consumer and compatibility, not just a matching name. Expand incomplete searches within scope; truncated output does not establish absence.

If a local gap remains and external access is authorized, compare a suitable dependency with a small local implementation: API fit, maintenance, license, transitive dependencies and operational cost. Use primary documentation for current APIs. Never send private code, paths, customer data or secrets in queries. Finding a dependency authorizes neither installation nor new access.

Return the located path/symbol and evidence, or a concise reuse/extend/build recommendation with tradeoffs and unresolved gaps. Record useful consequences in the existing task result or owning project memory; create no second inventory. If tools are unavailable, name the unverified area. Prefer an available specialist plugin for its own workflow; this skill launches no researcher, installer or global search.

Original OCMI instructions under [MIT](../../LICENSE). Optional rationale: [ECC search-first](https://github.com/affaan-m/ECC/blob/76aaa77df6adc5b889e689007bf99b9a4f74af34/skills/search-first/SKILL.md).
