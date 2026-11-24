# OCMI

**Ready to work on Windows.** Version 0.1.3 provides plain-file memory templates for code and non-code projects.

To set up a published version, give your agent this prompt:

```text
Install OCMI following:
https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md
```

If no suitable published release can be verified, the agent must report that and stop.

Keep the plan and current work with the project. The usual assignment is the next task bundle in the plan. The agent works through its tasks and checks, then offers a fresh chat with a short prompt once the shared result is verified and recorded. You choose whether to switch. Optional personal topics stay in `00_OCMI_Sync`.

Agents use suitable available skills and optional plugins. They add an AI-assistance label only when you explicitly ask. Independent tasks can run in parallel. The main agent chooses the model and effort and checks the integrated result. After an interruption, work resumes from the saved assignment and its current authority.

The coordinator helps with shared setup and offers optional ToolData after installation. Machine facts stay separate; cloud sync and client settings remain your choice.

Agent reference: [bootstrap](docs/BOOTSTRAP.md), [project template](templates/project/AGENTS.md), [memory guide](docs/agent-memory.md), [coordinator guidance](docs/COORDINATOR.md). [Russian instructions](README.ru.md) are also available.

The installed home contains instructions/, two optional shared skill sources in skills/, and 00_OCMI_Sync/{coordinator,personal}. Root AGENTS.md points to the entry for the requested work and root LOCAL.md keeps machine facts. Delivery files and backups remain outside home. Projects use AGENTS.md, .ocmi/memory/ and .ocmi/skills/. Adopting a project is a separately selected preserving task.

Projects have a short README.md and compact docs/ for people: usage/setup and useful specialist onboarding or architecture. These documents are maintained when behavior changes; .ocmi/memory/ stays separate as the agent's working memory.
