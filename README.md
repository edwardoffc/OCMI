# OCMI

[Русский](https://github.com/edwardoffc/OCMI/blob/main/README.ru.md) · Windows · PowerShell 7

OCMI helps you pick up where you left off in a new Codex chat. The agent saves your plan, decisions and next step as plain text files in your project. You can read and edit them in any text editor.

The agent follows the instructions in these files and runs helper scripts as needed, for example to check an installation. OCMI runs no background service and does not monitor the agent.

Suppose you spent yesterday working out how customers can return an order. Here’s how you might start today’s chat.

> What did we decide about returns? Which questions are still open?

The agent checks the notes and answers without changing the plan. Say “Continue” to resume work. If the next step depends on a decision from you, the agent explains what it needs.

## Install OCMI

Open this [setup guide](docs/BOOTSTRAP.md) in Codex or send the agent its [online link](https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md). Ask in your own words.

> Install OCMI.

For a first setup, the agent suggests one folder for shared instructions and tools (your **OCMI home**) and a separate location for recovery. It checks the release and shows you where files will go. Confirm or choose a different location. Your projects stay in place. Personal storage and project summaries are optional.

If you want the full setup, say so up front.

> Install OCMI with all compatible add-ons and a personal space.

OCMI 0.2.0 has **three compatible add-ons**. The agent checks [all three catalogs](docs/ADDONS.md) and reports what was connected. Application Architecture and Data comes from the OCMI 0.1.7 archive, used only as a catalog. Office and Product Design and Figma come from separate releases. Working in Figma requires the plugin and file access.

Open **OCMI Sync** inside your home for personal work with the default layout. To check an existing setup, open the home and ask “Is everything working?” After an interruption ask the agent to [resume or roll back](docs/BOOTSTRAP.md#managed-operation-and-recovery) using the saved recovery information.

### Your first project

Open the project folder in Codex and ask the agent to connect it.

> Connect this project to my existing OCMI home. Preserve the project rules and queue. Verify the connection.

For an existing `AGENTS.md` or OCMI setup, review the proposed changes first. A connected project uses shared tools. An autonomous project keeps its own system under `.ocmi/system/`.

By default, `.ocmi/memory/STATE.md` records where to resume and `PLAN.md` lists upcoming work. Keep one queue if you already use a shared plan.

Each numbered series starts independently at `001`, then `002`, `003`. Start with `BLOCK-001`, `BUNDLE-001` and `TASK-001`. Keep existing IDs and links. Continue from the highest historical number without reserving gaps or restarting under a new parent. After `TASK-020` comes `TASK-021`, after `TASK-999` comes `TASK-1000`.

## Optional add-ons

The base includes no add-on catalog. Install a compatible add-on once per home and language. Connected projects inherit it unless you choose an exception. Ask which add-ons are available for a project and which have passed verification.

Separate catalogs include guidance for product design and Figma, application architecture and data, and [Office](https://github.com/edwardoffc/OCMI/releases/tag/office-v1.0.0) documents, spreadsheets and presentations. See [how to connect Office](docs/ADDONS.md#connect-office-to-a-project).

## Personal storage

Personal memory and ToolData are built in and optional. You can keep private topics and projects in OCMI Sync and specify where tools store their data separately. Review private files before moving the folder to another device. OCMI runs no sync service. See [privacy and transfer](docs/ADDONS.md#personal-memory-and-tooldata).

## Moving from 0.1.7

Keep the original home, projects and verified deliveries. Ask for a [migration preview](docs/BOOTSTRAP.md#migrate-from-017) for the home and named projects. Review the recovery copy, personal settings and add-on choices before approving changes. Verify the home and each project afterwards. If interrupted, keep the journal and use the same operation and delivery to resume or roll back. A recovery copy covers the operation only. Back up the full project separately.

[Installation](docs/BOOTSTRAP.md) · [Coordinator](docs/COORDINATOR.md) · [Project memory](docs/agent-memory.md) · [Add-ons](docs/ADDONS.md)
