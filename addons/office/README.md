# Office 1.0.1

## English

Use Office to revise a Word report, check a forecast in Excel, update a PowerPoint chart or prepare a PDF. It also covers Google Docs, Sheets and Slides. See the [worked examples](files/en/references/examples.md).

For new files, Office offers two or three styles if you have not specified one. It recommends one for your task and waits for your choice. You can also ask it to decide. Edits and exports keep the existing design unless you request a change.

The package supplies guidance. It has no required plugin. Use an available file tool or an authorized service for the requested format. Checking native behavior requires access to the target editor. Connecting Office grants no account access.

### Shared library

`office` 1.0.1 declares OCMI 0.2.0 as its minimum and excludes 0.3.0 and later. Both English and Russian are included.

Use only the verified home's `base/tools/Invoke-OcmiLibrary.ps1` with `-HomePath` and the target `-Language en` or `-Language ru`. Pass the verified folder containing the ZIP, `release.json` and `SHA256SUMS` to `-CatalogDelivery`. Check `-Mode Catalog` first. With approval, use `-Mode Connect -Id office` for a new default or `Update` for an upgrade. The default applies to inheriting projects and personal tasks.

Without `-CatalogDelivery`, run `-Mode Verify -Id office` with `-ProjectPath` for a connected project or `-PersonalItemId` for a personal item. Check `source` and `version`. Respect pins and opt-outs. Open `workflowPath` only if the status is `verified`.

## Русский

С Office можно исправить отчёт Word, проверить прогноз в Excel, обновить диаграмму PowerPoint или подготовить PDF. Есть инструкции для Google Документов, Таблиц и Презентаций. Посмотрите [примеры](files/ru/references/examples.md).

Если вы не указали стиль нового файла, агент предложит два или три варианта, объяснит, какой лучше подходит для вашей задачи, и дождётся выбора. Можно поручить выбор самому агенту. При правке и экспорте оформление сохранится, если вы не попросите его изменить.

В комплект входят инструкции. Обязательных плагинов нет. Для работы с файлом нужен подходящий инструмент или разрешённый доступ к сервису. Для проверки функций редактора потребуется сам редактор. Подключение Office не даёт доступа к аккаунтам.

### Общая библиотека

Для `office` 1.0.1 в манифесте указан диапазон версий ОКПИ от 0.2.0 включительно до 0.3.0 исключительно. В комплекте есть русские и английские инструкции.

Используйте только `base/tools/Invoke-OcmiLibrary.ps1` из проверенного дома. Укажите `-HomePath` и нужный язык `-Language ru` или `-Language en`. В `-CatalogDelivery` передайте путь к проверенной папке с ZIP, `release.json` и `SHA256SUMS`. Сначала проверьте пакет через `-Mode Catalog`. С разрешения пользователя выполните `-Mode Connect -Id office` для первого подключения или замените `Connect` на `Update` для обновления. Выбранную версию наследуют проекты и личные задачи без своих настроек.

Для проверки выполните `-Mode Verify -Id office` без `-CatalogDelivery`. Для подключённого проекта добавьте `-ProjectPath`, для записи личной памяти — `-PersonalItemId`. Сверьте источник `source` и версию `version`. Учитывайте закреплённые версии, отключения и отказы. Открывайте `workflowPath` только при статусе `verified`.
