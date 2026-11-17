# Agent bootstrap and preserving adoption

This is the installer procedure for plain-file OCMI 0.1.2 on Windows. Use the current user request and exact selected destinations. Source version alone establishes neither publication nor installation. The stable public entry remains `docs/BOOTSTRAP.md` in the product repository; installed guidance belongs in `instructions/`.

## Verify the numbered delivery

Use the official [OCMI repository](https://github.com/edwardoffc/OCMI) and [published releases](https://github.com/edwardoffc/OCMI/releases). Select the latest published numbered non-draft, non-prerelease **plain-file** delivery, never main or a private development checkout. If none can be verified, stop before destination writes. An explicitly requested source preview remains a preview. Publish a correction as a new numbered delivery; never rewrite an old tag or assets.

Read the selected release's bootstrap and external `release.json` and `SHA256SUMS` assets. `release.json` contains `product` (exactly `OCMI`), `version`, `sourceCommit` (the clean PRODUCT repository commit, never the private development commit), `archive` (ZIP filename), and `sha256` (that ZIP's SHA-256). Metadata stays outside the ZIP whose hash it describes. Pin tag and asset URLs; verify tag resolution to sourceCommit, product/version/archive consistency, and actual downloaded ZIP SHA-256 against both metadata and SHA256SUMS before copying. Missing or conflicting evidence stops installation. A checksum establishes byte identity, not independent trust.

Extract safe relative paths into task-owned staging outside the home. Reject traversal, unexpected executables and links escaping staging. Retain the qualified ZIP, external metadata/checksums, useful extracted templates and verification/recovery evidence OUTSIDE the active home at an explicit approved location. This is product source only, never private development history. Record the external location and verified identity in root LOCAL.md; future project adoption reads templates there.

## Select home, language and exact copies

Use the user's exact absolute home and English or Russian selection; ask only if missing. Inspect that destination including hidden files and link/reparse targets, without scanning neighboring stores. For a nonempty home, classify exact paths as preserve/migrate/remove and show proposed changes and real conflicts. Current authorization for that selected home permits routine nonconflicting writes and verified owned cleanup; it is not permission for new tool/profile placement or unrelated scopes. Resolve material conflicts under applicable authority.

Select English `templates/`, `docs/`, `skills/`, or Russian `locales/ru/templates/`, `locales/ru/docs/`, `locales/ru/skills/`. Keep canonical filenames. Deploy these mappings from the verified external delivery:

```text
{home}/
  AGENTS.md                 selected templates/home/AGENTS.md
  LOCAL.md                  selected templates/home/LOCAL.md, filled locally
  README.md                 selected human README (README.ru.md for Russian)
  VERSION.md                delivery VERSION.md
  LICENSE                   delivery LICENSE, exact bytes
  instructions/             selected docs/{BOOTSTRAP,COORDINATOR,agent-memory}.md
  skills/                   selected skills/{ocmi-search-first,ocmi-ci-triage}/SKILL.md
  00_OCMI_Sync/
    coordinator/AGENTS.md    selected templates/coordinator/AGENTS.md
    coordinator/STATE.md     selected templates/coordinator/STATE.md, filled
    personal/               existing bytes preserved; empty for a new home
      {topic}/              only when a topic is requested
        AGENTS.md           selected templates/personal/AGENTS.md
        FACTS.md            selected templates/personal/FACTS.md
        CONTINUATION.md     selected templates/personal/CONTINUATION.md
```

Only the three listed root directories are allowed in the finished active home. No `source/`, `system/`, `local/`, `legacy/` or extra `machine/` tree belongs there. Do not copy templates, release assets, backups, logs, caches or private history into the home. Copy LICENSE so skill links to `../../LICENSE` resolve. Adapt installed README reference links to `instructions/`; remove source-template links and the other-language README link when its target is not installed. Retain the stable public bootstrap URL. Source README files keep distribution links.

The exact root file allowlist is `AGENTS.md`, `LOCAL.md`, `README.md`, `VERSION.md`, `LICENSE`; any additional metadata needs a specific reviewed justification. Classify legacy root `.ocmi-home.json`, `SHA256SUMS`, `.gitignore`, `README.ru.md` and other obsolete metadata; preserve necessary originals outside home, then retire verified owned old copies after dependency/recovery checks. An unknown root file is preserved and causes cleanup HOLD until ownership and disposition are resolved.

Fill LOCAL and coordinator STATE with actual facts, explicit none/unknown where appropriate, delivery identity, selected language, checks/limits and external recovery location. Coordinator memory remains portable; root LOCAL owns machine paths, tool/data/cache placements and client facts. No cloud or client configuration is implied. Shared and project skill directories are optional source libraries, not automatic discovery or a copy of installed plugins.

## Preserving correction of an existing home

Preserve original personal bytes IN PLACE, except for the explicitly requested byte-preserving directory rename below. Preserve accepted decisions, unique WIP, STOP, unknown files and active-operation references. Classify each old path: preserve valid portable memory/current local facts; migrate needed instructions/binding into the canonical active route; remove only verified owned obsolete/disposable files after dependency and recovery checks. Stage necessary originals and unique historical/recovery material outside home, preserving bytes and recording their locations. Do not archive reproducible caches. Verify external saved bytes/readback and sufficient recovery before removing a known old copy.

