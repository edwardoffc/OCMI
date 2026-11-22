# OCMI source — agent entry

OCMI 0.1.2 provides plain-file templates for project memory and everyday agent work on Windows. Source version alone does not establish publication or installation; verify the selected release through bootstrap.

- Installer/source adoption: read [docs/BOOTSTRAP.md](docs/BOOTSTRAP.md), or [Russian bootstrap](locales/ru/docs/BOOTSTRAP.md), before copying. It owns release verification, exact home/copy layout, preserving merges and coordinator startup.
- Coordinator work: [docs/COORDINATOR.md](docs/COORDINATOR.md) and [coordinator template](templates/coordinator/AGENTS.md).
- Project memory: [project entry](templates/project/AGENTS.md) and [agent memory meanings](docs/agent-memory.md). Read only relevant topics.
- Personal memory: [personal topic entry](templates/personal/AGENTS.md), copied only into the requested 00_OCMI_Sync/personal/{topic}/.
- People: [README.md](README.md) or [README.ru.md](README.ru.md).

Use the current task's selected home/project and authority. Do not initialize machine state, import global skills or resume old work because an entry was opened. Actual host inventory and supported settings determine available skills/plugins; arbitrary folders are not automatically discovered. The base file workflow needs no optional plugin.

This is the distribution entry. The installed root entry is selected templates/home/AGENTS.md: it reads instructions/, 00_OCMI_Sync/coordinator and root LOCAL.md. Keep this source kit and future project templates in the qualified external delivery, outside the active home. Selected optional common skills live in skills/ (Russian bodies in locales/ru/skills/); the home installer chooses one language.
