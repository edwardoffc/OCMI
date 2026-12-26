# OCMI

[Русский](https://github.com/edwardoffc/OCMI/blob/main/README.ru.md) · Windows · PowerShell 7

OCMI helps you pick up where you left off in a new Codex chat. The agent saves your plan, decisions and next step as plain text files in your project. You can read and edit them in any text editor.

The agent follows the instructions in these files and runs helper scripts as needed, for example to check an installation. OCMI runs no background service and does not monitor the agent.

Suppose you spent yesterday working out how customers can return an order. Here’s how you might start today’s chat.

> What did we decide about returns? Which questions are still open?

The agent checks the notes and answers without changing the plan. Say “Continue” to resume work. If the next step depends on a decision from you, the agent explains what it needs.

## Install OCMI

For new installations, updates and offline recovery, use the verified [OCMI 0.2.2 kit](https://github.com/edwardoffc/OCMI/releases/tag/v0.2.2). Open this [setup guide](docs/BOOTSTRAP.md) in Codex or send the agent its [online link](https://github.com/edwardoffc/OCMI/blob/v0.2.2/docs/BOOTSTRAP.md). Ask in your own words.

> Install OCMI.

For a first setup, the agent suggests one folder for shared instructions and tools (your **OCMI home**) and a separate location for recovery. It checks the release and shows you where files will go. Confirm or choose a different location. Your projects stay in place. Personal storage and project summaries are optional.

If you want the full setup, say so up front.

> Install OCMI with all compatible add-ons and a personal space.

OCMI 0.2.2 has **three compatible add-ons**. The agent checks [all three catalogs](docs/ADDONS.md) and reports what was connected. Each add-on has its own release. Connect it once in the home for projects and personal work. Working in Figma requires the plugin and file access.

Open **00_OCMI Sync** inside your home for personal work with the default layout. To check an existing setup, open the home and ask “Is everything working?” After an interruption ask the agent to [resume or roll back](docs/BOOTSTRAP.md#managed-operation-and-recovery) using the saved recovery information.

### Your first project

Open the project folder in Codex and ask the agent to connect it.

> Connect this project to my existing OCMI home. Preserve the project rules and queue. Verify the connection.

For an existing `AGENTS.md` or OCMI setup, review the proposed changes first. A connected project uses shared tools. An autonomous project keeps its own system under `.ocmi/system/`.

By default, `.ocmi/memory/STATE.md` records where to resume and `PLAN.md` lists upcoming work. Keep one queue if you already use a shared plan.

Each numbered series starts independently at `001`, then `002`, `003`. Start with `BLOCK-001`, `BUNDLE-001` and `TASK-001`. Keep existing IDs and links. Continue from the highest historical number without reserving gaps or restarting under a new parent. After `TASK-020` comes `TASK-021`, after `TASK-999` comes `TASK-1000`.

### How work is checked

A copy edit may need only a read in context. A change to a shared formula also needs a check of the totals it feeds. The agent stops when the agreed result and required checks are confirmed. If a required check is blocked, the agent identifies the missing evidence and who can obtain it.

### Ideas for later

Ask “Remember this idea for the project — remind customers a day before a return is due. Keep it out of the plan for now.” The agent uses your existing idea tracker or creates `.ocmi/memory/IDEAS.md` on the first approved save. Ask to review ideas when useful. You decide which ones enter the plan and when work begins.

## Optional add-ons

The base includes no add-on catalog. Install a compatible add-on once per home and language. Connected projects inherit it unless you choose an exception. Ask which add-ons are available for a project and which have passed verification.

Separate catalogs include guidance for product design and Figma, application architecture and data, and [Office](https://github.com/edwardoffc/OCMI/releases/tag/office-v1.0.1) documents, spreadsheets and presentations. See [how to connect Office](docs/ADDONS.md#connect-office-to-a-project).

## Personal storage

OCMI 0.2.2 offers an optional `00_OCMI Sync` folder. Open it in File Explorer. Drop photos, PDFs, spreadsheets or other files directly into the folder or your own subfolders. Use `00_Inbox` for unsorted files. Adding a file creates no task or memory entry.

Ask the agent to “Check my personal folder for changes and show me anything that needs a decision.” Before moving to another device, [choose what to copy and for how long](docs/TRANSFER.md). A cloud client can send files independently. Use ToolData separately for tools that need it.

## Already using OCMI?

You can [update directly to 0.2.2](docs/BOOTSTRAP.md#update-from-020-or-021) from verified 0.2.1 or 0.2.0 installations, including the original release and its corrections. Only the verified 0.2.2 installer is needed.

> Check my existing installation with the 0.2.2 installer. Show me what will change and how I can restore the previous version offline. Wait for my approval.

Pause work and syncing while updating. Keep the installer, approved plan hash and private recovery files. If your personal folder needs conversion, review the proposed separate copy first.

Only if you specifically need 0.2.0, use [release tag 0.2.0](https://github.com/edwardoffc/OCMI/releases/tag/0.2.0), [ocmi-windows-0.2.0.zip](https://github.com/edwardoffc/OCMI/releases/download/0.2.0/ocmi-windows-0.2.0.zip) and the [0.2.0 guide](https://github.com/edwardoffc/OCMI/blob/0.2.0/docs/BOOTSTRAP.md). This archive supersedes the original and the earlier correction. Updating to 0.2.2 requires no 0.2.0 download.

[Installation](docs/BOOTSTRAP.md) · [Coordinator](docs/COORDINATOR.md) · [Project memory](docs/agent-memory.md) · [Add-ons](docs/ADDONS.md)
