# Coordination

Change overview access only on a separate request from the owner. In PowerShell from the home folder, use the registered project path and ID. To revoke access run `./base/tools/Invoke-OcmiRegistry.ps1 -Mode SetOverview -HomePath $root -ProjectPath $project -ProjectId $id -Overview:$false`. Revocation works on this device even when the project is offline. To grant access use `-Overview:$true` with a verified project. Check `overview` in the result.

Run `base/tools/Get-OcmiOverview.ps1 -HomePath $root -ProjectId $ids` for the approved IDs only. Match results to the requested projects locally. Return the status, item and suggested next check. Leave denied projects closed. Confirm a shared queue separately. Treat unavailable, stale or ambiguous records as gaps. Never include private paths, hidden notes or excerpts from another project in a summary.

Use `base/tools/Invoke-OcmiProjectScope.ps1 -HomePath $root -ProjectPath $project -ProjectId $id -Preferences` for permitted preferences. The optional files `config/preferences.json` and `.ocmi/preferences.json` contain kind preferences, schemaVersion 1, scope common or local, ownerId of the home or project, and values. Supported keys are language (en, ru), style (modern, formal, neutral) and detail (short, standard, full). Local rules take precedence. Do not open the personal profile from a work project.

Overview access never authorizes copying. With explicit authority for one ordinary document, replace Preferences with `-DestinationProject $other -DestinationId $otherId -Material $relative -Approved`. Check scope, STOP, owner and contents first. This copies one file to the same unoccupied relative name in an existing destination folder. Review interrupted output locally.

Read the [current state](../config/coordinator/STATE.md). For an authorized overview, use only permitted projects with overview enabled in the [device registry](../config/machine.json). Check their current STATE and follow the relevant PLAN link only if needed. Report gaps, owners, STOP and next steps. An overview starts no work and changes no files. Keep project queues with their projects. Personal storage is optional.
