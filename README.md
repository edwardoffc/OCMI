# OCMI

[Русский](https://github.com/edwardoffc/OCMI/blob/main/README.ru.md) · Windows · PowerShell 7

OCMI helps you pick up where you left off in a new Codex chat. The agent saves your plan, decisions and next step as plain text files in your project. You can read and edit them in any text editor.

Suppose you spent yesterday working out how customers can return an order. Here’s how you might start today’s chat.

> What did we decide about returns? Which questions are still open?

The agent checks the notes and answers without changing the plan. Say “Continue” to resume work. If the next step depends on a decision from you, the agent explains what it needs.

## Install OCMI

Start by setting up your **OCMI home**, a folder for shared instructions and tools. You can use one home for several projects.

Send this prompt to your agent in Codex.

```text
Use this guide to set up my OCMI home in English without add-ons and verify the installation.
https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md
```

Tell the agent where to put your OCMI home. Before writing any files there, the agent checks that PowerShell 7 starts and that the archive matches the published checksum. If either check fails, setup stops.

### Your first project

Once your OCMI home is ready, you can connect your first project right away or wait until you start working on it.

Open the project folder in Codex and send this request.

> Connect this project to my existing OCMI home. Keep the project rules and verify the connection.

The agent adds an OCMI section to `AGENTS.md`. You’ll find two key files in `.ocmi/memory/`.

- `STATE.md` records where you left off and what to do next.
- `PLAN.md` lists upcoming tasks in order.

## Optional add-ons

You can connect add-ons later. Ask the agent which ones are compatible and which ones you already use.

| Add-on | Where to connect it | When to use it |
| --- | --- | --- |
| Product Design and Figma | Project | Map the returns process, design screens and check transitions. You can work in project documents without a Figma account. |
| Application Architecture and Data | Project | Review an API contract or plan a data migration. |
| [Office](https://github.com/edwardoffc/OCMI/releases/tag/office-v1.0.0) | Project | Create and edit documents, spreadsheets and presentations, check calculations and prepare PDFs. Office can suggest a style for a new file. |
| Personal Memory | OCMI home | Keep personal topics and projects separate from work. |
| ToolData | OCMI home | Point OCMI to the folder where your tools already store their data. |

Office 1.0.0 uses a separate catalog and requires OCMI 0.1.7 or later. See [how to connect Office](docs/ADDONS.md#connect-office-to-a-project).

Disconnecting an add-on keeps your data intact.

## Update to 0.1.7

You can update your OCMI home and projects separately. Tell the agent which folders to update. Before updating your home, the agent shows which files will change and where it will save the originals. The rollback copy covers only the affected files. Ask separately for a full project backup.

If an update stops partway through, ask the agent to resume it with the same build. It checks the journal and saved files, then reports the outcome for your home and each selected project separately.

Agent reference: [Installation](docs/BOOTSTRAP.md) · [Coordinator](docs/COORDINATOR.md) · [Project memory](docs/agent-memory.md) · [Add-ons](docs/ADDONS.md)
