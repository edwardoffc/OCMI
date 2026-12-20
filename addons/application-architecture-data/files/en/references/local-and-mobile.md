# Local and mobile data

Identify which records the device owns, which the service owns and which local copies can be rebuilt. Mark unsynced edits, drafts and queued operations that the user would lose if local storage were cleared. Define the storage scope, including how records are kept apart across accounts and what happens to them on sign-out, reinstall or device transfer.

## Define offline behavior

For each relevant action, specify whether it works immediately offline, queues a change for later delivery or requires a connection. Define what the interface shows for unavailable, stale, pending, failed and conflicting data. For changes accepted offline, make the local write and durable queue entry atomic where both are needed. Use stable operation identifiers and ensure the receiver can recognize an already applied operation after a lost acknowledgement. Record the identifier with the applied change when partial failure could cause a repeat effect.

Set the rule for concurrent edits and deletes and identify who can resolve a conflict. Define ordering when one change depends on another, how retry resumes after a restart and when it stops or needs user action. Test on the supported platform with a connection lost during a write, duplicate delivery, concurrent edits, restart before synchronization and rejected changes. [Android offline-first](https://developer.android.com/topic/architecture/data-layer/offline-first), [Flutter offline-first](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)

## Preserve data through upgrades

Use the project's local migration path and the platform documentation for the shipped runtime and library versions. Test the upgrade from an existing device store with older records and unsent work. Verify that an interruption can be recovered, and that pending operations still use a format the receiving version accepts. When local data is irreplaceable, rehearse restoring it to a separate store and reopen it through the app. Where data is rebuildable, verify the rebuild and keep any unsent work intact. [Expo SQLite](https://docs.expo.dev/versions/latest/sdk/sqlite/), [Expo workflows](https://docs.expo.dev/skills/), [SQLite backup](https://www.sqlite.org/backup.html)
