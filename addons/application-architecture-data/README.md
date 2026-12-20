# Application Architecture and Data / Архитектура приложений и данных

## English

This add-on uses project files and available checks. It requires no plugin and grants no access to databases or external tools. Check permissions for each operation.

Ask for a result in ordinary language. For example, “Compare ways to migrate existing invoices without changing approved totals” or “Find where the full acceptance suite spends its time.” The skill chooses the relevant guidance for architecture, data, change safety or performance.

Keep technical decisions, contracts, tests and evidence in the project so they remain available after you disable the add-on. Code work requires no design access. Link a relevant scenario by ID to its contract and test results in the project. Include a Figma link only if the project uses that file for the scenario and you have access.

### Shared library

`application-architecture-data` 1.0.2 declares OCMI 0.2.0 as its minimum and excludes 0.3.0 and later. Both English and Russian are included.

Use only the verified home's `base/tools/Invoke-OcmiLibrary.ps1` with `-HomePath` and the target `-Language en` or `-Language ru`. Pass the verified folder containing the ZIP, `release.json` and `SHA256SUMS` to `-CatalogDelivery`. Check `-Mode Catalog` first. With approval, use `-Mode Connect -Id application-architecture-data` for a new default or `Update` for an upgrade. The default applies to inheriting projects and personal tasks.

Without `-CatalogDelivery`, run `-Mode Verify -Id application-architecture-data` with `-ProjectPath` for a connected project or `-PersonalItemId` for a personal item. Check `source` and `version`. Respect pins and opt-outs. Open `workflowPath` only if the status is `verified`.

## Русский

Дополнение работает с файлами проекта и доступными проверками. Обязательных плагинов нет. Подключение дополнения не даёт доступа к базам данных или внешним инструментам. Проверьте разрешения на конкретную операцию.

Сформулируйте поручение обычным языком. Например, «Сравни способы переноса выставленных счетов с сохранением согласованных сумм» или «Найди, на что уходит время полного приёмочного прогона». Навык выберет нужную справку по архитектуре, данным, безопасному изменению или производительности.

Храните технические решения, контракты, тесты и результаты проверок в проекте, чтобы они оставались доступны после отключения дополнения. Для работы с кодом доступ к макетам не нужен. Если задача затрагивает сценарий, свяжите его по ID с контрактом и результатами тестов в проекте. Добавляйте ссылку на Figma, только если проект использует этот файл для сценария и у вас есть доступ.

### Общая библиотека

Для `application-architecture-data` 1.0.2 в манифесте указан диапазон версий ОКПИ от 0.2.0 включительно до 0.3.0 исключительно. В комплекте есть русские и английские инструкции.

Используйте только `base/tools/Invoke-OcmiLibrary.ps1` из проверенного дома. Укажите `-HomePath` и нужный язык `-Language ru` или `-Language en`. В `-CatalogDelivery` передайте путь к проверенной папке с ZIP, `release.json` и `SHA256SUMS`. Сначала проверьте пакет через `-Mode Catalog`. С разрешения пользователя выполните `-Mode Connect -Id application-architecture-data` для первого подключения или замените `Connect` на `Update` для обновления. Выбранную версию наследуют проекты и личные задачи без своих настроек.

Для проверки выполните `-Mode Verify -Id application-architecture-data` без `-CatalogDelivery`. Для подключённого проекта добавьте `-ProjectPath`, для записи личной памяти — `-PersonalItemId`. Сверьте источник `source` и версию `version`. Учитывайте закреплённые версии, отключения и отказы. Открывайте `workflowPath` только при статусе `verified`.