Audit live, shared and unknown consumers before retiring old paths; an old name alone proves nothing disposable. Do not force unknown/shared/active paths or bypass an existing automatic-review denial. If dependencies, unknown ownership, preservation, or cleanup authority remain unresolved, keep the data, record owner/next action and report **cleanup HOLD**. An extra old directory means the home is not fully complete; do not label a dirty home conformant. Do not replace whole directories or revive old STARTs.

## Preserving rename from an earlier home

Only within the exact user-authorized home, rename the OLD `OCMI_Sync/` directory to canonical `00_OCMI_Sync/`. Before effects verify resolved source/destination stay in that home, inspect reparse/link targets and destination collision, and check active/shared consumers and required recovery. A destination collision or unresolved redirect/dependency means HOLD: preserve both originals; do not destructively merge or overwrite. A known safe rename preserves all personal relative paths, bytes and attributes; do not read semantics or edit personal files for this naming change. The personal bytes normally remain in place; this explicitly requested directory rename is the sole path change. Preserve a verified external recovery copy as needed before effects.

Update authorized active home instructions and machine binding to the canonical path, then verify byte manifests, links and continuation. Retire the old directory name only after successful preserving rename; create no compatibility aliases or duplicate junk. Real client/cloud/external consumers are separate scope: report which required consumers were checked, and any unmodified/unverified binding and its owner/next action. Do not claim synchronization or client reload, modify those settings without applicable authority, or claim full continuation if a required consumer is unresolved. Never bypass an existing cleanup denial. Published earlier deliveries remain immutable; this correction is a new numbered patch.

## Prepare or adopt only a requested project/topic

An ordinary adopted project uses this layout; copy selected templates/project/README.md and templates/project/docs/README.md, preserving useful existing text and filling only known facts. Root README.md is the short human entry; docs/ holds compact human guidance for usage/setup and, when useful, specialist onboarding or architecture. Maintain these human documents when behavior changes; do not duplicate full technical manuals or require a fixed file count. The agent's working source is AGENTS.md plus relevant .ocmi/memory topics and actual source. Do not preload or use human docs as routine working memory. Read a selected human document for writing, updating or reconciliation, including required maintenance when an implementation changes behavior; no extra approval is needed for already-authorized maintenance. These project docs/ differ from distribution docs/BOOTSTRAP.md: the stable public installer URL does not change.

```text
{project}/
  AGENTS.md
  README.md                 human entry / вход для людей
  docs/README.md            human guidance / инструкции для людей
  .ocmi/
    memory/STATE.md         current continuation / текущее продолжение
    memory/PLAN.md          one queue / единая очередь
    memory/...              useful topics only / только полезные темы
    skills/README.md        optional sources / необязательные навыки
```

The home-only setup does not migrate any real project. When separately requested, use the external delivery templates: root project AGENTS.md, `.ocmi/memory/` and `.ocmi/skills/README.md` are the canonical route. STATE owns current continuation; PLAN owns the single queue or refers to the one authoritative external tracker. Topic meanings follow [agent-memory.md](agent-memory.md). Add useful topics only, remove omitted links and fill placeholders. `.ocmi/skills/` holds selected project-specific optional sources, not plugin copies or automatic client registration.

For existing projects, preserve original references/history outside the active route and reconcile current decisions/WIP/STOP into canonical .ocmi/memory. Update live links and retain a recoverable before-image; do not keep docs/memory or root skills as an alternative active route. Keep one current queue, without duplicating an authoritative issue tracker. Unresolved constraints remain reachable. This instruction prepares a preserving adoption; it grants no blanket migration authority.

For one requested personal topic, merge the three personal files into 00_OCMI_Sync/personal/{topic}/ without overwriting original personal bytes. Read only that authorized topic. No whole-store import is needed.

## Verify and hand off

Check selected-language copies, substitutions, local links, exact root directory AND file allowlists (including any specifically justified reviewed metadata), no active references to retired home paths, preserved personal hashes/originals, current continuation and sufficient external recovery. Compare unedited copies with qualified delivery bytes and review configured copies separately. Report exact version/sourceCommit, copies, checks, pending HOLD and limits. Source/fixture checks prove no live installation, client reload or fresh-OS recovery.

Give the user this prompt with actual paths:

> Act as OCMI coordinator. Read {home}/AGENTS.md, follow instructions/COORDINATOR.md and 00_OCMI_Sync/coordinator/AGENTS.md with STATE.md, then root LOCAL.md. Restore constraints, WIP/STOP and next step without reviving an old assignment. Offer optional ToolData after setup and propose the next useful task.

The user may continue here or open a coordinator chat themselves; create no sidebar chats automatically. Follow [COORDINATOR.md](COORDINATOR.md). Use actual host skill/plugin inventory and supported settings; installing these files configures neither skills nor cloud sync.
