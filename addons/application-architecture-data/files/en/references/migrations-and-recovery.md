# Migrations and recovery

Use the project's migration tool and record the supported starting versions, target schema and application versions that will read or write during the change. Include background jobs and importers in that inventory. Read the migration for the actual database engine and version. Identify which data must survive, how existing values map to the new shape and what happens to empty, duplicate or invalid values.

## Keep deployed versions compatible

When versions overlap, first expand the schema with additive changes so old and new readers and writers can coexist. Backfill older records under a defined conversion rule. If writes continue during the backfill, account for updates made while it runs and define how to resume safely after interruption. Verify completeness and consistency before switching readers to the new format. Remove the old shape only after its readers and writers have retired and the agreed rollback window has closed. Estimate lock time and the cost of scanning or rewriting large tables on representative data. [Expand and contract with Prisma](https://www.prisma.io/docs/guides/database/data-migration)

## Prove the recovery path

Choose when application rollback is safe, when a forward fix preserves newer writes and when data recovery requires a restore. Record who makes that decision, the cutoff for rollback and the acceptable downtime and data loss. Use the engine or hosting provider's supported backup and restore procedure. Rehearse on an isolated target with synthetic or approved representative data, including historical shapes and material edge cases.

Run the migration from the supported starting state using the same tool as the deployment. Check old and new data through the applicable app versions and verify totals, constraints and critical reads and writes. Exercise interruption and retry when the migration can be resumed. Restore a backup to a separate target, open it with the intended application version and verify recovered records and recovery time. Record the evidence and any edges that remain unverified. [PostgreSQL backup and restore](https://www.postgresql.org/docs/current/backup.html), [SQLite backup](https://www.sqlite.org/backup.html)
