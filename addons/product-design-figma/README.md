# Product Design and Figma / Проектирование продукта и Figma

## English

Ask for the outcome in your own words, such as “draft the first-use scenario” or “revise the Figma cover.”

Choose where each result belongs. For example, “Keep the scenario in our product notes and use Figma only for screens.” Research, UX flows, voice guidelines, interface notes and handoff work in your existing documents or in a reply. You can use these methods without a Figma account, subscription or file.

Connecting the add-on supplies guidance only. Canvas work requires the official `figma` plugin, a confirmed file link for an existing file and permission for the requested operation. If access fails, you can continue locally and see what still needs checking. To move a decision, name its new home. The skill checks both directions and asks about conflicting edits before replacing anything. Your project keeps essential decisions even if you disable the add-on.

A new product file starts with two pages. Start Here pairs an editable cover with cards grouped by task. Product Map connects the product to its main topics. Each branch opens a section with a heading, separate cards and a link back. You can add a participant or revise a rule on its own card. For a smaller assignment, you can ask for just one screen or a combined overview. Existing layouts stay in place unless you ask to change them.

On large pages, find scenarios by role or goal, wireframes and designs by function, components by family and prototypes by journey. Follow the links from a decision to the screen, recovery path and project check. See the [offline examples](files/en/references/examples.md) for two map layouts and a complete route.

Keep filled examples separate. In a clean template, add channels, roles, records and scenario IDs as the project needs them.

To reuse a template, select an editable copy and say which examples to replace. The skill checks the copy’s links, components and prototype actions before and after the change. For a cover, you can request a one-time variation or save a preference for the file. The preview check and the thumbnail shown in the file browser are reported separately.

### Shared library

`product-design-figma` 1.1.2 declares OCMI 0.2.0 as its minimum and excludes 0.3.0 and later. Both English and Russian are included.

Use only the verified home's `base/tools/Invoke-OcmiLibrary.ps1` with `-HomePath` and the target `-Language en` or `-Language ru`. Pass the verified folder containing the ZIP, `release.json` and `SHA256SUMS` to `-CatalogDelivery`. Check `-Mode Catalog` first. With approval, use `-Mode Connect -Id product-design-figma` for a new default or `Update` for an upgrade. The default applies to inheriting projects and personal tasks.

Without `-CatalogDelivery`, run `-Mode Verify -Id product-design-figma` with `-ProjectPath` for a connected project or `-PersonalItemId` for a personal item. Check `source` and `version`. Respect pins and opt-outs. Open `workflowPath` only if the status is `verified`.

## Русский

Сформулируйте задачу своими словами, например «опиши первый вход пользователя» или «обнови обложку в Figma».

Для каждого результата можно выбрать своё место. Например, «Оставь сценарий в описании продукта, а в Figma веди только экраны». Результаты исследования, сценарии, правила общения, описания интерфейсов и материалы для разработки можно получить в ответе или сохранить в документах проекта. Аккаунт, подписка и файл Figma для этого не нужны.

Дополнение предоставляет только инструкции. Для работы с холстом нужны официальный плагин `figma` и разрешение на нужную операцию. Для существующего файла нужна подтверждённая ссылка. Если доступ пропадёт, можно продолжить работу локально и увидеть, что осталось проверить. Для переноса решения укажите, где теперь его вести. Навык проверит переходы в обе стороны и уточнит спорные правки до замены. Основные решения останутся в проекте и после отключения дополнения.

Новый файл продукта начинается с двух листов. На Start Here рядом с редактируемой обложкой расположены карточки, сгруппированные по задачам. На Product Map от центра карты расходятся ветви по темам. Каждая ветвь ведёт к разделу с заголовком, отдельными карточками и обратной ссылкой. Можно добавить участника или изменить правило в своей карточке. Для небольшой задачи можно запросить один экран или общий обзор на одном листе. Существующая компоновка сохранится, пока вы не попросите её изменить.

На больших листах ищите сценарии по роли или цели, каркасы и макеты по функции, компоненты по семейству и прототипы по маршруту. От решения по ссылкам можно перейти к экрану, восстановлению после ошибки и проверке в проекте. В [примерах для работы без сети](files/ru/references/examples.md) показаны два варианта карты и путь от роли до проверки.

Храните заполненные примеры отдельно. В чистый шаблон добавляйте каналы, роли, записи и ID сценариев по мере появления материалов проекта.

Чтобы взять шаблон за основу, выберите редактируемую копию и укажите, какие примеры заменить. Навык сверит ссылки, компоненты и действия прототипа в копии до и после правок. Для обложки можно заказать разовый вариант или сохранить настройку для файла. В отчёте отдельно указано, как выглядит обложка в уменьшенном размере и проверена ли миниатюра в списке файлов.

### Общая библиотека

Для `product-design-figma` 1.1.2 в манифесте указан диапазон версий ОКПИ от 0.2.0 включительно до 0.3.0 исключительно. В комплекте есть русские и английские инструкции.

Используйте только `base/tools/Invoke-OcmiLibrary.ps1` из проверенного дома. Укажите `-HomePath` и нужный язык `-Language ru` или `-Language en`. В `-CatalogDelivery` передайте путь к проверенной папке с ZIP, `release.json` и `SHA256SUMS`. Сначала проверьте пакет через `-Mode Catalog`. С разрешения пользователя выполните `-Mode Connect -Id product-design-figma` для первого подключения или замените `Connect` на `Update` для обновления. Выбранную версию наследуют проекты и личные задачи без своих настроек.

Для проверки выполните `-Mode Verify -Id product-design-figma` без `-CatalogDelivery`. Для подключённого проекта добавьте `-ProjectPath`, для записи личной памяти — `-PersonalItemId`. Сверьте источник `source` и версию `version`. Учитывайте закреплённые версии, отключения и отказы. Открывайте `workflowPath` только при статусе `verified`.
