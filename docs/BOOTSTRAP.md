# OCMI setup and migration

This is the installer procedure for plain-file OCMI on Windows. Use the current user request, verified release and exact selected destinations. The stable entry is `docs/BOOTSTRAP.md` in the product repository. For 0.2.0 follow [fresh setup](#fresh-home-for-020) after verification. For an existing installation see [migration](#migrate-from-017).

## Guide the first setup

The agent checks the release and compatibility, selects commands and verifies the result. With permitted network access, obtain tag evidence and files from the official source. Offline, offer to use an already verified kit with its saved release information or wait for connectivity. Do not ask the user to compute hashes or locate IDs. Stop before writes if evidence is missing.

1. Respect the language and choices already given. Suggest one OCMI folder at a suitable location and a sibling recovery folder. Explain the effect and confirm the write locations together. Create nothing on cancellation. If the user delegated the choice, use the authorized location. Ask only about material gaps.
2. For basic setup leave personal storage and project overview off. On explicit request enable personal storage and [compatible add-ons](ADDONS.md). Verify service access separately. Project overview needs its own permission.
   **For all compatible add-ons, check all three catalogs before and after setup.** Read `ocmi-0.1.7.zip` as a catalog only for `application-architecture-data` 1.0.1. Use the separate releases for `office` 1.0.0 and `product-design-figma` 1.1.1. Verify each ID with the home library. A verified home can have an empty library. If an ID is missing, report partial setup and explain what is needed.
3. **For an existing home**, check its recorded release and current bindings. For the same release go straight to [full verification](#verify-and-hand-off). Compare with the request and resolve only approved differences. Never replay Install, Apply or Resume to check a completed setup. After registering projects or adding packages the initial plan no longer describes the home. For unfinished work first reconcile the journal with the saved decision.
4. Default to [managed setup](#managed-operation-and-recovery) for new homes. Save recovery details in an approved location. End with the folder to open next, where files stay and who can access them. Explain how to change a setting and request reversal. Keep technical evidence in the report.

## Verify the numbered delivery

Use the official [OCMI repository](https://github.com/edwardoffc/OCMI) and [published releases](https://github.com/edwardoffc/OCMI/releases). For setup, adoption or an update, select the latest published numbered non-draft, non-prerelease **plain-file** delivery unless the task already specifies a numbered release. For verification, use the release being checked. Use only published releases for installation and verification. If the required release cannot be verified, stop before destination writes. An explicitly requested source preview remains a preview. Publish a correction as a new numbered delivery and preserve old tags and assets.

Read the selected release's bootstrap and external `release.json` and `SHA256SUMS` assets. `release.json` contains `product` (exactly `OCMI`), `version`, `sourceCommit` (the release commit in the OCMI repository), `archive` (ZIP filename), and `sha256` (that ZIP's SHA-256). Metadata stays outside the ZIP whose hash it describes. Pin the `v<version>` tag and asset URLs. Verify tag resolution to sourceCommit, product/version/archive consistency, and actual downloaded ZIP SHA-256 against both metadata and SHA256SUMS before copying. Missing or conflicting evidence stops installation. A checksum establishes byte identity, not independent trust.

Create a uniquely named temporary directory for this operation under the current Windows user's temp directory. Before use, check the resolved absolute local paths for redirects and confirm that staging does not overlap any selected installation, backup or evidence directory. Keep the downloaded ZIP, `release.json` and `SHA256SUMS` at the staging root. After verification, extract safe relative paths under its `source/` directory. Expect the packaged verifier `tools/Test-OcmiInstallation.ps1`. Reject traversal, unexpected executables and links escaping staging.

An existing external directory explicitly selected for offline use can supply the same release. Require the original ZIP, metadata and checksums, retained evidence linking the official tag to the source commit, and a fresh identity and byte check. Leave the offline directory intact and stage any extraction under the operation-owned temporary directory.

Retain needed originals, recovery backups and journals, verification reports and the pinned tag, asset URLs, version, source commit and ZIP SHA-256 outside temporary staging. Record the release identity and applicable recovery location in the local records. Record an offline delivery path in private device notes only if it is an explicitly chosen durable location. To resume, download the same pinned release again or use an existing verified recovery copy of that release. Check the same commit and ZIP SHA-256 and continue with the same target and backup. If that release cannot be verified, pause the operation.

After the checks, preserve the needed evidence and confirm no pending step uses the staging directory. Before recursive cleanup, resolve the exact owned staging path again and verify that it is still within the intended temp parent, outside the selected roots, and free of path redirections. Remove only that directory. Preserve it and record a cleanup HOLD if ownership, path safety or ongoing use is uncertain.

## Fresh home for 0.2.0

Use only the verified numbered delivery above. Confirm PowerShell 7 and the user's absolute local destinations before writing. Use a new or empty folder for the home. Preserve any old home and its entry. Use the extracted tools from the verified ZIP. Set `$delivery` to the staging folder containing the ZIP and metadata, `$root` to the selected home and `$language` to `en` or `ru`.

```powershell
$installer = Join-Path $delivery 'source/tools/Invoke-OcmiBase.ps1'
$settings = @{ Delivery = $delivery; HomePath = $root; Language = $language }
```

For personal storage add `Personal = $true` to the settings before preview. This selects `OCMI Sync` inside the home. To select an empty external folder also set `StorePath`. Set `ToolDataPath` or `BackupRoot` only for approved separate paths. Neither is created by setup. With no ToolData binding, verify the tool's normal paths before use. Keep the same arguments for a repeat or verification.

Require `status` equal to `verified` before opening the new AGENTS.md. The [manifest](../base-components.json) selects the localized entry, base and optional personal files. Device bindings stay in `config/machine.json`. Use the [resolver](../tools/Resolve-OcmiBase.ps1) with `-HomePath` and optionally a registered `-ProjectPath` to locate the base. Project-only lookup stays local. Lookup does not check the complete installation.

Only for a deliberately unjournaled setup use `& $installer -Mode Install @settings` once and then verify. Plain `Install` has no journal. If interrupted, preserve the stage and partial destinations for inspection. Do not repeat setup over them. For recovery support follow the managed procedure below without running Install. Both procedures cover a new base, empty library and optional new personal storage. Neither migrates an older home.

### Managed operation and recovery

Close other writers. Use the verified installer and `$settings` above. Choose a separate, private local recovery directory in `$recovery` or use an approved `BackupRoot` in the settings and omit `-RecoveryPath`. Keep this location fixed for the home. For a language change on a verified 0.2.0 home with the same release, no personal store and no connected projects, set `FromLanguage` to the current language and `Language` to the new one. The coordinator's working state stays in place.

```powershell
$op = $settings.Clone()
$op.RecoveryPath = $recovery
$view = & $installer -Mode Preview @op | ConvertFrom-Json
$view.space
$view.plan.rows | Select-Object area, path, restore
```

Review roots, rights, versions, planned changes and capacity in the local preview. Keep its operation ID, plan hash, arguments and release identity independently of the journal. Preview creates no files. After approval, run only the selected action.

```powershell
$pin = @{ OperationId = $view.operationId; PlanHash = $view.planHash }
& $installer -Mode Apply @op @pin
```

Keep the home and store closed until verification. After an interruption use `Resume` in place of `Apply` with the saved values, original ZIP and same Windows account on this device. Use `Rollback` to reverse the operation. Repeat that mode if reversal stops. Never reconstruct approval from the journal. If a check fails, retain the evidence and resolve the cause first. Leave unexpected files and deletions for review. For later edits, check the saved copy and get permission before adding the reported `-ApproveLateHash` to rollback. Retain held copies for the owner.

With cleanup permission, use `Retire` on the verified replacement to release the previous point. If you reversed the replacement, `Retire` on that reversed operation releases the cancelled point and keeps its predecessor. A second point blocks a third. Do not remove journal files, original bytes or the pending marker by hand.

## Resolve write locations

Use absolute local paths approved for this task. Keep delivery, recovery, home and external projects separate. Ask before changing tool or cache locations, client settings, external services or access rights. Get separate explicit permission before desktop control or shared input. A local check cannot establish service access or synchronization.

## Verify and hand off

Use PowerShell 7 and the tool from the verified delivery. Set `$settings` as in fresh setup with the actual language and current bindings, including personal storage when enabled. Leave out operation parameters. Check after setup, migration or a registration change.

```powershell
$check = Join-Path $delivery 'source/tools/Test-OcmiInstallation.ps1'
$result = & $check @settings -Full | ConvertFrom-Json
$result.failures
if ($result.status -cne 'verified') { throw 'Check installation' }
```

Save the report privately. Inspect `components` for base, library, package generations, registered projects and any enabled personal store. For `incomplete`, review each failing ID and reason. For `unverified`, check the selected release, paths, access, pending operation and competing writers. Preserve unexpected files. Resolve the cause before retrying. Check the actual queue, STOP and next action separately before resuming work.

After verification open the home's `AGENTS.md`. To register an **existing connected** project, confirm its absolute path and `projectId` in `.ocmi/project.json`. Run `base/tools/Invoke-OcmiRegistry.ps1 -Mode Register -HomePath $root -ProjectPath $project -ProjectId $id` from the home. Supply `-QueuePath` for the agreed shared PLAN only. Add `-Overview` only with permission. For a move use `Rebind` with the same ID and `-PreviousPath`. Stop on a duplicate identity. Registration does not initialize a project.

### Connect a work folder

Confirm a single path first. Ask which folder to use if two share the same name. Preserve local rules and the queue. For AGENTS.md or .ocmi without a matching binding, stop for review and leave the files intact. For an existing ordinary folder without those entries set `$project` to its path and use the verified delivery and home tools.

```powershell
$init = Join-Path $delivery 'source/tools/Initialize-OcmiProject.ps1'
$newProject = & $init -Delivery $delivery -Language $language -HomePath $root -ProjectPath $project | ConvertFrom-Json
if ($newProject.status -ne 'registrationRequired') { throw 'Check project' }
& "$root/base/tools/Invoke-OcmiRegistry.ps1" -Mode Register -HomePath $root -ProjectPath $project -ProjectId $newProject.projectId
& "$root/base/tools/Resolve-OcmiBase.ps1" -HomePath $root -ProjectPath $project -CheckContinuation
```

Verify the home again. If registration stopped, check the project and its binding and finish only the missing step. Keep the existing ID on repeat requests. To disable Office here only use OptOut with this project path. To restore the home default use Inherit. See [add-on controls](ADDONS.md).

## Migrate from 0.1.7

For setup or repair **on 0.1.7**, use the [0.1.7 instructions](https://github.com/edwardoffc/OCMI/blob/v0.1.7/docs/BOOTSTRAP.md) from that verified release. For migration to 0.2.0, close all writers and verify both deliveries separately. Set `$legacy` to the staged 0.1.7 folder including its extracted `source/`, `$delivery` to the staged 0.2.0 folder, `$root` to the old home, `$projects` to an ordered list of selected external project paths (pilot first, at least one), and `$recovery` to a separate private local directory.

`Prepare` writes a proposed result in recovery that may contain personal material. It leaves the originals in place. Before this step add any additional verified catalog directories to `$move.CatalogDelivery` and recorded refusals to `$move.Declined` (for example `2:figma` for project three).

```powershell
$migrate = Join-Path $delivery 'source/tools/Invoke-OcmiMigration.ps1'
$move = @{
    HomePath = $root
    ProjectPath = $projects
    Delivery = $delivery
    LegacyDelivery = $legacy
    RecoveryPath = $recovery
    OperationId = [guid]::NewGuid().ToString()
}
```

After checking the arguments, prepare and read the plan.

```powershell
$prepared = & $migrate -Mode Prepare @move | ConvertFrom-Json
$review = & $migrate -Mode Preview @move | ConvertFrom-Json
$review.space
$review.plan | ConvertTo-Json -Depth 24
```

Review paths, hashes, permissions, capacity, retained items and package access changes per project. Check local skills, project rules, shared queues and active consumers. Resolve conflicts before applying. Preserve disabled stores. Save the exact arguments and preview hash separately from the journal. After approval run `& $migrate -Mode Apply @move -PlanHash $review.planHash -StopAfter project0`. Expect a deliberate interruption after the pilot. Check it against the plan. Keep the roots closed.

To continue use `Resume` with the saved arguments and approved hash, omitting the stop option. To reverse use `Rollback` with the same inputs. Reuse the operation ID. Preserve later edits separately and agree on what to restore. Never substitute unverified originals. After `verified` run the installation check above. After `reversed` repeat the original home, project and add-on checks with 0.1.7. Check links, decisions and continuation. Keep the plan, journal and originals until checks pass and the owner authorizes cleanup.
