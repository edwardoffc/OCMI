# Tool placement and cleanup

Use the selected home's enabled ToolData binding or check the actual supported defaults. Verify the owner, authorized paths and consumers first. Avoid drive-root fallbacks. Keep overrides local to the child unless the owner requests a persistent change. Decline the affected run on unsupported settings or unexplained writes.

For controlled comparisons use PowerShell 7. Select small, quiet, approved directories in `$roots`. Include the enclosing test area to detect stray writes there. Each placement record needs Name, Owner, Mode (Binding, Default, Override or Unsupported), Configured and Effective absolute directories. Set AllowChild to true only for expected versioned subdirectories. Obtain the effective directory from the tool. For pnpm use `Get-OcmiPnpmStorePath -Executable $node -ScriptPath $pnpm -WorkingDirectory $work -Environment $child` with a complete approved environment. Even a probe may initialize caches. Include initialization in the comparison.

```powershell
. "$homePath/base/tools/OcmiPaths.ps1"
. "$homePath/base/tools/OcmiToolPlacement.ps1"
$before = Get-OcmiToolSnapshot -AuditRoots $roots -Placements $placements -AuditOwner $owner
```

Inspect Issues before proceeding. After the run read settings again, repeat the snapshot into `$after` and call `Compare-OcmiToolSnapshot $before $after`. Report changed paths, owners and exceptions. This comparison covers persistent changes within the chosen roots only.

Snapshots reject links by default. For a quiet NTFS test with one approved pnpm project and store, pass the same `-PnpmPair @{Project=$work; Store=$versionedStore}` to both snapshots after probing. Use the exact spelling of two separate Effective placements, for example the project and the reported store ending in `v11`. Include the store parent if pnpm creates it. Check the profile cache separately.

The audit records a junction under the store's `projects` folder as a single entry only when its name has 32 lowercase hexadecimal characters and its target is the exact project. It never descends through the junction. For hard links, every name must belong to the pair and at least one must be in the project's `node_modules`. Bytes count each name. Stop if the inventory fails. This option grants no cleanup permission.

For one flat directory per operation, keep an approved JSON ledger outside it. Record id, root, owner, measurement (source of observed limits), logLimitBytes, cacheLimitBytes, optional logMinAgeSeconds and cacheMinAgeSeconds, and files. Each file needs name (leaf only), kind (temp, log or cache), state (finished, active, shared, unique, blocked or unknown), owner, approved (boolean), bytes and sha256. Approval requires actual authority and verified disposability. Preserve user work. Limits apply per file, using logical bytes. An oversized cache or log must also meet its minimum age.

Run `base/tools/Invoke-OcmiHousekeeping.ps1 -Root $dir -LedgerPath $ledger -Mode Preview`. Check each proposed retirement and hold. Only when authorized, repeat with `-Mode Apply -PlanHash $preview.planHash` using the parsed preview. Preview again after a change or interruption. Reconcile logical bytes and holds, record the next check and repeat to verify no further retirement. Never treat an inventory or a filename as approval.
