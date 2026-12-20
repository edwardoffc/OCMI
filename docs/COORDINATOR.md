# Project overview

Change overview access only on a separate request from the owner. In PowerShell from the home folder, use the registered project path and ID. To revoke access run `./base/tools/Invoke-OcmiRegistry.ps1 -Mode SetOverview -HomePath $root -ProjectPath $project -ProjectId $id -Overview:$false`. Revocation works on this device even when the project is offline. To grant access use `-Overview:$true` with a verified project. Check `overview` in the result.

Verify the selected home and follow its installed `base/COORDINATOR.md`. Personal storage is optional. Check only projects with overview permission. Report the current item, stop owner or missing check. An overview starts no work.

Keep each queue with its project. Overview access grants no permission to transfer files or open the personal profile. Local rules take precedence over common preferences. See [setup](BOOTSTRAP.md).
