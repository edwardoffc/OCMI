# Coordinator and portable topics

Use the home verified through [BOOTSTRAP.md](BOOTSTRAP.md). Start at the actual home root AGENTS.md; follow instructions/COORDINATOR.md, 00_OCMI_Sync/coordinator/AGENTS.md and STATE.md, then root LOCAL.md. Resolve LOCAL.md from the explicit startup home, not a portable absolute path or machine scan. Read only relevant authorized topics.

Use the [active assignment guidance](agent-memory.md) for recovery. After an interruption, continue the still-authorized assignment with its constraints, WIP/STOP, operation owners and pending checks. Earlier recovery-only prompts and STARTs that are historical or were never issued do not replace it. In a fresh chat without a current instruction to continue, recover state and propose the next step.

When coordinating a project, use its single plan and the [planning and checkpoint rules](agent-memory.md#planning-and-checkpoints). Carry the agreed endpoint through intermediate checks. Offer a fresh project chat after the assigned result is verified and recorded.

00_OCMI_Sync/coordinator/STATE.md owns portable coordination decisions and continuation. Personal facts belong to 00_OCMI_Sync/personal/{topic}/{AGENTS,FACTS,CONTINUATION}.md, opened only for relevant authorized work. Project facts remain with the project. Do not preload personal topics or copy them into coordinator/project records. Portable memory excludes machine paths, credentials, client state, caches and bulky originals. This convention configures no cloud/chat sync.

LOCAL.md owns this machine's home/external-delivery binding, release verification, actual program/data/cache locations and approval references. Record resource-family purpose, owner, location/provider, shared/active dependencies and keep/remove condition there when useful; no record per file or read-only command. Projects may reference it rather than duplicate placement facts. On another machine verify a new local binding and actual tools; saved files do not prove programs/data restored.

Only **after setup**, offer optional ToolData: choose a concrete location or decline and retain supported defaults. Before separate tool installation/moves/configuration, show supported program/data/cache paths, settings and scope; obtain required placement approval, reusing existing applicable authority. Record actual stores even if declined. Verify effective paths on setup/change or relevant uncertainty. Folder choice is not global enforcement. Use actual host inventory and supported plugin storage; no silent store moves or client settings changes. Optional plugins are not required for base OCMI work.

Preserve outputs, unique WIP, shared/unknown data. Remove only verified owned disposable resources within authority and safe conditions; unresolved cleanup keeps owner and next action. Maintain portable and machine facts once in their respective records. At handoff preserve constraints, WIP/STOP, owned active operations, relevant checks and next step; report unavailable tools/data honestly. Promise no host-wide watcher, quota or automatic cleanup.

## Manual backup and restore

For the selected project, use its own Git checkpoint for code and tracked memory. Keep necessary non-Git WIP, selected authorized 00_OCMI_Sync topics, and the verified release ZIP with release.json/SHA256SUMS on user-selected independent storage; verify the saved files are readable and sufficient. Omit reproducible caches, installed tools, client state and bulky media unless separately required. Read no real user store merely to follow this recipe; no automatic sync is configured.

Restore selected saved bytes/Git checkpoint into user-selected roots, preserving conflicts, local rules, WIP and STOP as in bootstrap. Establish the new LOCAL.md binding and verify actual tools/data; old machine paths are historical evidence, not current settings. Check needed files, links and relevant work checks, then use the current entry and state to apply the recovery guidance above. Report missing files/tools and the exact tested scope: a same-host file restore does not qualify a fresh OS or another device.

The canonical active home has only instructions/, skills/ and 00_OCMI_Sync/{coordinator,personal}, with small root AGENTS/LOCAL/README/VERSION and LICENSE files. Future project templates, qualified release assets and recovery evidence stay outside home at the verified location in LOCAL.md. Bootstrap owns preserving correction and cleanup HOLD: a remaining legacy tree prevents full layout acceptance. Project adoption is separate and uses AGENTS + .ocmi/memory + .ocmi/skills.
