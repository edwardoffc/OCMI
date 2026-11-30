---
name: ocmi-code-review
description: "Review a code change for concrete defects, regressions and gaps in verification."
---

# Code review

Establish the intended behavior, exact change and applicable acceptance criteria. Trace affected entry points, callers and persisted data. Compare behavior at those boundaries, including relevant errors, retries, concurrent use and compatibility with existing data.

Prioritize correctness and regression risk. Look for boundary failures, exposed data, costly work and complexity when the changed path makes them plausible. Use existing focused checks where they cover the concern. Tie each finding to a location, a reachable condition and its consequence. Distinguish observed behavior from inference and state what remains unverified.

Order actionable findings by impact and include the smallest correction or check that would resolve each one. Respect review scope and the agreed acceptance criteria. Report a clean review with its actual coverage and limits.

Original OCMI instructions under [MIT](../../LICENSE). The method draws on [Addy Osmani's code review and quality](https://github.com/addyosmani/agent-skills/blob/main/skills/code-review-and-quality/SKILL.md).
