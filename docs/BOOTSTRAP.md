# OCMI setup and migration

This guide covers plain-file OCMI on Windows. Use the current user request, verified release and exact selected destinations. The stable entry is `docs/BOOTSTRAP.md` in the product repository. Verify the 0.2.3 delivery, then choose [a new home](#fresh-home-for-023) or [an update from 0.2.0, 0.2.1 or 0.2.2](#update-from-020-021-or-022).

## Guide the first setup

The agent checks the release and compatibility, selects commands and verifies the result. With permitted network access, obtain tag evidence and files from the official source. Offline, offer to use an already verified kit with its saved release information or wait for connectivity. Do not ask the user to compute hashes or locate IDs. Stop before writes if evidence is missing.

1. Respect the language and choices already given. Suggest one OCMI folder at a suitable location and a sibling recovery folder. Explain the effect and confirm the write locations together. Create nothing on cancellation. If the user delegated the choice, use the authorized location. Ask only about material gaps.
2. For basic setup leave personal storage and project overview off. On explicit request enable personal storage and [compatible add-ons](ADDONS.md). Verify service access separately. Project overview needs its own permission.
   **For all compatible add-ons, check all three catalogs before and after setup.** Use the separate releases for `application-architecture-data` 1.0.2, `office` 1.0.1 and `product-design-figma` 1.2.1. Verify each ID with the home library. A verified home can have an empty library. If an ID is missing, report partial setup and explain what is needed.
3. **For an existing home**, check its recorded release and current bindings. For 0.2.0, 0.2.1 or 0.2.2 use the [0.2.3 updater](#update-from-020-021-or-022) to check compatibility. For an installed 0.2.3 go straight to [full verification](#verify-and-hand-off). Compare with the request and resolve only approved differences. Never replay Install, Apply or Resume to check a completed setup. After registering projects or adding packages the initial plan no longer describes the home. For unfinished work first reconcile the journal with the saved decision.
4. Default to [managed setup](#managed-operation-and-recovery) for new homes. Save recovery details in an approved location. End with the folder to open next, where files stay and who can access them. Explain how to change a setting and request reversal. Keep technical evidence in the report.

## Verify the numbered delivery

For new installations, updates and offline recovery, use the verified [OCMI 0.2.3 kit](https://github.com/edwardoffc/OCMI/releases/tag/v0.2.3) and [its setup guide](https://github.com/edwardoffc/OCMI/blob/v0.2.3/docs/BOOTSTRAP.md).

Only if you specifically need 0.2.0, use [release tag 0.2.0](https://github.com/edwardoffc/OCMI/releases/tag/0.2.0), [ocmi-windows-0.2.0.zip](https://github.com/edwardoffc/OCMI/releases/download/0.2.0/ocmi-windows-0.2.0.zip) and the [0.2.0 guide](https://github.com/edwardoffc/OCMI/blob/0.2.0/docs/BOOTSTRAP.md). This archive supersedes the original and the earlier correction. Updating to 0.2.3 requires no 0.2.0 download.

Use the official [OCMI repository](https://github.com/edwardoffc/OCMI) and [published releases](https://github.com/edwardoffc/OCMI/releases). For these procedures select the published **plain-file** release 0.2.3 by version, even if another release has a newer publication date. Exclude drafts, prereleases and add-on catalogs. If the request specifies a different version, use its own guide. If it cannot be verified, stop before destination writes. An explicitly requested source preview remains a preview.

Read the selected release's bootstrap and external `release.json` and `SHA256SUMS` assets. `release.json` contains `product` (exactly `OCMI`), `version`, `tag`, `sourceCommit` (the release commit in the OCMI repository), `archive` (ZIP filename), and `sha256` (that ZIP's SHA-256). Metadata stays outside the ZIP whose hash it describes. Pin the `v0.2.3` tag and asset URLs. Verify tag resolution to sourceCommit, product/version/archive consistency, and actual downloaded ZIP SHA-256 against both metadata and SHA256SUMS before copying. Missing or conflicting evidence stops installation. A checksum confirms byte identity. Verify the source independently.

Create a uniquely named temporary directory for this operation under the current Windows user's temp directory. Before use, check the resolved absolute local paths for redirects and confirm that staging does not overlap any selected installation, backup or evidence directory. Keep the downloaded ZIP, `release.json` and `SHA256SUMS` at the staging root. After verification, extract safe relative paths under its `source/` directory. Expect the packaged verifier `tools/Test-OcmiInstallation.ps1`. Reject traversal, unexpected executables and links escaping staging.

An existing external directory explicitly selected for offline use can supply the same release. Require the original ZIP, metadata and checksums, retained evidence linking the official tag to the source commit, and a fresh identity and byte check. Leave the offline directory intact and stage any extraction under the operation-owned temporary directory.

Retain needed originals, recovery backups and journals, verification reports and the pinned tag, asset URLs, version, source commit and ZIP SHA-256 outside temporary staging. Record the release identity and applicable recovery location in the local records. Record an offline delivery path in private device notes only if it is an explicitly chosen durable location. To resume, download the same pinned release again or use an existing verified recovery copy of that release. Check the same commit and ZIP SHA-256 and continue with the same target and backup. If that release cannot be verified, pause the operation.

After the checks, preserve the needed evidence and confirm no pending step uses the staging directory. Before recursive cleanup, resolve the exact owned staging path again and verify that it is still within the intended temp parent, outside the selected roots, and free of path redirections. Remove only that directory. Preserve it and record a cleanup HOLD if ownership, path safety or ongoing use is uncertain.

Require `version` equal to `0.2.3`, `tag` equal to `v0.2.3` and `archive` equal to `ocmi-0.2.3.zip`. Catalogs use [separate tags](ADDONS.md).

## Update from 0.2.0, 0.2.1 or 0.2.2

Check the project binding with `Resolve-OcmiBase.ps1`. Supply `-ProjectPath` and `-HomePath` for a connected project, or just `-ProjectPath` for an autonomous one. Confirm matching `release.version` in the project and home records. On missing or conflicting records or a failed check, report the version as unconfirmed.

Check `versionWarnings` in the preview and after updating. Report project, file, line, stated and expected versions. Suggest removing the stale claim in the local part of `AGENTS.md`. Leave edits to the owner or obtain separate approval.

Use only the verified 0.2.3 installer. It checks 0.2.2, 0.2.1 and all supported 0.2.0 installations directly against its compatibility records. It needs the installed files and their original records. Keep them unchanged. You need no earlier download or intermediate installation. Stop on unknown or mixed identities, changed managed files or an unfinished operation.

Close other writers and pause synchronization. Work locally without cloud services. In PowerShell 7 set `$Delivery` to the verified staging folder and `$root` to the existing home. For connected projects use their registered home. For an autonomous project select its `.ocmi\system` as the home. Choose one unused private recovery path in `$recovery` on the same disk, beside the home or autonomous project, outside the home, projects, store and delivery.

```powershell
$updater = Join-Path $Delivery 'source/tools/Invoke-OcmiUpdate.ps1'
$update = @{ Delivery = $Delivery; HomePath = $root; RecoveryPath = $recovery }
$view = & $updater @update -Mode Preview | ConvertFrom-Json
$view.versionWarnings
if ($view.status -cne 'preview' -or !$view.planHash) { throw 'Check update preview' }
$view
```

Review the source, target, affected projects, local rules, add-on choices, ToolData, store and recovery path. Format 2 stays in place. For format 1 review the separate conversion in the preview. It can copy private and hidden files. Keep the original and require a verified copy before switching. Check identities, revisions, permissions, files and links. Confirm format 2 support on each device before sharing.

After approval, protect the exact arguments, approved plan hash and release evidence separately from the recovery files. Keep the verified 0.2.3 kit available offline. Apply once.

```powershell
$approved = $view.planHash
& $updater @update -Mode Apply -PlanHash $approved
```

### Offline update recovery

Keep the single recovery set intact. On the same device, recheck the saved 0.2.3 kit and restore the variables above from the approved record. Use the same paths and set `$approved` to the independently saved hash. Choose only the required action.

- To finish an interrupted update, run `& $updater @update -Mode Resume -PlanHash $approved`.
- To return to the prior installation after interruption or completion, run `& $updater @update -Mode Rollback -PlanHash $approved`.

Require `verified` after Apply or Resume, then run [full verification](#verify-and-hand-off). Require `reversed` after rollback and check the restored identities, files and project continuation against the original record. Later changes can block recovery. Stop and preserve them for review. Never overwrite them, infer approval from the journal or use the fresh installation commands to repair an update.

## Fresh home for 0.2.3

Use only the verified numbered delivery above. Confirm PowerShell 7 and the user's absolute local destinations before writing. Use a new or empty folder for the home. Preserve any old home and its entry. Use the extracted tools from the verified ZIP. Set `$delivery` to the staging folder containing the ZIP and metadata, `$root` to the selected home and `$language` to `en` or `ru`.

```powershell
$installer = Join-Path $delivery 'source/tools/Invoke-OcmiBase.ps1'
$settings = @{ Delivery = $delivery; HomePath = $root; Language = $language }
```

For personal storage add `Personal = $true` to the settings before preview. This selects `00_OCMI Sync` inside the home. To select an empty external folder also set `StorePath`. Set `ToolDataPath` or `BackupRoot` only for approved separate paths. Neither is created by setup. With no ToolData binding, verify the tool's normal paths before use. Keep the same arguments for a repeat or verification.

Require `status` equal to `verified` before opening the new AGENTS.md. The [manifest](../base-components.json) selects the localized entry, base and optional personal files. Device bindings stay in `config/machine.json`. Use the [resolver](../tools/Resolve-OcmiBase.ps1) with `-HomePath` and optionally a registered `-ProjectPath` to locate the base. Project-only lookup stays local. Lookup does not check the complete installation.

Only for a deliberately unjournaled setup use `& $installer -Mode Install @settings` once and then verify. Plain `Install` has no journal. If interrupted, preserve the stage and partial destinations for inspection. Do not repeat setup over them. For recovery support follow the managed procedure below without running Install. Both procedures cover a new base, empty library and optional new personal storage. Neither migrates an older home.

### Managed operation and recovery

Close other writers. Use the verified installer and `$settings` above. Choose a separate, private local recovery directory in `$recovery` or use an approved `BackupRoot` in the settings and omit `-RecoveryPath`. Keep this location fixed for the home. For a language change on a verified 0.2.3 home with the same release, no personal store and no connected projects, set `FromLanguage` to the current language and `Language` to the new one. The coordinator's working state stays in place.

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

After verification read the one-time `indexing` result from initialization. For `map-existing-once`, confirm accessible paths and local exclusions, then use `Start` in the [project index guide](agent-memory.md#project-index). Read the key originals and give the owner the `offer` once. Recommend a full pass for many interdependent areas or gradual work for a small, changing project. For `grow` and on later visits, extend coverage through the work. The offer is optional and does not authorize storage or extra access.

## Separate copy of a format 1 personal folder

Use this procedure only for a separately requested copy into an unbound home. For a bound store use [the update procedure](#update-from-020-021-or-022). Keep the original home intact. Confirm that both devices support format 2 before sharing a converted folder.

Close files and pause external syncing. Set `$root` to a separate home verified with this build with no personal folder binding. Set `$source` to the original `OCMI Sync` folder. The default destination `00_OCMI Sync` next to `base` must be absent. Keep any existing folder. To choose a separate path set `Destination` before preview.

```powershell
$convert = Join-Path $root 'base/tools/Invoke-OcmiConvertStore.ps1'
$copy = @{ HomePath = $root; SourcePath = $source }
$review = & $convert @copy -Mode Preview | ConvertFrom-Json
$review
```

Verify the ID, revision, section changes and destination. This copies every file, including secrets and hidden documents. Use private local storage outside cloud folders. Only after owner approval make the copy and check the result.

```powershell
$result = & $convert @copy -Mode Convert -Reviewed -ApprovedHash $review.hash | ConvertFrom-Json
$handoff = Join-Path $root 'base/tools/Invoke-OcmiHandoff.ps1'
$attach = @{ HomePath = $root; StorePath = $result.destination; StoreId = $result.storeId }
$check = & $handoff @attach -Mode Preview | ConvertFrom-Json
if ($check.hash -cne $result.snapshot) { throw 'Changed copy' }
```

Check your files, permissions, projects and links. IDs and revisions survive conversion. Document text stays intact, so links between renamed sections may need repair. If interrupted, keep the source and unfinished copy for inspection. Before attachment you can return to the old home directly. After attachment preserve later edits separately first.

After review and separate approval to attach, run `& $handoff @attach -Mode Attach -Reviewed -ApprovedHash $check.hash`. Open the personal folder and verify continuation. For a second device follow the [transfer guide](TRANSFER.md).
