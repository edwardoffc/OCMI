# Agent bootstrap and preserving adoption

This is the installer procedure for plain-file OCMI on Windows. Use the current user request, verified release and exact selected destinations. The stable entry is `docs/BOOTSTRAP.md` in the product repository. Installed guidance belongs in `instructions/`.

## Verify the numbered delivery

Use the official [OCMI repository](https://github.com/edwardoffc/OCMI) and [published releases](https://github.com/edwardoffc/OCMI/releases). For setup, adoption or an update, select the latest published numbered non-draft, non-prerelease **plain-file** delivery unless the task already specifies a numbered release. For verification, use the release being checked. Use only published releases for installation and verification. If the required release cannot be verified, stop before destination writes. An explicitly requested source preview remains a preview. Publish a correction as a new numbered delivery and preserve old tags and assets.

Read the selected release's bootstrap and external `release.json` and `SHA256SUMS` assets. `release.json` contains `product` (exactly `OCMI`), `version`, `sourceCommit` (the clean PRODUCT repository commit, never the private development commit), `archive` (ZIP filename), and `sha256` (that ZIP's SHA-256). Metadata stays outside the ZIP whose hash it describes. Pin tag and asset URLs; verify tag resolution to sourceCommit, product/version/archive consistency, and actual downloaded ZIP SHA-256 against both metadata and SHA256SUMS before copying. Missing or conflicting evidence stops installation. A checksum establishes byte identity, not independent trust.

Create a uniquely named temporary directory for this operation under the current Windows user's temp directory. Before use, check the resolved absolute local paths for redirects and confirm that staging does not overlap any selected installation, backup or evidence directory. Keep the downloaded ZIP, `release.json` and `SHA256SUMS` at the staging root. After verification, extract safe relative paths under its `source/` directory. Expect the packaged verifier `tools/Test-OcmiHome.ps1`. Reject traversal, unexpected executables and links escaping staging.

An existing external directory explicitly selected for offline use can supply the same release. Require the original ZIP, metadata and checksums, retained evidence linking the official tag to the source commit, and a fresh identity and byte check. Leave the offline directory intact and stage any extraction under the operation-owned temporary directory.

Retain needed originals, recovery backups and journals, verification reports and the pinned tag, asset URLs, version, source commit and ZIP SHA-256 outside temporary staging. Record the release identity and applicable recovery location in the local records. Record an offline delivery path in `LOCAL.md` only if it is an explicitly chosen durable location. To resume, download the same pinned release again or use an existing verified recovery copy of that release. Check the same commit and ZIP SHA-256 and continue with the same target and backup. If that release cannot be verified, pause the operation.

After the checks, preserve the needed evidence and confirm no pending step uses the staging directory. Before recursive cleanup, resolve the exact owned staging path again and verify that it is still within the intended temp parent, outside the selected roots, and free of path redirections. Remove only that directory. Preserve it and record a cleanup HOLD if ownership, path safety or ongoing use is uncertain.

## Check PowerShell 7 before writing

