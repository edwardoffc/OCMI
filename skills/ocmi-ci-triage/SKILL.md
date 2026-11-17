---
name: ocmi-ci-triage
description: "Diagnose a failing or repeatedly returning check using causal evidence before another costly run."
---

# Causal CI and failure diagnosis

Use for a real failed or repeatedly returning check, not as a phase of every edit. Read the original failed log, command, revision, runner/tool versions and relevant fixtures. Compare CI and local modes, following the affected consumer; missing timing or evidence stays unknown.

Distinguish implementation, check premise, environment and unexplained instability. Choose one falsifiable hypothesis and the smallest authorized diagnostic that separates it from alternatives. Preserve WIP and original failed evidence; use isolated data and owned resources. A green retry alone does not establish a fix.

If setup fails before behavioral assertions, locate that layer before speculative product changes. After repeated failure or no progress, change the hypothesis, evidence or approach before another costly run. Do not weaken protected tests or completion criteria to obtain green; surface a contradictory premise for the responsible owner to resolve.

Return cause/evidence, changed approach, targeted result and remaining uncertainty in the existing task result or owning memory. Broader checks need an affected-dependency or concrete-risk reason. With no runnable environment, provide a bounded diagnosis and missing evidence, not PASS. This skill authorizes no production repair, release, installation or unattended retry; use a relevant specialist plugin's own workflow when available.

Original OCMI instructions under [MIT](../../LICENSE). Optional rationale: [Superpowers debugging](https://github.com/obra/superpowers/blob/bb92a77741419a4ab5f06e711a283343f1ada0c3/skills/systematic-debugging/SKILL.md).
