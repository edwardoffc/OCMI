# OCMI add-ons

Add-ons extend an OCMI home or a named project. The base can be installed and verified with every add-on unselected. Use the verified external delivery from [Bootstrap](BOOTSTRAP.md).

## Choose the manager and catalog

Before invoking an add-on client, check that its verified delivery documents `-CatalogDelivery`, `-Offline` and `-RollbackVersion`. Older clients can silently downgrade an installed package, including on reconnect. Stop the add-on step if only an older client is available. Always use a manager with these safeguards for writes, including a requested rollback.

Run the manager from its verified extraction and pass that delivery as `-Delivery`. By default, it supplies the catalog and package files too. For another catalog, including a historical release, verify that release separately and pass its extracted release directory as `-CatalogDelivery`. Keep `-Delivery` pointed at the manager's own delivery. For `Migrate`, use only the manager's own delivery matching the installed home.

For current availability, use the latest verified published catalog and run `Invoke-OcmiAddon.ps1 -Mode Catalog -Delivery <manager-delivery>` with `-CatalogDelivery <extracted-release-directory>` if needed. This read-only command lists packages, versions, compatibility ranges and dependencies without an installed root.

## Connect Office to a project

Office 1.0.0 is a project add-on for OCMI 0.1.7 or later. Use its separate release as the catalog. [Office 1.0.0 release](https://github.com/edwardoffc/OCMI/releases/tag/office-v1.0.0)

1. Download `office-1.0.0.zip`, `release.json` and `SHA256SUMS`. Verify the release identity and SHA-256 using [Bootstrap](BOOTSTRAP.md#verify-the-numbered-delivery). Extract the ZIP into a `source/` subfolder beside the three downloaded files.
2. Run the verified OCMI manager with its own `-Delivery`. Pass the directory containing the three Office files as `-CatalogDelivery`. Use `-Mode Catalog` to confirm that it lists `office` version `1.0.0`.
3. With `-Scope Project` and the selected project path in `-Root`, run `-Mode Connect -Id office`, then `-Mode Verify -Id office` with the same catalog. Confirm that Office is enabled and its files are verified. The project language determines which guide is installed.

## Manage a selected home or project

Resolve the exact home or project root from the request and established bindings. Use PowerShell 7 with the tool from the verified extraction.

```powershell
$tool = 'D:\verified-release\source\tools\Invoke-OcmiAddon.ps1'
$scope = @{
    Scope = 'Project'
    Root = 'D:\selected\project'
    Delivery = 'D:\verified-release'
}
& $tool @scope -Mode Inventory
```

Use `-Scope Home` with a home root. `Inventory`, `List` and `Verify` are read-only and accept an optional `-Id`. Exit `0` with `inventoried` confirms the recorded choices and catalog comparison only. It does not check installed files. Use `List` to compare the catalog with local state, and `Verify` to check installed files or bindings and obtain any verified `workflowPath`. For a local check without catalog comparison, add `-Offline` to one of these three commands and use the manager's own verified delivery without `-CatalogDelivery`.

`Connect`, `Update` and `Disconnect` require `-Id`. Connect a compatible add-on to a previously set up root without updating its base. The tool checks the installed OCMI version against the package range and uses the installed language. For an add-on with `directoryBinding`, pass an approved absolute Windows directory using `-BindingPath` or omit it to reuse the existing binding.

To install a specifically selected older package, use `Connect` or `Update` with `-RollbackVersion X.Y.Z` and a verified catalog containing that exact version. The same rule applies when reconnecting a disabled add-on. At the selected version, the manager refuses different generation bytes. It can repair missing files from the exact selected generation. Preserve prior generations for recovery and leave disabled add-ons disabled unless reconnection is authorized.

Apply [Bootstrap's write-location rules](BOOTSTRAP.md#resolve-write-locations). The manager installs package files and selection records inside the selected home or project. An external directory binding must point to an existing, approved directory separate from the selected installation and delivery. The manager records and checks the binding without writing into it. Set up tool or client data separately through a supported configuration and reuse confirmed paths.

For a personal project, supply `-HomePath` for updates, verification and add-on commands even with an explicit rollback path. Select a direct child of `00_OCMI_Sync/personal/10-projects/` with personal memory enabled.

### After base setup or update

After an authorized base setup or update, [migrate a home](#personal-memory-and-tooldata) before final home verification and before updating its add-ons. Run `Inventory` for the same root to identify enabled IDs. Use `List` to compare with the selected catalog, then `Update` the enabled IDs covered by the request and `Verify` against that catalog. Check the base with its own verifier. For a verification-only request, use the read-only checks directly.

### Read the report

`catalogStatus` is `available`, `empty`, `invalid`, `offline` or `unavailable`. An invalid or unavailable catalog returns exit code `2` and still reports local selections for the selected root. A deliberate offline read reports local status only. Exit `0` with `catalogued` confirms a rootless catalog read. `sourceCommit` identifies the manager. `catalogCommit` and `catalogSHA256` identify the catalog delivery.

The row's `comparison` describes the catalog relative to the recorded version or generation. Its values are `older`, `equal`, `newer`, `differentBytes`, `absent`, `unknown` and `notInstalled`. `compatible` applies to the catalog package and `installedCompatible` to the installed package. `files.status` reports installed file integrity independently of the catalog comparison. For an enabled package, `verified` with exit `0` confirms local checks even if the catalog is older or lacks that package. An incomplete check returns `1`. A refused write returns `2`.

Report the recorded selection, catalog status and comparison, local files or binding, and external dependency observations. `-AvailableDependency` and `-UnavailableDependency` record caller observations in the relevant host. The report labels the source as `observation` with `caller` or `none`. Check service access separately. Leave other dependencies unverified. Use the host's supported procedure for separate plugin installation or sign-in.

Home selections live in `skills/addons/<id>/selection.json`. Project selections live in `.ocmi/system/skills/addons/<id>/selection.json`. Enabled selections refer to `versions/<generation>/files/`. Older generations can remain for recovery. Disconnect disables use and preserves user data and bindings for reconnection.

For a project, the version file must match its own installation receipt. `Migrate` uses the delivery matching the installed home guide and version file for the legacy setup transition.

## Personal memory and ToolData

Run `Invoke-OcmiAddon.ps1 -Mode Migrate -Scope Home -Root <home> -Delivery <delivery>` from the verified extraction. Omit `-Id` and `-BindingPath`. Only for the first import from 0.1.5, add `-LegacyBackup <verified-originals-directory>`. After the base update the tool checks the old `VERSION.md` and `LOCAL.md` against the expected version, selected home and preserved settings. Enabled add-ons retain their bindings. An explicit refusal becomes `declined`. An undecided choice stays `notConfigured` without a selection file.

For `personal-memory` and `tooldata`, the saved `selection.json` controls automatic routing. Disconnecting personal memory preserves the owner’s ability to work directly with named files under existing permissions. Repeat migration reports it as `alreadyRecorded`. The file `skills/addons/legacy-imported.json` records completion without copying any choices. After `Disconnect`, the `disabled` selection retains its binding without probing it. If a selection is lost or damaged, stop writes and restore the verified selection. Old `LOCAL.md` fields alone cannot authorize reconnection.

Connect `personal-memory` to enable the personal route. Connect can restore a missing entry from the verified template. If an existing managed entry needs reconciliation, follow [Bootstrap](BOOTSTRAP.md#preserving-correction-of-an-existing-home) to preserve and verify the original before updating it. Disconnect leaves the entry, topics and projects in place. Connect `tooldata` with the approved path to an existing directory. Its check verifies that binding without traversing the directory. Retain the legacy fields in `LOCAL.md` for migration and recovery. Subsequent choices are recorded through the add-on tool.

## Describe an add-on

In the verified delivery, give each add-on `addons/<id>/addon.json` and a sibling `README.md` that explains its purpose, scope, dependencies and the work it supports. Use the following manifest fields. The same format applies to add-ons for skills, entries and directory bindings.

| Field | Value |
| --- | --- |
| `schemaVersion` | `1`. |
| `id` | Permanent identifier of 1–64 characters using lowercase letters, digits and hyphens. It matches the directory name. |
| `name`, `summary` | Display name and short purpose. |
| `version` | Three decimal components such as `1.2.0`, with no leading zeroes. |
| `scope` | `home` or `project`. |
| `compatibility` | Object with `minimum` and `maximumExclusive` OCMI versions. Use `null` for an open upper bound. |
| `dependencies` | Array of objects with `id` and `kind`, where `kind` is `plugin` or `tool`. |
| `files` | Array of objects with `target` and `sources`. The target is a safe path relative to the installed generation's `files/` directory. `sources.en` and `sources.ru` name exact ZIP entries below `addons/<id>/files/`. |
| `checks` | Array of supported checks. `directoryBinding` checks the recorded directory. `homePersonalEntry` checks the managed personal entry and route in a home scope. |

Use empty arrays when no dependencies, files or checks are needed. OCMI validates the manifest and implements the declared operations.
