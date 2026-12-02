# Product Design and Figma sources / Источники пакета

The package contains original OCMI method notes in two languages. The links below identify the upstream instructions and licenses at the reviewed GitHub commits. The Figma plugin supplies its native workflows in the tool host.

В пакет входят собственные методические инструкции ОКПИ на двух языках. Ссылки ведут к исходным инструкциям и лицензиям в проверенных коммитах GitHub. Рабочие процессы Figma предоставляет официальный плагин в клиенте.

| Method / Метод | Author / Автор | Source and license / Источник и лицензия |
| --- | --- | --- |
| `product-discovery` | Magnus Hedemark | [Pinned source](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/product-discovery/SKILL.md) · [MIT](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/LICENSE.md) |
| `customer-journey-map` | Paweł Huryn | [Pinned source](https://github.com/phuryn/pm-skills/blob/9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef/pm-market-research/skills/customer-journey-map/SKILL.md) · [MIT](https://github.com/phuryn/pm-skills/blob/9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef/LICENSE) |
| `product-design-and-ux` | Magnus Hedemark | [Pinned source](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/product-design-and-ux/SKILL.md) · [MIT](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/LICENSE.md) |
| `test-scenarios` | Paweł Huryn | [Pinned source](https://github.com/phuryn/pm-skills/blob/9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef/pm-execution/skills/test-scenarios/SKILL.md) · [MIT](https://github.com/phuryn/pm-skills/blob/9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef/LICENSE) |
| `interface-design` | Damola Akinleye | [Pinned source](https://github.com/Dammyjay93/interface-design/blob/2f9be3206855bcb2d1d0af262c8bae25cba6658d/.claude/skills/interface-design/SKILL.md) · [MIT](https://github.com/Dammyjay93/interface-design/blob/2f9be3206855bcb2d1d0af262c8bae25cba6658d/LICENSE) |
| `web-accessibility` | Magnus Hedemark | [Pinned source](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/web-accessibility/SKILL.md) · [MIT](https://github.com/magnus919/agent-skills/blob/58881b741f13311142484161566f2421700c17a1/LICENSE.md) |
| `apple-design` | Emil Kowalski | [Pinned source](https://github.com/emilkowalski/skills/blob/cdc447ac47ade70daa931b5134a56f9ba0b26e95/skills/apple-design/SKILL.md) · [MIT](https://github.com/emilkowalski/skills/blob/cdc447ac47ade70daa931b5134a56f9ba0b26e95/LICENSE) |
| `review-animations` | Emil Kowalski | [Pinned source](https://github.com/emilkowalski/skills/blob/cdc447ac47ade70daa931b5134a56f9ba0b26e95/skills/review-animations/SKILL.md) · [MIT](https://github.com/emilkowalski/skills/blob/cdc447ac47ade70daa931b5134a56f9ba0b26e95/LICENSE) |

The upstream `review-animations` skill declares `disable-model-invocation: true`. The package routes animation reviews to its own method note and leaves invocation of the upstream skill to the host's rules.

В исходном `review-animations` задано `disable-model-invocation: true`. Для проверки анимации пакет направляет агента к своей методической инструкции. Вызов исходного навыка регулируется клиентом.

## Public references / Открытые руководства

- Figma workflows and tool capabilities. [Figma MCP tools and prompts](https://developers.figma.com/docs/figma-mcp-server/tools-and-prompts/)
- Fluid interaction design principles. [Apple WWDC, Designing Fluid Interfaces](https://developer.apple.com/videos/play/wwdc2018/803/)
- Accessibility evaluation methods and evidence. [W3C WAI, Evaluating Web Accessibility](https://www.w3.org/WAI/test-evaluate/)
- Participant task and prototype review guidance. [GOV.UK Service Manual, Moderated usability testing](https://www.gov.uk/service-manual/user-research/using-moderated-usability-testing)
