# Product Design and Figma / Проектирование продукта и Figma

## English

Ask for the outcome in your own words, such as “draft the first-use scenario” or “revise the Figma cover.”

For a product launch, try “We have a logo. What do we still need for our site and app?” When useful, Brand sits above Foundations on the Design System page. It brings together approved artwork, examples and usage rules. A request for a favicon can stay that small.

Choose where each result belongs. For example, “Keep the scenario in our product notes and use Figma only for screens.” Research, UX flows, voice guidelines, interface notes and handoff work in your existing documents or in a reply. You can use these methods without a Figma account, subscription or file.

Connecting the add-on supplies guidance only. Canvas work requires the official `figma` plugin, a confirmed file link for an existing file and permission for the requested operation. If access fails, you can continue locally and see what still needs checking. To move a decision, name its new home. The skill checks both directions and asks about conflicting edits before replacing anything. Your project keeps essential decisions even if you disable the add-on.

Try “Plan the first release for our rental desk” or “Revisit the plan for partial returns.” Expect a decision, the risk of getting it wrong and a small test. One error message can stay a single line. A full clickable product across platforms needs an explicit request.

Use only the pages that help. Start Here pairs a cover and grouped links. Product Map connects a short vision to rules and editable details. User Flows groups tasks with their outcomes and criteria. Wireframes answer layout questions. Design System holds shared values and components. Add detailed platform views as needed. Keep an existing Scenarios and Criteria page and manual edits unless you agree to a change.

Follow the [offline example](files/en/references/examples.md) from a booking conflict to a check. A visual approval can coexist with a development blocker. A separate handoff index is optional.

Keep filled examples separate. In a clean template, add channels, roles, records and scenario IDs as the project needs them.

To reuse a template, select an editable copy and say which examples to replace. The skill checks the copy’s links, components and prototype actions before and after the change. For a cover, you can request a one-time variation or save a preference for the file. The preview check and the thumbnail shown in the file browser are reported separately.

For an existing file, name the parts that can move and the shortcuts you rely on. Ask a newcomer to find a rule, a component state and the next safe action after a timeout. An upgrade leaves your files alone. When resuming, verify the effective version and revisit inherited navigation only within scope.

### Shared library

`product-design-figma` 1.2.1 declares OCMI 0.2.0 as its minimum and excludes 0.3.0 and later. Both English and Russian are included.

Use only the verified home's `base/tools/Invoke-OcmiLibrary.ps1` with `-HomePath` and the target `-Language en` or `-Language ru`. Pass the verified folder containing the ZIP, `release.json` and `SHA256SUMS` to `-CatalogDelivery`. Check `-Mode Catalog` first. With approval, use `-Mode Connect -Id product-design-figma` for a new default or `Update` for an upgrade. The default applies to inheriting projects and personal tasks.

Without `-CatalogDelivery`, run `-Mode Verify -Id product-design-figma` with `-ProjectPath` for a connected project or `-PersonalItemId` for a personal item. Check `source` and `version`. Respect pins and opt-outs. Open `workflowPath` only if the status is `verified`.

## Русский

Сформулируйте задачу своими словами, например «опиши первый вход пользователя» или «обнови обложку в Figma».

Перед запуском можно спросить «У нас уже есть логотип. Чего ещё не хватает для сайта и приложения?» При необходимости на листе Design System над Foundations появится секция Brand. В ней собраны утверждённые оригиналы, примеры и правила использования. Если нужен только favicon, можно ограничиться им.

Для каждого результата можно выбрать своё место. Например, «Оставь сценарий в описании продукта, а в Figma веди только экраны». Результаты исследования, сценарии, правила общения, описания интерфейсов и материалы для разработки можно получить в ответе или сохранить в документах проекта. Аккаунт, подписка и файл Figma для этого не нужны.

Дополнение предоставляет только инструкции. Для работы с холстом нужны официальный плагин `figma` и разрешение на нужную операцию. Для существующего файла нужна подтверждённая ссылка. Если доступ пропадёт, можно продолжить работу локально и увидеть, что осталось проверить. Для переноса решения укажите, где теперь его вести. Навык проверит переходы в обе стороны и уточнит спорные правки до замены. Основные решения останутся в проекте и после отключения дополнения.

Попробуйте «Спланируй первый выпуск для пункта проката» или «Пересмотри план с учётом частичного возврата». В ответе будут ближайшее решение, цена ошибки и небольшая проверка. Для одной ошибки может хватить строки текста. Полностью кликабельный продукт на нескольких платформах закажите прямо.

Выберите нужные листы. На Start Here собраны обложка и ссылки по задачам. Product Map связывает краткое видение с правилами и редактируемыми подробностями. На User Flows рядом с задачами видны исходы и критерии приёмки. Wireframes помогает проверить компоновку. В Design System хранятся общие параметры и компоненты. Добавляйте макеты платформ по необходимости. Существующий лист Scenarios and Criteria и ручные правки сохраняются до согласования изменений.

Пройдите [пример без сети](files/ru/references/examples.md) от конфликта брони до проверки. Даже при согласованном внешнем виде могут остаться препятствия для разработки. Отдельный указатель для передачи необязателен.

Храните заполненные примеры отдельно. В чистый шаблон добавляйте каналы, роли, записи и ID сценариев по мере появления материалов проекта.

Чтобы взять шаблон за основу, выберите редактируемую копию и укажите, какие примеры заменить. Навык сверит ссылки, компоненты и действия прототипа в копии до и после правок. Для обложки можно заказать разовый вариант или сохранить настройку для файла. В отчёте отдельно указано, как выглядит обложка в уменьшенном размере и проверена ли миниатюра в списке файлов.

Для существующего файла укажите, что можно перемещать и какие быстрые переходы важны. Попросите новичка найти правило, состояние компонента и безопасное действие после таймаута. Обновление само по себе не меняет файлы Figma. При продолжении сверьте действующую версию и пересмотрите прежнюю навигацию в пределах поручения.

### Общая библиотека

Для `product-design-figma` 1.2.1 в манифесте указан диапазон версий ОКПИ от 0.2.0 включительно до 0.3.0 исключительно. В комплекте есть русские и английские инструкции.

Используйте только `base/tools/Invoke-OcmiLibrary.ps1` из проверенного дома. Укажите `-HomePath` и нужный язык `-Language ru` или `-Language en`. В `-CatalogDelivery` передайте путь к проверенной папке с ZIP, `release.json` и `SHA256SUMS`. Сначала проверьте пакет через `-Mode Catalog`. С разрешения пользователя выполните `-Mode Connect -Id product-design-figma` для первого подключения или замените `Connect` на `Update` для обновления. Выбранную версию наследуют проекты и личные задачи без своих настроек.

Для проверки выполните `-Mode Verify -Id product-design-figma` без `-CatalogDelivery`. Для подключённого проекта добавьте `-ProjectPath`, для записи личной памяти — `-PersonalItemId`. Сверьте источник `source` и версию `version`. Учитывайте закреплённые версии, отключения и отказы. Открывайте `workflowPath` только при статусе `verified`.
