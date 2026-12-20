# Your OCMI home

Open [AGENTS.md](AGENTS.md) here for home tasks or the connected project's own `AGENTS.md` for project work. Ask for the absolute paths of the home, project and any enabled personal store or tool directory. Keep `base/` intact and [device paths](config/machine.json) on this device. A path grants no access. Project overview, external access and tool or cache locations need separate approval.

For personal storage, set `$root` to the absolute home path. From this folder in PowerShell 7 run `./base/tools/Invoke-OcmiPersonal.ps1 -HomePath $root -Mode Open` only if enabled.

For all compatible project add-ons, follow `docs/ADDONS.md` in the verified release. Review one version per ID before changing home defaults. In the project ask “Turn Office off only here” (`OptOut`). To undo, ask to restore the previous choice (`Inherit` for the home default or `Pin` for a saved version).

For a full check, follow `docs/BOOTSTRAP.md` in the same verified release. Run its `tools/Test-OcmiInstallation.ps1` with the current language and bindings. If the status differs from `verified`, preserve the files and recovery records and review `failures` before retrying.
