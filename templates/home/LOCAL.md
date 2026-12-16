# This machine — local facts

<!-- Keep outside 00_OCMI_Sync. No credentials, secrets or copied client state. Unknown is valid; invent no verification/approval. -->

## Home setup record

Keep one configuration block and preserve machine-specific notes outside it. Replace
the `home` placeholder with the selected absolute path. Use JSON escaping for Windows
backslashes, for example `D:\\OCMI`. Keep the legacy add-on fields at their defaults
in a fresh home and preserve their existing values on upgrade for migration and
recovery. For new selections, follow `instructions/ADDONS.md` in the installed home.
Fill the single release block from verified release.json and the pinned tag. Keep task staging paths in task evidence and
put recovery copies and evidence in a separate location outside staging and the home.

<!-- ocmi-home-config -->
```json
{
  "schemaVersion": 1,
  "language": "en",
  "home": "[absolute home path]",
  "personal": "notConfigured",
  "toolData": "notConfigured",
  "toolDataPath": null
}
```
<!-- /ocmi-home-config -->

<!-- ocmi-home-release -->
```json
{
  "schemaVersion": 1,
  "version": "[version]",
  "tag": "v[version]",
  "sourceCommit": "[sourceCommit]",
  "sha256": "[sha256]"
}
```
<!-- /ocmi-home-release -->

Keep the optional placement block if a backup root is configured. Use the approved
absolute path to an existing directory for `backupRoot`. With `null`, use
`OCMI_Backups` under the existing binding of enabled ToolData.

<!-- ocmi-placement -->
```json
{
  "schemaVersion": 1,
  "backupRoot": null
}
```
<!-- /ocmi-placement -->

- Verified OCMI home: [absolute path]
- Selected language: [English or Russian]
- Recovery copies and evidence: [absolute external location, owner and retention]
- Setup/adoption check: [copied scope, checks/limits; preserved originals if needed]
- ToolData after setup: [not offered yet / declined / approved path and authority]

## Actual tool/resource families — only when relevant

| Tool/resource and purpose | Actual program/data/cache paths or provider | Owner, shared/active dependencies | Approval/supported setting and verification | Keep/remove condition or pending action |
| --- | --- | --- | --- | --- |
