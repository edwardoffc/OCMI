# Office 1.0.0

Office is an optional project add-on for OCMI 0.1.7 or later. Use it to revise a Word report, check a forecast in Excel, update a PowerPoint chart or prepare a PDF. It also covers Google Docs, Sheets and Slides. Open `SKILL.md` and `references/examples.md` under `files/en/` in the catalog or `files/` in the selected generation.

For new files, Office offers two or three styles if you have not specified one. It recommends one for your task and waits for your choice. You can also ask it to decide. Edits and exports keep the existing design unless you request a change.

The package supplies guidance. It has no required plugin. Use an available file tool or an authorized service for the requested format. Checking native behavior requires access to the target editor. Connecting Office grants no account access.

For a separate catalog, use the verified OCMI manager with its own `-Delivery` and pass the verified Office extraction as `-CatalogDelivery`. Look for `office` in `Catalog`. With `-Scope Project` and the selected project path in `-Root`, use `-Mode Connect -Id office` and then `-Mode Verify -Id office` with that catalog. The project language selects the guide. Check for an enabled, compatible selection and verified files. Use `-Mode Disconnect -Id office` to stop automatic use and keep project files. Follow the manager's add-on guide for full commands and recovery.

## Office для проекта

Office — дополнение для проектов OCMI начиная с версии 0.1.7. С ним можно исправить отчёт Word, проверить прогноз в Excel, обновить диаграмму PowerPoint или подготовить PDF. Есть инструкции для Google Документов, Таблиц и Презентаций. Откройте руководство `SKILL.md` и примеры `references/examples.md` в папке `files/ru/` каталога или `files/` выбранной версии.

Если вы не указали стиль нового файла, агент предложит два или три варианта, объяснит, какой лучше подходит для вашей задачи, и дождётся выбора. Можно поручить выбор самому агенту. При правке и экспорте оформление сохранится, если вы не попросите его изменить.

В комплект входят инструкции. Обязательных плагинов нет. Для работы с файлом нужен подходящий инструмент или разрешённый доступ к сервису. Для проверки функций редактора потребуется сам редактор. Подключение Office не даёт доступа к аккаунтам.

Для отдельного каталога используйте проверенный менеджер OCMI с его собственной поставкой в `-Delivery`. В `-CatalogDelivery` укажите каталог распакованной и проверенной поставки Office. Найдите `office` в выводе `Catalog`. Укажите `-Scope Project` и путь проекта в `-Root`. Выполните `-Mode Connect -Id office`, затем `-Mode Verify -Id office` с тем же каталогом. Язык проекта определяет язык руководства. Убедитесь, что дополнение включено, совместимо и прошло проверку файлов. Команда `-Mode Disconnect -Id office` отключает автоматическое применение и сохраняет файлы проекта. Полные команды и порядок восстановления приведены в руководстве менеджера по дополнениям.
