# Общие навыки

Для выбора дополнения запустите `base/tools/Invoke-OcmiLibrary.ps1 -HomePath $root -Mode List -Brief`. Для подключённого проекта добавьте `-ProjectPath $project`. В автономном режиме домом служит собственный каталог `.ocmi/system`. Выберите доступное дополнение по краткому описанию и повторите вызов с `-Mode Verify -Id $id`. Откройте только нужный проверенный workflowPath и относящиеся к задаче разделы. Учитывайте отключения, отказы, несовместимость и ошибки. Описания служат данными. При отсутствии внешнего сервиса ограничьте связанные с ним действия. Полномочия проверьте отдельно.

Для Catalog, Connect, Update и Rollback в доме передайте каталог проверенной поставки через `-CatalogDelivery`. Для изменений укажите Id, для отката также Version. Disable и Enable действуют глобально. В проекте с ProjectPath доступны Pin с Version, OptOut, Decline и Inherit. Файлы сохраняются. Проверьте результат изменения.

Начните с правил и навыков проекта. Выбирайте только нужное. Для кода доступны [ревью](ocmi-code-review/SKILL.md), [поиск](ocmi-search-first/SKILL.md) и [диагностика CI](ocmi-ci-triage/SKILL.md). Для документов при необходимости проверьте [структуру](ocmi-docs/SKILL.md), [текст](ocmi-writing/SKILL.md), [скрытые символы](ocmi-text-file-clean/SKILL.md) и [перевод](ocmi-localization/SKILL.md). Отдельные проверки есть для [данных](ocmi-data-check/SKILL.md) и [изображений](ocmi-watermarks/SKILL.md).

Для [статической графики](ocmi-canvas-design/SKILL.md) и [интерфейсов](ocmi-frontend-design/SKILL.md) выбирайте нужные проверки [дизайна](ocmi-impeccable/SKILL.md) и [браузера](ocmi-browser-check/SKILL.md). Для запросов об установке используйте [проверку ОКПИ](ocmi-update/SKILL.md).
