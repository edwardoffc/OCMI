---
name: ocmi-browser-check
description: "Verify user-visible web behavior by running a representative scenario in a real browser."
---

# Browser verification

Identify the authorized target, starting state, user actions and expected visible outcome. Prefer the available browser tool or the project's existing Playwright setup. Use scoped test data and an isolated session when needed. When automating, locate controls by accessible roles or labels and wait for the expected visible outcome.

Exercise the affected workflow from entry through the result and check a material failure or recovery path when relevant. Confirm completion from the visible outcome of the actions. Capture a screenshot, trace or console detail only when it helps verify the outcome or explain a failure.

Report target, scenario, expected and observed results, evidence and any untested step. If a browser or test state is unavailable, record the precise gap.

Original OCMI instructions under [MIT](../../LICENSE). Method references are [Playwright best practices](https://playwright.dev/docs/best-practices) and [OpenAI frontend testing](https://github.com/openai/plugins/blob/main/plugins/build-web-apps/skills/frontend-testing-debugging/SKILL.md).
