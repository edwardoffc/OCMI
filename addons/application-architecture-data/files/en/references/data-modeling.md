# Data modeling and storage

Start with the records the application owns. For each record, identify its source of truth, who can read and write it, and how it is created, retained and deleted. Distinguish authoritative records from copies, derived views, caches and exports. List the queries and writes the application must support, including filters, sort order, reporting and bulk changes. Estimate data volume, growth, write concurrency and acceptable latency from the expected workload.

## Preserve domain rules

Model stable identifiers, relationships, required values and legal state changes. State what must remain true if two requests arrive together or a write fails partway through. Use storage constraints for rules the engine can enforce, such as uniqueness and referential integrity. Group writes that must succeed together inside a transaction and verify its concurrency behavior. For monetary values, specify currency, precision, scale and rounding. Use an exact decimal representation or integer minor units where the currency rules and numeric range permit it. Check the entire path from input through calculations and persistence to export.

## Choose storage from the workload

- Use files when one owner can manage simple whole-document reads and writes. Verify interrupted writes, locking and recovery where they matter.
- Consider SQLite for an embedded relational store with transactions and queries, such as a desktop app or device database. Check concurrent write demands and where clients open the file. [SQLite storage guidance](https://www.sqlite.org/whentouse.html)
- Consider a client-server database such as PostgreSQL for shared access, concurrent writers and centralized controls. Where the project uses managed PostgreSQL, check the provider's supported engine version, access controls and recovery options. [Supabase database](https://supabase.com/docs/guides/database/overview), [Azure Database for PostgreSQL](https://learn.microsoft.com/en-us/azure/postgresql/overview)

Use the official manual for the deployed database version and consult provider guidance where applicable. For PostgreSQL, consult Supabase rules for schema, queries and operations, and Microsoft’s focused references for advanced indexing, query plans, pooling or replication. [PostgreSQL versioned manuals](https://www.postgresql.org/docs/) · [Supabase Postgres skill](https://github.com/supabase/agent-skills/blob/main/skills/supabase-postgres-best-practices/SKILL.md) · [Microsoft Postgres skills](https://github.com/microsoft/postgres-skills)

Justify each new index with a real query, representative data and a plan or measurement. Include write and storage costs. Verify constraints, contested writes and critical queries through the application’s ordinary entry points.
