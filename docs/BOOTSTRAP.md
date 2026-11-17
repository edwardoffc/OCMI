# Agent bootstrap and preserving adoption

This is the agent installer procedure for plain-file OCMI 0.1.0 on Windows. Setup copies verified files into the selected home. Reading this file grants no deployment authority; use the current user request. Source version alone does not establish a published release.

## Select and verify the delivery

Use the official [OCMI repository](https://github.com/edwardoffc/OCMI) and [published releases](https://github.com/edwardoffc/OCMI/releases). Select the latest published, numbered, non-draft, non-prerelease **plain-file** delivery; do not substitute main or a development checkout. If no such release exists, report installation unavailable and stop before destination writes. An explicitly requested source-preview exercise remains a preview, never a released installation.

Read that release's bootstrap and required external release assets `release.json` and `SHA256SUMS`. The `release.json` format has fields `product` (exactly `OCMI`), `version`, `sourceCommit` (the clean PRODUCT repository commit, never a private development commit), `archive` (ZIP filename) and `sha256` (that ZIP's SHA-256). It is an accompanying asset outside the ZIP, not a circular file inside the archive whose hash it contains. Verify these assets from the selected published release; their format here is not evidence of publication.

Pin the version/tag and asset URLs. Verify that the release tag resolves to `sourceCommit`, the metadata product/version/archive match the release, and the actual downloaded ZIP's SHA-256 matches both `release.json` and its `SHA256SUMS` entry before copying. Missing or conflicting evidence stops installation. A checksum proves byte identity, not independent trust. Extract only safe relative paths into task-owned staging; reject traversal, unexpected executables and links escaping staging. Keep only the product delivery, never private development history. Record verified identities in machine/LOCAL.md. Do not invent missing versions or checksums.

## Choose the home and language

Ask for an exact absolute OCMI home and English or Russian. Inspect only that destination for conflicts, including hidden files and link/reparse targets. A new root or verified empty existing directory is valid. For a nonempty home/project/topic, show exact add/change/keep paths and conflicting text before merging. Preserve unknown files, local instructions, decisions, WIP, STOP and active-operation references. Keep recoverable originals outside overwritten paths until checks pass. Never replace whole directories, clear STOPs, resume old STARTs or follow unexpected redirects. Resolve conflicts with the user; nonconflicting copies within approved setup need no repeated approval.

Select English templates/ and docs/, or Russian locales/ru/templates/ and locales/ru/docs/. Copy canonical filenames unchanged (AGENTS.md, never AGENTS.ru.md). Preserve the verified delivery whole under source/{version}/ so its own relative links remain valid. Names in braces below are substitutions.

```text
{home}/
  source/{version}/          verified, unmodified product delivery
  machine/LOCAL.md           machine binding, verification and placement facts
  OCMI_Sync/
    coordinator/AGENTS.md    selected templates/coordinator/AGENTS.md
    coordinator/STATE.md     selected templates/coordinator/STATE.md
    personal/{topic}/        only when a topic is requested
      AGENTS.md              selected templates/personal/AGENTS.md
      FACTS.md               selected templates/personal/FACTS.md
      CONTINUATION.md        selected templates/personal/CONTINUATION.md
```

Copy selected templates/machine/LOCAL.md to machine/LOCAL.md. Fill verified setup facts and coordinator STATE placeholders with actual state, including explicit none/unknown where appropriate. The coordinator entry links only to sibling STATE; it travels without a source-kit/machine-store link. OCMI_Sync holds portable memory, not instructions injected into every project. Keep host paths, installed-tool facts, caches, client/account state and secrets outside it. This layout configures no cloud sync; copying portable topics needs relevant authority.

## Adopt only the requested project or personal topic

Map selected templates/project/AGENTS.md to {project}/AGENTS.md and selected templates/project/.ocmi/memory/STATE.md to {project}/.ocmi/memory/STATE.md. Add PLAN.md only for a useful queue and other topics only when needed, preserving .ocmi/memory/ paths. Merge existing entries; link an existing authoritative plan/memory instead of duplicating it. Adjust direct links to actual copied topics, remove omitted-topic links and replace placeholders. Project memory stays with the project, outside the home.

For one authorized personal topic, copy the three personal files to OCMI_Sync/personal/{topic}/ unchanged and fill only that topic. No whole personal-store read or project import is required. Project and personal entries require no fixed source-kit path.

Check copied paths, local links, substitutions and intended language; confirm originals/unknown files and WIP/STOP survived. Compare retained source with verified delivery bytes; deployment edits belong in template copies. Report selected version, actual copies/checks and unresolved limits. A source review proves no live install or clean-machine recovery.

## Hand off to the coordinator

After setup give the user this prompt, substituting actual absolute paths:

> Act as OCMI coordinator. Read {home}/OCMI_Sync/coordinator/AGENTS.md and its STATE.md, then {home}/machine/LOCAL.md and the selected-language COORDINATOR.md in the verified source. Restore constraints, WIP/STOP and next step; do not resume an old assignment. Offer optional post-setup ToolData and propose the next useful task.

User may continue here or open a coordinator chat themselves. Do not create sidebar chats automatically. Follow [COORDINATOR.md](COORDINATOR.md). Use actual host skill/plugin inventory and supported settings on demand; never copy arbitrary global skills or claim .ocmi/skills or home/skills is automatically discovered.
