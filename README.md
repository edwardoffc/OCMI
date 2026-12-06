# OCMI

**Ready to work on Windows.** Version 0.1.6 adds a shared format for optional add-ons, including Product Design and Figma, and keeps verified home and project updates.

To set up a published version, give your agent this prompt:

```text
Install OCMI following:
https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md
```

If no suitable published release can be verified, the agent must report that and stop.

On Windows, home setup and updates, project setup and updates, and add-on commands use PowerShell 7 (`pwsh.exe`). The agent checks that it starts before writing to your OCMI home.

The usual assignment is the next task bundle in the project plan. When a result, decision or next step changes, the agent updates the relevant record and checks that the next chat can pick up from it. Repeating a check with the same outcome leaves current records untouched. After accepting the bundle, the agent offers a short prompt for a fresh chat. You choose whether to switch.

For personal work, open `00_OCMI_Sync` or the specific topic or project folder in Codex. Conversation topics keep facts and a next step. Personal projects live under `personal/10-projects/` and have their own plan and current work. The agent selects the destination before creating files.

Agents use suitable available skills and optional plugins. They add an AI-assistance label only when you explicitly ask. Independent tasks can run in parallel. The main agent chooses the model and effort and checks the integrated result. After an interruption, work resumes from the saved assignment and its current authority.

Agents use task-scoped tools under existing permissions. Before taking over the entire desktop or shared mouse or keyboard input, the agent describes the specific action and waits for your separate, explicit approval for that step. The agent returns control when the approved step ends.

The coordinator helps with shared setup, optional ToolData and add-on management for the selected home or project. Enable Product Design and Figma for a project to use its mapping, scenario, interface and prototype workflows. The official Figma plugin provides canvas access where available. Machine facts stay separate. Cloud sync and client settings remain your choice.

Enable Application Architecture and Data for a project when you need to design or verify architecture, contracts, data changes or test performance.

The home and project checks report which components passed and give the exact paths that need attention. To set up or update an existing project, name the project and ask the agent to use the verified release and confirm the resulting installation. [Project update instructions](https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md#prepare-or-adopt-only-a-requested-projecttopic)

Agent reference: [bootstrap](docs/BOOTSTRAP.md), [project template](templates/project/AGENTS.md), [memory guide](docs/agent-memory.md), [coordinator guidance](docs/COORDINATOR.md). [Russian instructions](README.ru.md) are also available.

The installed home contains `instructions/`, shared workflows in `skills/` and `00_OCMI_Sync/` for coordination and optional personal memory. `LOCAL.md` keeps machine facts. Delivery files and backups stay outside the home. Every adopted project has the same release-owned layer in `.ocmi/system/`. Project plans, state, local guidance and source stay with the project.

Projects have a short README.md and compact docs/ for people: usage/setup and useful specialist onboarding or architecture. These documents are maintained when behavior changes; .ocmi/memory/ stays separate as the agent's working memory.
