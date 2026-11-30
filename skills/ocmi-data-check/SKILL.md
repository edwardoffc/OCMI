---
name: ocmi-data-check
description: "Validate the data behind a transformed dataset, reported metric or analytical deliverable."
---

# Data validation

Identify the source or snapshot, row meaning, key, filters, period, units and expected result. Select checks that could change the conclusion. Check required fields and types, missing values, duplicates, ranges and join cardinality where applicable. Preserve the meaning of missing values and zeroes.

Trace a representative record and reconcile counts or totals across the affected steps. For a reported metric, verify the numerator, denominator and units against the source definition. Use a read-only check or isolated output where possible and preserve the original inputs.

Report the input version, checks with expected and observed values, discrepancies and their effect on the result. State what remains unverified. Keep sensitive records out of examples and evidence shared beyond their authorized audience.

Original OCMI instructions under [MIT](../../LICENSE). The method draws on [OpenAI's validate-data](https://github.com/openai/plugins/blob/main/plugins/data-analytics/skills/validate-data/SKILL.md).
