# Операции в Figma

Для разрешённых операций в Figma используйте доступный официальный плагин и Figma MCP. Применяйте `figma-create-new-file` только по запросу на создание файла, а перед работой с холстом или `use_figma` — `figma-use`. Перехват рабочего стола и использование общей мыши или клавиатуры требуют отдельного разрешения.

| Работа | Процесс Figma |
| --- | --- |
| Составные макеты и рабочие карты в Design | `figma-generate-design` |
| Компоненты, варианты, переменные | `figma-generate-library` |
| FigJam и диаграммы | `figma-use-figjam` для FigJam, `figma-generate-diagram` для поддерживаемых диаграмм |
| Импорт, реализация или привязка кода | `figma-code-workflows` для разрешённого импорта, `figma-design-to-code` для реализации и перед `get_design_context`, `figma-code-connect` для привязки компонентов |
| Спецификация или движение | `figma-spec`, `figma-use-motion` для движения в Figma, `figma-implement-motion` для реализации |