Home setup and updates require PowerShell 7 to run add-on migration, even if no add-ons were selected. Run this check before creating, copying, editing, renaming or removing anything in the selected home. Project setup and updates and the add-on commands also use PowerShell 7. A standalone read-only home verification can go directly to [Verify and hand off](#verify-and-hand-off).

```powershell
$pwsh = Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue |
  Select-Object -First 1
if (-not $pwsh) { throw 'PowerShell 7 (pwsh.exe) was not found.' }
$ready = & $pwsh.Source -NoProfile -NonInteractive -Command 'if ($PSVersionTable.PSVersion.Major -ge 7) { Write-Output Ready }'
if ($LASTEXITCODE -ne 0 -or [string]$ready -cne 'Ready') {
  throw 'PowerShell 7 (pwsh.exe) could not be started.'
}
```

If the check fails, stop before destination writes and report the missing or unusable prerequisite. Use the checked PowerShell 7 executable to run the verified project and add-on scripts.

For an OCMI update, open `skills/ocmi-update/SKILL.md` (English) or `locales/ru/skills/ocmi-update/SKILL.md` (Russian) in this verified delivery. This also starts the update when the installed OCMI predates the skill.

## Resolve write locations

Keep project work in the selected root and follow its layout. Keep home files within the layout below. Use a directory owned by the operation under the current user's Windows temporary directory for staging and disposable work. Reuse established tool and client data locations, including approved ToolData paths where supported. Ask before writing to any other persistent location. Use an owner's explicit destination for the operation they named and save a new default only if they request one. Avoid drive roots and new top-level folders as fallback locations.

For update rollback, use the first applicable location in this order.

1. The exact directory the owner selected for this operation, passed as `-BackupPath`.
2. The approved `backupRoot` in the optional `ocmi-placement` block in the selected home's `LOCAL.md`. Use `schemaVersion` `1` and the absolute path of an existing Windows directory or `null` for `backupRoot`.
3. `OCMI_Backups` under the existing, enabled ToolData binding.

Before updating an existing home, run `tools/Resolve-OcmiPlacement.ps1` from the verified extraction with `-HomePath`, `-Delivery` and a new `-OperationId`. Include `-ProjectPath` for a project and `-BackupPath` for a one-time override. Check the language, `personal`, `toolData`, `migrationPending`, backup source and path in the read-only JSON result. Omit the operation ID to inspect the configured root. For a new empty home, fill in the `LOCAL.md` template first and check the choices with the same tool.

A new operation needs an unused directory. An explicit path needs an existing parent. Under a backup root the tool builds `home/<operation>` or `projects/<name>-<hash>/<operation>`. The hash of the absolute path separates projects with the same name. Save the exact path. To resume an interrupted project update, pass it to the updater as `-BackupPath`. Only the updater can reuse a directory after checking its journal and originals.

The resolver checks the selected boundaries and redirects. If it reports `needsBackupLocation`, ask only for the missing destination before changes that require a backup. For `unverified`, resolve the reported conflict before writing. For an existing home update, use the verified `backupPath` to save originals before modifying the home. Full project backups follow the [manual backup and restore workflow](COORDINATOR.md#manual-backup-and-restore).

## Select home, language and exact copies

Use the user's exact absolute home and English or Russian selection; ask only if missing. Inspect that destination including hidden files and link/reparse targets, without scanning neighboring stores. For a nonempty home, classify exact paths as preserve/migrate/remove and show proposed changes and real conflicts. Current authorization for that selected home permits routine nonconflicting writes and verified owned cleanup; it is not permission for new tool/profile placement or unrelated scopes. Resolve material conflicts under applicable authority.

Use `home-components.json` and `quality-components.json` from the verified external release. Select each row's `sources.en` or `sources.ru` for its `target`. Apply rows marked `base`. Apply the `personal` row only when the placement report shows `personal` as `enabled`. For a 0.1.5 upgrade, verify the previous version and save byte-verified originals of `VERSION.md` and `LOCAL.md` together in the rollback directory before replacement for the [first import](ADDONS.md#personal-memory-and-tooldata). Resolve missing or damaged choices before writing. The layout also shows the optional topic and project templates.

```text
{home}/
  AGENTS.md                 selected templates/home/AGENTS.md
  LOCAL.md                  selected templates/home/LOCAL.md, filled locally
  README.md                 selected human README (README.ru.md for Russian)
  VERSION.md                delivery VERSION.md
  LICENSE                   delivery LICENSE, exact bytes
  instructions/             selected docs/{BOOTSTRAP,COORDINATOR,ADDONS,agent-memory}.md
  skills/                   shared catalog, selected-language skills and bundled scripts
  00_OCMI_Sync/
    AGENTS.md                selected templates/sync/AGENTS.md
    coordinator/AGENTS.md    selected templates/coordinator/AGENTS.md
    coordinator/STATE.md     selected templates/coordinator/STATE.md, filled
    personal/               when personal is enabled, preserve any existing store
      AGENTS.md             selected templates/personal-root/AGENTS.md
      {topic}/              only when a topic is requested
        AGENTS.md           selected templates/personal/AGENTS.md
        FACTS.md            selected templates/personal/FACTS.md
        CONTINUATION.md     selected templates/personal/CONTINUATION.md
      10-projects/{project}/  managed project installation when requested
```

Install the shared entry in every home. In `LOCAL.md`, fill one `ocmi-home-config` block with the selected language and exact home path. For a fresh setup use the template's legacy defaults. On upgrade preserve the existing `personal`, `toolData` and `toolDataPath` values as migration input and for recovery with the previous release. Preserve any existing `ocmi-placement` block with its machine-specific choice. Manage subsequent add-on choices through [Add-ons](ADDONS.md). Keep the human notes.

Only the three listed root directories are allowed in the finished active home. No `source/`, `system/`, `local/`, `legacy/` or extra `machine/` tree belongs there. Do not copy templates, release assets, backups, logs, caches or private history into the home. Copy LICENSE so skill links to `../../LICENSE` resolve. Adapt installed README reference links to `instructions/`; remove source-template links and the other-language README link when its target is not installed. Retain the stable public bootstrap URL. Source README files keep distribution links.

The exact root file allowlist is `AGENTS.md`, `LOCAL.md`, `README.md`, `VERSION.md`, `LICENSE`; any additional metadata needs a specific reviewed justification. Classify legacy root `.ocmi-home.json`, `SHA256SUMS`, `.gitignore`, `README.ru.md` and other obsolete metadata; preserve necessary originals outside home, then retire verified owned old copies after dependency/recovery checks. An unknown root file is preserved and causes cleanup HOLD until ownership and disposition are resolved.

Fill LOCAL and coordinator STATE with actual facts, explicit none/unknown where appropriate, delivery identity, selected language, checks/limits and external recovery location. Coordinator memory remains portable; root LOCAL owns machine paths, optional tool/data/cache placements and client facts. No cloud or client configuration is implied. Shared and project skill directories are optional source libraries, not automatic discovery or a copy of installed plugins.

After an authorized home setup or update, complete the [add-on procedure](ADDONS.md#after-base-setup-or-update) with the same verified task staging. Start with migration before home verification or enabled add-on updates. For standalone add-on discovery, stage the verified release for that operation. For a verification-only request, run the read-only checks directly.

### Record the active home release

Keep one `ocmi-home-release` block in `LOCAL.md` using the selected home template. Use schema version 1. Copy `version`, the 40-digit product commit `sourceCommit` and the 64-digit ZIP digest `sha256` from verified `release.json`. Set `tag` to the independently checked tag `v<version>`. The verifier compares against that naming convention offline. The repository check above proves which commit the tag names.

During an authorized update, verify the external original of `LOCAL.md` first. Replace only the previous block or the single old “Active release” line with the filled block. A matching four-value line in template order gives `migrationPending` until converted. Keep other notes, setup, choices and placement intact. Compare all surrounding bytes with the original. If the record is missing or incomplete, use the selected verified delivery to restore the managed files before recording its identity. Never infer an earlier build from the version. Reconcile competing records against saved evidence before replacing them. Keep unresolved originals and report the conflict.

Run the home check again. Read `home-release` separately from `local-setup` and file results. `stale` names the differing fields. `unverified` means the recorded identity could not be established. Verification alone never edits the home.

### Preview, update and recover a home

Use the verified `Test-OcmiHome.ps1` in PowerShell 7 for a configured home. The default is read-only `Verify`. When changing builds, supply the independently verified delivery identified by the home as `-PreviousDelivery`. Omit that parameter for a same-build repair. Follow this guide separately for initial setup, first import of 0.1.5 choices and legacy directory moves.

```powershell
$tool = Join-Path $delivery 'source\tools\Test-OcmiHome.ps1'
$paths = @{HomePath=$selectedHome; Delivery=$delivery; PreviousDelivery=$previous; BackupPath=$backup}
$preview = & $tool @paths -Mode Preview
$code = $LASTEXITCODE
$plan = $preview | ConvertFrom-Json
if ($code -ne 0 -or $plan.status -ne 'ready') { throw $preview }
$plan.changes
```

Save the full preview, code and `planHash` outside the home and staging. Review the backup destination, targets and hashes. For configured placement, substitute `OperationId` for `BackupPath`. Preview checks the proposed contents and links without writing. It preserves filled STATE, LOCAL notes and additions after managed text. Reconcile unknown edits and ambiguous records first.

For an authorized update run `& $tool @paths -Mode Update -PlanHash $plan.planHash`. Save output and code. The tool checks external `originals/` and `recovery.json` against the plan before writing. It changes the active release record last. After interruption restage the same ZIPs and repeat with the original hash and exact rollback directory. Only outstanding changes are written. Stop and reconcile any drift.

For a deliberate rollback run `& $tool @paths -Mode Recover -PlanHash $plan.planHash`. You can omit `PreviousDelivery` here. Recovery restores prior bytes and removes files introduced by this plan. Empty directories remain. Separate add-on operations are outside the rollback. Verify against the corresponding release. After `updated` complete any required migration and run separate base and add-on checks.

## Preserving correction of an existing home

Preserve original personal files in place during a home upgrade, subject to the scoped entry reconciliation and authorized legacy directory rename below. Preserve accepted decisions, unique WIP, STOP, unknown files and active-operation references. Classify each old path: preserve valid portable memory/current local facts; migrate needed instructions/binding into the canonical active route; remove only verified owned obsolete/disposable files after dependency and recovery checks. Stage necessary originals and unique historical/recovery material outside home, preserving bytes and recording their locations. Do not archive reproducible caches. Verify external saved bytes/readback and sufficient recovery before removing a known old copy.

Update the home and shared entries and, if personal is enabled, the personal entry. Inspect the exact affected instructions and live links. Save and verify recoverable originals before changes, retain useful local rules and navigation, and reconcile outdated routes in the active text. Read back each changed file, check the deployed links and local additions, and record the originals' locations. Keep legacy guidance as history where it is still needed and remove it from active routing only after consumer checks. Leave conflicting instructions pending until their resolution is explicit. Keep unrelated topics, projects and their instructions in place. Update a topic-local entry only when that topic is selected for adoption or correction.

Audit live, shared and unknown consumers before retiring old paths; an old name alone proves nothing disposable. Do not force unknown/shared/active paths or bypass an existing automatic-review denial. If dependencies, unknown ownership, preservation, or cleanup authority remain unresolved, keep the data, record owner/next action and report **cleanup HOLD**. An extra old directory means the home is not fully complete; do not label a dirty home conformant. Do not replace whole directories or revive old STARTs.

## Preserving rename from an earlier home

Only within the exact user-authorized home, rename the OLD `OCMI_Sync/` directory to canonical `00_OCMI_Sync/`. Before effects verify resolved source/destination stay in that home, inspect reparse/link targets and destination collision, and check active/shared consumers and required recovery. A destination collision or unresolved redirect/dependency means HOLD: preserve both originals; do not destructively merge or overwrite. A known safe rename preserves all personal relative paths, bytes and attributes; do not read semantics or edit personal files for this naming change. Preserve a verified external recovery copy as needed before effects.

Update authorized active home instructions and machine binding to the canonical path, then verify byte manifests, links and continuation. Retire the old directory name only after successful preserving rename; create no compatibility aliases or duplicate junk. Real client/cloud/external consumers are separate scope: report which required consumers were checked, and any unmodified/unverified binding and its owner/next action. Do not claim synchronization or client reload, modify those settings without applicable authority, or claim full continuation if a required consumer is unresolved. Never bypass an existing cleanup denial.

## Prepare or adopt only a requested project/topic

An ordinary adopted project uses this layout; copy selected templates/project/README.md and templates/project/docs/README.md, preserving useful existing text and filling only known facts. Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance. These project docs/ differ from distribution docs/BOOTSTRAP.md: the stable public installer URL does not change.

```text
{project}/
  AGENTS.md                 managed OCMI section and local project rules
  README.md                 human entry / вход для людей
  docs/README.md            human guidance / инструкции для людей
  .ocmi/
    memory/STATE.md         current continuation / текущее продолжение
    memory/PLAN.md          one queue / единая очередь
    memory/...              useful topics only / только полезные темы
    skills/                optional project-specific skills
    system/                version, installation record and shared skills from the release
```

For the selected project, run `Invoke-OcmiProject.ps1` from the verified task staging with PowerShell 7. `Update` initializes a fresh project, adopts an existing canonical layout or updates an already managed installation. It reads `project-components.json` and the shared `quality-components.json` from the same archive used by verification. Specify the language on the first adoption. Later updates reuse the installed language. For rollback use the selected home and operation ID, or pass the owner-selected exact `-BackupPath` in an existing parent outside installations and staging. The updater requires a backup location when it has changes to write. In the example, `$delivery` is the absolute path of the verified staging root.

```powershell
$tool = Join-Path $delivery 'source\tools\Invoke-OcmiProject.ps1'
& $tool -Mode Update -ProjectPath 'D:\selected\project' -Delivery $delivery `
  -Language en -HomePath 'D:\selected\OCMI' -OperationId 'project-20261206'
& $tool -Mode Verify -ProjectPath 'D:\selected\project' -Delivery $delivery
```

The updater adds a delimited OCMI part to `AGENTS.md` and preserves the existing local body. Keep project-specific rules outside those markers. Fresh setup creates an inactive STATE and an empty PLAN when a project has neither and is eligible for initialization. Existing project memory, human docs, project skills and source stay under their own ownership. For a project that uses another root's authoritative continuation, specify its absolute `PLAN.md` path with `-SharedContinuation` on adoption. The checker follows the bound PLAN and its adjacent STATE. This preserves a shared queue without creating another one. Projects with other legacy layouts need their existing continuation reconciled before adoption. See the [memory guide](agent-memory.md).

For manual preparation of an empty project without a queue, take only `PLAN.md` and `STATE.md` from the selected language’s `templates/project/` root. Place both in the project’s `.ocmi/memory/` and adopt with the same command. Automatic setup uses that pair directly. The nested `templates/project/.ocmi/memory/PLAN.md` and `STATE.md` illustrate how to expand existing records. Never copy them over or alongside the queue. Skip seeding for a shared queue or tracker.

In the project report, `continuation-route` checks the path from STATE to PLAN. The separate `project-entry-links` result flags local links in AGENTS.md. Resolve conflicts and unverified routes before writing. If a tracker owns the queue, keep it authoritative and check the referenced item there. Do not seed a parallel PLAN. For new projects use one link to `.ocmi/system/VERSION.md` without a handwritten version label.

Even with `verified`, inspect `continuation.readiness`. An `empty` queue has no assignment. A `blocked` route needs correction. For `readback`, [check the assignment](agent-memory.md#continuing-an-active-assignment) at the indicated files and lines or in the tracker. Missing information leaves readiness unconfirmed.

The update saves its write plan and original files before writing, then rereads the installed project. `Verify` checks the release identity, required exact files, managed entry, continuation and `project-version-label` with no writes. A stale or conflicting local version label makes the verification incomplete (exit code `1`) even when the managed files pass. The project tool preserves the local text outside its managed block. Use the update skill to reconcile an unambiguous stale label during an authorized update, then run `Verify`. A project is updated and verified only after exit code `0` and status `verified` for its own root. To resume an interrupted update, use the same verified delivery and backup directory. The updater checks the journal and original bytes against the current state before continuing. Review conflicts against those saved originals before restoring any affected file. A package check covers skills and bundled scripts. Runtime availability for optional tools and live chat instruction reload require their own checks.

For existing projects, preserve original references/history outside the active route and reconcile current decisions/WIP/STOP into canonical .ocmi/memory. Update live links and retain a recoverable before-image; do not keep docs/memory or root skills as an alternative active route. Keep one current queue, without duplicating an authoritative issue tracker. Unresolved constraints remain reachable. This instruction prepares a preserving adoption; it grants no blanket migration authority.

For a personal project, supply `-HomePath` for updates, verification and add-on commands even with an explicit rollback path. Select a direct child of `00_OCMI_Sync/personal/10-projects/` with personal memory enabled.

## Personal topics and projects

Check that the `personal-memory` selection is enabled, then resolve one requested destination before writing. For a conversation topic, copy the selected `templates/personal/` files from verified task staging to `00_OCMI_Sync/personal/{topic}/`. Preserve original topic files and reconcile only the scoped entry if needed. For a new personal project in `00_OCMI_Sync/personal/10-projects/{project}/`, run the project tool from verified task staging. Create the topic or project directory only when requested.

The [personal topic and project workflow](agent-memory.md#personal-topics-and-projects) covers deliverables, a whole-topic move and a project split from a broader topic. Each conversion applies to the one selected topic or project.

## Verify and hand off

After writing the home files, run `tools/Test-OcmiHome.ps1` from the verified task staging in an authorized PowerShell host. Use absolute local drive paths. For `-Delivery`, use the staging root containing the original archive, `release.json` and `SHA256SUMS`. The script verifies that it matches the copy in the archive, then reads the component manifest from that archive. Bootstrap's earlier repository and tag checks establish the release identity. For a standalone check, stage and verify the numbered release for the selected home and run the same command.

```powershell
& (Join-Path $delivery 'source\tools\Test-OcmiHome.ps1') -Home 'D:\selected\00_OCMI' -Delivery $delivery
```

Copy `exact` rows byte-for-byte. For `managed` entries keep the release text at the start and append reconciled local rules. For the localized `README.md`, adapt the agent reference line to the installed Bootstrap, coordinator and memory guides and retain the remaining release text. Fill `LOCAL.md` and coordinator `STATE.md` with their actual records. The report includes the status of each component and exact paths. The enabled ToolData check covers the configured directory binding. The personal check covers its entry and route.

Keep the localized coordinator STATE heading and fill the template fields. A compact continuation needs current work or STOP, owned active operations and a concrete next step. Record “none” where there is no work or operation. The structural check also accepts “Current work and owned operations” as a combined label. Read the result and any STOP before acting.

The verifier checks local Markdown links and headings in managed guidance, appended rules and coordinator STATE. Place owner extensions under `skills/local/`, `instructions/local/` or `00_OCMI_Sync/coordinator/local/`. It checks direct link targets there without listing those trees. For an enabled personal route it checks the entry and only the existence and type of explicitly linked private paths. Private headings need separate review. External destinations and ToolData contents stay outside this check.

Review unexpected entries under managed directories at the reported paths. Preserve them until ownership is resolved. The checker hashes enabled generations against their selections and leaves retained generations unopened. Check catalog compatibility and external dependencies separately with the [add-on procedure](ADDONS.md).

Use the phrase “home updated and verified” only when the script exits `0` with status `verified`. `1` means an incomplete home and `2` means the check could not establish verification. Report the affected components and paths. Keep the pre-update recovery copy and recheck after retry or rollback. State separate evidence for project installation, tool runtimes or client reload when that work is in scope.

Check selected-language copies, substitutions, local links, exact root directory AND file allowlists (including any specifically justified reviewed metadata), no active references to retired home paths, preserved personal hashes/originals, current continuation and sufficient external recovery. Compare unedited copies with qualified delivery bytes and review configured copies separately. Report exact version/sourceCommit, copies, checks, pending HOLD and limits. Source/fixture checks prove no live installation, client reload or fresh-OS recovery.

Check routing from the home, shared and enabled personal entries. When a topic or project was selected, check its direct entry and continuation. For an upgraded entry, verify its saved original and readback of the changed instructions and affected links.

Give the user this prompt with actual paths:

> Read {home}/AGENTS.md and follow its coordinator route. Recover current constraints, WIP, STOP and the next step under current authority. On the first visit after setup, give the coordinator overview and offer optional ToolData if that choice is pending. Propose the next useful task.

The user may continue here or open a coordinator chat themselves; create no sidebar chats automatically. Follow [COORDINATOR.md](COORDINATOR.md). OCMI entry files route automatically to the relevant shared workflows by deliverable. Availability of native skills, plugins and cloud sync follows their own host configuration.

## Read verification reports

Save the command's complete original JSON stdout to a new task-owned file outside installed roots. Capture the original exit code and stderr separately. For a short view, run this in PowerShell 7 using the helper from the verified extraction.

```powershell
pwsh -NoProfile -File (Join-Path $delivery 'source\tools\Get-OcmiReportSummary.ps1') `
  -ReportPath 'D:\task-evidence\home-verify.json' -ExitCode 0
```

Pass the original exit code (`0`, `1` or `2`). The summary contains the original status and exit code. The helper exits `0` for valid input and `1` for invalid input. Use the full report when you need exact paths or details about problems.

For each selected root save separate base and unfiltered add-on `Verify` reports from the same verified delivery. Use `-CatalogDelivery` for a different catalog. Supply a JSON array file as `-SelectionPath`. Each item needs `scope` (`home` or `project`), absolute paths `root`, `baseReport` and `addonReport` and numeric `baseExitCode` and `addonExitCode`. Run `pwsh -NoProfile -File (Join-Path $delivery 'source\tools\Get-OcmiResult.ps1') -SelectionPath $selection`.

Read `exceptions` first. Exit `0` confirms the selected file checks, `1` means incomplete and `2` means unverified. On summary failure inspect the original in `evidence`. Compare the recorded and selected builds and check continuation manually for `readback`. Caller observations cannot confirm service access or client reload. Report unresolved update failures separately.
