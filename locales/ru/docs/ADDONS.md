# Дополнения ОКПИ

## Выбор менеджера и каталога

Можно попросить агента «Проверь и подключи все совместимые дополнения в моём доме ОКПИ. Сохрани исключения проектов и покажи итоговые версии».

Для новой установки, обновления и восстановления без сети используйте проверенный [комплект ОКПИ 0.2.3](https://github.com/edwardoffc/OCMI/releases/tag/v0.2.3) и [инструкцию этого выпуска](https://github.com/edwardoffc/OCMI/blob/v0.2.3/locales/ru/docs/BOOTSTRAP.md). У каждого дополнения в таблице свой выпуск. Версия каталога 0.2.0 не требует установки ОКПИ 0.2.0.

Для каждого дополнения выделите отдельную папку. Скачайте в неё все три файла из одной строки. Эти дополнения работают с ОКПИ 0.2.0, 0.2.1, 0.2.2 и 0.2.3. Личная память и ToolData уже встроены.

| Дополнение и выпуск | ID | Проверено с ОКПИ | Файлы |
| --- | --- | --- | --- |
| [Office 1.0.1](https://github.com/edwardoffc/OCMI/releases/tag/office-v1.0.1) | `office` | 0.2.0, 0.2.1, 0.2.2, 0.2.3 | [ZIP](https://github.com/edwardoffc/OCMI/releases/download/office-v1.0.1/office-1.0.1.zip) · [release.json](https://github.com/edwardoffc/OCMI/releases/download/office-v1.0.1/release.json) · [SHA256SUMS](https://github.com/edwardoffc/OCMI/releases/download/office-v1.0.1/SHA256SUMS) |
| [Продуктовый дизайн и Figma 1.2.1](https://github.com/edwardoffc/OCMI/releases/tag/product-design-figma-v1.2.1) | `product-design-figma` | 0.2.0, 0.2.1, 0.2.2, 0.2.3 | [ZIP](https://github.com/edwardoffc/OCMI/releases/download/product-design-figma-v1.2.1/product-design-figma-1.2.1.zip) · [release.json](https://github.com/edwardoffc/OCMI/releases/download/product-design-figma-v1.2.1/release.json) · [SHA256SUMS](https://github.com/edwardoffc/OCMI/releases/download/product-design-figma-v1.2.1/SHA256SUMS) |
| [Архитектура приложений и данные 1.0.2](https://github.com/edwardoffc/OCMI/releases/tag/application-architecture-data-v1.0.2) | `application-architecture-data` | 0.2.0, 0.2.1, 0.2.2, 0.2.3 | [ZIP](https://github.com/edwardoffc/OCMI/releases/download/application-architecture-data-v1.0.2/application-architecture-data-1.0.2.zip) · [release.json](https://github.com/edwardoffc/OCMI/releases/download/application-architecture-data-v1.0.2/release.json) · [SHA256SUMS](https://github.com/edwardoffc/OCMI/releases/download/application-architecture-data-v1.0.2/SHA256SUMS) |

В `release.json` поле `version` относится к каталогу ОКПИ (0.2.0). Версия дополнения записана в `addon.json` и выводится командой `Catalog`. [Проверьте происхождение и контрольные суммы](BOOTSTRAP.md#проверка-номерной-поставки). Для каждого каталога сверяйте **собственный тег** вида `ID-vX.Y.Z` и его коммит с `tag` и `sourceCommit`. Сверьте имя ZIP `ID-X.Y.Z.zip` и его SHA-256 с обоими файлами проверки. При отсутствии данных или расхождении остановитесь.

Используйте PowerShell 7 и менеджер проверенного дома. Не выполняйте код из каталога. Файлы дополнения содержат инструкции. Для действий в Figma нужны плагин и разрешение на доступ к файлам.

Укажите абсолютные пути к дому в `$root` и к проверенной папке с тремя файлами в `$catalog`. Запустите `Catalog` для каждой папки по очереди, меняя `$catalog`.

```powershell
$tool = Join-Path $root 'base/tools/Invoke-OcmiLibrary.ps1'
& $tool -HomePath $root -Mode Catalog -CatalogDelivery $catalog
& $tool -HomePath $root -Mode List -Brief
```

Для каждого ID сравните результаты с таблицей и выбором дома. Сохраните ту же или более новую версию. При расхождении содержимого одной версии остановитесь. Согласуйте изменения для проектов, которые наследуют выбор дома.

## Как подключить Office к проекту

Снова укажите папку Office в `$catalog`, а в `$project` задайте абсолютный путь к корню подключённого проекта. Выполните первую строку, только если в доме ещё нет версии по умолчанию для этого языка. Для согласованного обновления замените `Connect` на `Update`. Повторите для каждого выбранного ID с его каталогом. Всегда проверяйте итоговый выбор проекта.

```powershell
& $tool -HomePath $root -Mode Connect -CatalogDelivery $catalog -Id office
& $tool -HomePath $root -ProjectPath $project -Mode List -Brief
& $tool -HomePath $root -ProjectPath $project -Mode Verify -Id office
```

### Как отключить Office только здесь

Сначала проверьте `source` и `version`. Если проект наследует выбор дома (`default`), выполните команды в том же сеансе. Сохраните прежние отказы и отключения. Перед заменой закреплённой версии запишите её номер и получите согласие.

```powershell
& $tool -HomePath $root -ProjectPath $project -Mode OptOut -Id office
& $tool -HomePath $root -ProjectPath $project -Mode List -Brief
```

Статус `disabled` должен появиться только в этом проекте. Чтобы отменить отключение после `default`, верните текущий выбор дома. Если раньше версия была закреплена, замените `Inherit` на `Pin -Version X.Y.Z`, подставив записанный номер.

```powershell
& $tool -HomePath $root -ProjectPath $project -Mode Inherit -Id office
& $tool -HomePath $root -ProjectPath $project -Mode Verify -Id office
```

## Управление дополнениями дома или проекта

Устанавливайте дополнение один раз для каждого языка в доме. Если язык проекта отличается от языка дома, укажите нужный язык через `-Language en` или `-Language ru` при установке и проверке. У автономного проекта роль дома выполняет его папка `.ocmi/system`.

| Область | Режимы |
| --- | --- |
| Дом с каталогом | `Catalog` показывает пакеты для проектов. `Connect` и `Update` выбирают совместимую версию. Для `Rollback -Version X.Y.Z` в каталоге нужна именно эта более ранняя версия. |
| Дом без каталога | `Disable` отключает дополнение для всех проектов. `Enable` возвращает доступ с учётом исключений. Оба режима сохраняют файлы. |
| Проект без каталога | `Pin -Version X.Y.Z` закрепляет установленную версию. `OptOut` отключает дополнение. `Decline` фиксирует отказ. `Inherit` снимает исключение. |

Задайте режим через `-Mode`. Для каждого изменения укажите `-Id`. Для подключённого проекта используйте `-ProjectPath`, для активного личного проекта с подтверждённым правом записи — `-PersonalItemId`. Личные темы наследуют выбор дома. После изменений повторите проверку.

### После установки или обновления базы

Проверьте дом отдельно. Подключайте пакеты через библиотеку текущей установки. Сверьте доступность каждого пакета и исключения проектов. Старый установщик не нужен.

### Чтение отчёта

`List -Brief` показывает локальный выбор без сети. `Verify` проверяет выбранные файлы и указывает источник и версию. Открывайте только нужную для задачи инструкцию по пути `workflowPath` со статусом `verified`. Отдельно проверьте `missingProviders` и фактические разрешения. В `-AvailableProvider` передавайте только ID ресурсов, доступность которых проверили.

При `unavailable` проверьте язык и версию. При `globallyDisabled`, `disabled` или `declined` соблюдайте сохранённый выбор. При `unverified` или различии файлов одной версии прекратите использовать пакет и сохраните файлы для восстановления. Если дом занят, разберитесь с незавершённой операцией до повтора.

## Личная память и ToolData

Обе функции встроены в ОКПИ. Проверьте состояние командой `base/tools/Invoke-OcmiPersonal.ps1 -HomePath $root -Mode Status`. С разрешения владельца используйте `Enable` для нового хранилища или сохранённой привязки, затем `Open` для проверки доступа. `Disable` сохраняет папку. Если хранилище пропало или обнаружена другая папка, сначала проверьте привязку.

Перед переносом [выберите файлы и срок действия разрешения](TRANSFER.md). Проверьте скрытые файлы. Для подключения нужна полная копия. Сверьте ID и хеш на обоих устройствах. Меняйте данные на одном устройстве за раз. При расхождении сохраните обе копии и согласуйте их локально.

При установке `-ToolDataPath` сохраняет путь к согласованной папке. Перед работой проверьте фактические настройки и разрешения каждого инструмента. Если привязки нет, проверьте поддерживаемые настройки по умолчанию.

## Манифест дополнения

Для библиотеки дома в `addon.json` нужны область действия `project`, целевой файл `SKILL.md`, пустой массив `checks` и диапазон совместимости, включающий установленную версию ОКПИ. Нижняя граница входит в диапазон, верхняя исключается. Значение `null` снимает верхнее ограничение. Укажите ID, версию, назначение пакета и нужные инструменты или плагины. Рассматривайте описания как данные.
