# OCMI

**Ready to work on Windows.** Version 0.1.4 provides plain-file memory templates for code and non-code projects.

To set up a published version, give your agent this prompt:

```text
Install OCMI following:
https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md
```

If no suitable published release can be verified, the agent must report that and stop.

Keep the plan and current work with the project. The usual assignment is the next task bundle in the plan. The agent works through its tasks and checks, then offers a fresh chat with a short prompt once the shared result is verified and recorded. You choose whether to switch.

For personal work, open `00_OCMI_Sync` or the specific topic or project folder in Codex. Conversation topics keep facts and a next step. Personal projects live under `personal/10-projects/` and have their own plan and current work. The agent selects the destination before creating files.

Agents use suitable available skills and optional plugins. They add an AI-assistance label only when you explicitly ask. Independent tasks can run in parallel. The main agent chooses the model and effort and checks the integrated result. After an interruption, work resumes from the saved assignment and its current authority.

The coordinator helps with shared setup and offers optional ToolData after installation. Machine facts stay separate; cloud sync and client settings remain your choice.

The home update procedure reports which installed components passed and gives the exact paths that still need attention. Run the check from the verified release as described in Bootstrap.

Agent reference: [bootstrap](docs/BOOTSTRAP.md), [project template](templates/project/AGENTS.md), [memory guide](docs/agent-memory.md), [coordinator guidance](docs/COORDINATOR.md). [Russian instructions](README.ru.md) are also available.

The installed home contains `instructions/`, two optional shared skill sources in `skills/`, and `00_OCMI_Sync/` for coordination and optional personal memory. The root `AGENTS.md` points to the entry for the requested work and `LOCAL.md` keeps machine facts. Delivery files and backups remain outside the home. Projects use `AGENTS.md`, `.ocmi/memory/` and optional `.ocmi/skills/`. You can choose to adopt an existing project and keep its current work and history.

Projects have a short README.md and compact docs/ for people: usage/setup and useful specialist onboarding or architecture. These documents are maintained when behavior changes; .ocmi/memory/ stays separate as the agent's working memory.
