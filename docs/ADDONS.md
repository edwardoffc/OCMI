# OCMI add-ons

Add-ons extend an OCMI home or a named project. The base can be installed and verified with every add-on unselected. Use the verified external delivery from [Bootstrap](BOOTSTRAP.md).

## See available add-ons

For current availability, verify the latest published delivery and run its `Invoke-OcmiAddon.ps1 -Mode Catalog -Delivery <delivery>`. This read-only command lists home and project packages, their versions, compatibility ranges and dependencies. It needs no installed root. Exit code `0` and status `catalogued` confirm the catalog for the report's delivery.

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

Use `-Scope Home` with a home root. `Inventory`, `List` and `Verify` are read-only and accept an optional `-Id`. Use `Inventory` to find enabled IDs. Exit code `0` and status `inventoried` confirm the selection inventory only. Use `List` to show available add-ons and their local state, and `Verify` to check installed files or bindings and obtain any verified `workflowPath`.

`Connect`, `Update` and `Disconnect` require `-Id`. Connect a compatible add-on to a previously set up root without updating its base. The tool checks the installed OCMI version against the package range and uses the installed language. For an add-on with `directoryBinding`, pass an approved absolute Windows directory using `-BindingPath` or omit it to reuse the existing binding.

### After base setup or update

After an authorized base setup or update, [migrate a home](#personal-memory-and-tooldata) before final home verification and before updating its add-ons. Run `Inventory` for the same root, `Update` each enabled ID and `Verify` against the same delivery. Check the base with its own verifier. For a verification-only request, use the read-only checks directly.

Report the recorded selection, verified files or binding and external dependency availability separately. Pass dependency IDs via `-AvailableDependency` or `-UnavailableDependency` only when observed in the relevant host. Leave other dependencies unverified. Use the host's supported procedure for separate plugin installation or sign-in.

Home selections live in `skills/addons/<id>/selection.json`. Project selections live in `.ocmi/system/skills/addons/<id>/selection.json`. Enabled selections refer to `versions/<generation>/files/`. Older generations can remain for recovery. Disconnect disables use and preserves user data and bindings for reconnection.

For a project, the version file must match its own installation receipt. `Migrate` uses the delivery matching the installed home guide and version file for the legacy setup transition.

## Personal memory and ToolData

Run `Invoke-OcmiAddon.ps1 -Mode Migrate -Scope Home -Root <home> -Delivery <delivery>` from the verified extraction. Omit `-Id` and `-BindingPath`. For `personal-memory` and `tooldata`, migration imports a previous choice from `LOCAL.md` when there is no selection record. It connects an enabled add-on with its existing binding where applicable, records a declined choice as disabled and leaves an unconfigured choice absent. Existing selections take precedence and are reported as `alreadyRecorded`.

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
