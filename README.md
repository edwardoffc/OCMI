# OCMI

**Ready to work on Windows.** Version 0.1.2 provides plain-file memory templates for code and non-code projects.

To set up a published version, give your agent this prompt:

```text
Install OCMI following:
https://github.com/edwardoffc/OCMI/blob/main/docs/BOOTSTRAP.md
```

If no suitable published release can be verified, the agent must report that and stop.

Keep project goals, decisions and current work with the project. Optional personal topics stay separate in 00_OCMI_Sync. Use one chat for an agreed task. Once the task is complete, checked, and recorded, the agent may suggest a fresh chat with a short continuation prompt. You can stay in the same chat. Optional installed plugins can help with specialist work; the base workflow works without them.

Agents choose available skills suited to finished text, code, or interface work. They add an AI-assistance label only if you explicitly ask. When delegating, the main agent chooses the model and effort for the task and checks the combined result. After an interruption, the agent picks up the current authorized task from the saved state.

The coordinator helps with shared setup and offers optional ToolData after installation. Machine facts stay separate; cloud sync and client settings remain your choice.

Agent reference: [bootstrap](docs/BOOTSTRAP.md), [project template](templates/project/AGENTS.md), [memory guide](docs/agent-memory.md), [coordinator guidance](docs/COORDINATOR.md). [Russian instructions](README.ru.md) are also available.

The installed home contains instructions/, two optional shared skill sources in skills/, and 00_OCMI_Sync/{coordinator,personal}. Root AGENTS.md starts the coordinator and root LOCAL.md keeps machine facts. Delivery/backup files remain outside home. Projects use AGENTS.md, .ocmi/memory/ and .ocmi/skills/; real adoption is a separately selected preserving task.

Projects have a short README.md and compact docs/ for people: usage/setup and useful specialist onboarding or architecture. These documents are maintained when behavior changes; .ocmi/memory/ stays separate as the agent's working memory.
