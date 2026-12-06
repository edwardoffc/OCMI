# This machine — local facts

<!-- Keep outside 00_OCMI_Sync. No credentials, secrets or copied client state. Unknown is valid; invent no verification/approval. -->

## Home setup record

Keep one configuration block and preserve machine-specific notes outside it. Replace
the `home` placeholder with the selected absolute path. Use JSON escaping for Windows
backslashes, for example `D:\\OCMI`. Keep the legacy add-on fields at their defaults
in a fresh home and preserve their existing values on upgrade for migration and
recovery. For new selections, follow `instructions/ADDONS.md` in the installed home.
Record the active release by identity. Keep task staging paths in task evidence and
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

- Verified OCMI home: [absolute path]
- Selected language: [English or Russian]
- Active release: [version, tag, `sourceCommit`, archive SHA-256]
- Recovery copies and evidence: [absolute external location, owner and retention]
- Setup/adoption check: [copied scope, checks/limits; preserved originals if needed]
- ToolData after setup: [not offered yet / declined / approved path and authority]

## Actual tool/resource families — only when relevant

| Tool/resource and purpose | Actual program/data/cache paths or provider | Owner, shared/active dependencies | Approval/supported setting and verification | Keep/remove condition or pending action |
| --- | --- | --- | --- | --- |
