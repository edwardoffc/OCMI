# OCMI source — agent entry

OCMI 0.1.6 provides plain-file project memory, shared skills, verified updates, and optional add-ons on Windows. Verify the selected release through bootstrap before installing it.

- Installer/source adoption: read [docs/BOOTSTRAP.md](docs/BOOTSTRAP.md), or [Russian bootstrap](locales/ru/docs/BOOTSTRAP.md), before copying. It owns release verification, exact home/copy layout, preserving merges and coordinator startup.
- Coordinator work: [docs/COORDINATOR.md](docs/COORDINATOR.md) and [coordinator template](templates/coordinator/AGENTS.md).
- Project memory: [project entry](templates/project/AGENTS.md) and [agent memory meanings](docs/agent-memory.md). Read only relevant topics.
- Personal memory: use the [personal topics and projects guide](docs/agent-memory.md#personal-topics-and-projects), the [shared entry](templates/sync/AGENTS.md) and the [personal entry](templates/personal-root/AGENTS.md) when preparing a home. A selected conversation uses the [topic template](templates/personal/AGENTS.md). Personal projects use the ordinary project template.
- People: [README.md](README.md) or [README.ru.md](README.ru.md).
- Shared quality guidance: [EN](skills/README.md) or [RU](locales/ru/skills/README.md).
- Before taking over the desktop or shared mouse or keyboard input, explain the specific step and get separate explicit user approval. Follow [desktop control](docs/agent-memory.md#desktop-control) and return control when the step ends.

Use the current task's selected home/project and authority. Do not initialize machine state, import global skills or resume old work because an entry was opened. Actual host inventory and supported settings determine available skills/plugins; arbitrary folders are not automatically discovered. The base file workflow needs no optional plugin.

The installed root entry comes from the selected `templates/home/AGENTS.md` and points to the relevant routine or procedure. Obtain this source kit and future project templates from a verified delivery staged for the operation outside the active home. Choose one language for optional common skills from `skills/` or `locales/ru/skills/`.
