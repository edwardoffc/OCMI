# OCMI

[Русский](README.ru.md) · Windows · PowerShell 7

OCMI helps you pick up where you left off in a new Codex chat. The agent saves your plan, decisions and next step as plain text files in your project. You can read and edit them in any text editor.

The agent follows the instructions in these files and runs helper scripts as needed, for example to check an installation. OCMI runs no background service and does not monitor the agent.

Suppose you spent yesterday working out how customers can return an order. Here’s how you might start today’s chat.

> What did we decide about returns? Which questions are still open?

The agent checks the notes and answers without changing the plan. Say “Continue” to resume work. If the next step depends on a decision from you, the agent explains what it needs.

## Install OCMI

For a new installation, update or offline recovery with OCMI 0.2.3, open this [setup guide](docs/BOOTSTRAP.md) in Codex. It explains how to verify the [0.2.3 kit](https://github.com/edwardoffc/OCMI/releases/tag/v0.2.3) before using it. Ask in your own words.

> Install OCMI.

For a first setup, the agent suggests one folder for shared instructions and tools (your **OCMI home**) and a separate location for recovery. It checks the release and shows you where files will go. Confirm or choose a different location. Your projects stay in place. Personal storage and project summaries are optional.

If you want the full setup, say so up front.

> Install OCMI with all compatible add-ons and a personal space.

The agent checks the three [add-on catalogs](docs/ADDONS.md) against the selected OCMI version and reports what was connected. Each add-on has its own release. Connect it once in the home for projects and personal work. Working in Figma requires the plugin and file access.

Open **00_OCMI Sync** inside your home for personal work with the default layout. To check an existing setup, open the home and ask “Is everything working?” After an interruption ask the agent to [resume or roll back](docs/BOOTSTRAP.md#managed-operation-and-recovery) using the saved recovery information.

### Your first project

Open the project folder in Codex and ask the agent to connect it.

> Connect this project to my existing OCMI home. Preserve the project rules and queue. Verify the connection.

For an existing `AGENTS.md` or OCMI setup, review the proposed changes first. A connected project uses shared tools. An autonomous project keeps its own system under `.ocmi/system/`.

By default, `.ocmi/memory/STATE.md` records where to resume and `PLAN.md` lists upcoming work. Keep one queue if you already use a shared plan.

Each numbered series starts independently at `001`, then `002`, `003`. Start with `BLOCK-001`, `BUNDLE-001` and `TASK-001`. Keep existing IDs and links. Continue from the highest historical number without reserving gaps or restarting under a new parent. After `TASK-020` comes `TASK-021`, after `TASK-999` comes `TASK-1000`.

### Finding related work

When you first connect a project with existing material, the agent reads key files and offers a full pass once. Say “Skip the full pass for now” to start working, or “Map the whole project” to cover the permitted files and see what still needs a closer look. A full pass takes extra time and can help with later searches. You can ask for it later. In a new project, the agent maps files as you work.

Ask “Which scripts use this field?” or “What else depends on this decision?” The [project index](docs/agent-memory.md#project-index) helps the agent find original passages, distinguish direct calls from references and point out gaps. If you know where the answer is, the agent can open that file directly.

The index runs locally on request and can work without saving. To reuse it across chats, approve a private local folder outside the project and synced storage. If the index is lost, the agent can rebuild it from the permitted files. You can ask the agent to delete just the saved index.

With an approved cache, you can opt in to [local counters](docs/agent-memory.md#optional-local-counters) to see which project areas the index looks up repeatedly. You can ask the agent to show or clear these totals separately.

### How work is checked

A copy edit may need only a read in context. A change to a shared formula also needs a check of the totals it feeds. The agent stops when the agreed result and required checks are confirmed. If a required check is blocked, the agent identifies the missing evidence and who can obtain it.

### Ideas for later

Ask “Remember this idea for the project — remind customers a day before a return is due. Keep it out of the plan for now.” The agent uses your existing idea tracker or creates `.ocmi/memory/IDEAS.md` on the first allowed save. When you ask to [review ideas](docs/agent-memory.md#project-ideas), the agent can suggest which to combine or revisit. You decide which ones enter the plan and when work begins.

By default, where project rules allow saving, the agent may save a particularly useful suggestion, mark it as its own and tell you what it saved. For example, if support logs show customers miss return deadlines, the agent might suggest revisiting reminders when you next update return emails to help customers return items on time. A vague suggestion like “improve notifications someday” stays out of the list.

To turn off automatic saving of agent suggestions for this project, add `OCMI agent ideas: off` on its own line in the local section of the project's `AGENTS.md`, below `<!-- /ocmi-project -->`, or ask the agent to add it. Remove the line to restore the default. You can still ask the agent to save an idea where project rules allow it.

## Optional add-ons

The base includes no add-on catalog. Install a compatible add-on once per home and language. Connected projects inherit it unless you choose an exception. Ask which add-ons are available for a project and which have passed verification.

Separate catalogs include guidance for product design and Figma, application architecture and data, and [Office](https://github.com/edwardoffc/OCMI/releases/tag/office-v1.0.1) documents, spreadsheets and presentations. See [how to connect Office](docs/ADDONS.md#connect-office-to-a-project).

## Personal storage

OCMI offers an optional `00_OCMI Sync` folder. Open it in File Explorer. Drop photos, PDFs, spreadsheets or other files directly into the folder or your own subfolders. Use `00_Inbox` for unsorted files. Adding a file creates no task or memory entry.

Ask the agent to “Check my personal folder for changes and show me anything that needs a decision.” Before moving to another device, [choose what to copy and for how long](docs/TRANSFER.md). A cloud client can send files independently. Use ToolData separately for tools that need it.

## Already using OCMI?

You can [update directly to 0.2.3](docs/BOOTSTRAP.md#update-from-020-021-or-022) from a verified 0.2.2, 0.2.1 or 0.2.0 installation, including the original 0.2.0 release and its corrections. Use the verified 0.2.3 installer.

> Check my existing installation with the 0.2.3 installer. Show me what will change and how I can restore the previous version offline. Wait for my approval.

Pause work and syncing while updating. Keep the installer, approved plan hash and private recovery files. If your personal folder needs conversion, review the proposed separate copy first.

[Installation](docs/BOOTSTRAP.md) · [Coordinator](docs/COORDINATOR.md) · [Project memory](docs/agent-memory.md) · [Add-ons](docs/ADDONS.md)
