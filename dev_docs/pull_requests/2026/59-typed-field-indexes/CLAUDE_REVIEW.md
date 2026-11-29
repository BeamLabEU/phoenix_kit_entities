# PR #59 review (Claude)

Reviewed the field-index code as it stands on `main` at `063ffa7` (the PR plus
its review fixes): `FieldIndexes`, `FieldQuery`, `FieldIndexRepairWorker`, the
V2 migration step, the entity write-path hooks, the importer and the field
modal. Part of a sweep of everything since the 0.8.0 Hex release.

- **BUG - HIGH.** `phoenix_kit_entities_try_date` was PL/pgSQL with an
  `EXCEPTION` block, declared `PARALLEL SAFE`. The block opens a
  subtransaction, and Postgres before 17 refuses one during a parallel
  operation ("cannot start subtransactions during a parallel operation").
  That covers a parallel scan filtering on a date field and the parallel
  build of a date index on a table large enough to get workers, which is the
  table the index is for. The Postgres 16 documentation lists exactly this
  case as one that must be `PARALLEL UNSAFE`. Not reproducible on the local
  Postgres 18.4, which lifted the restriction in 17. **Fixed**: the function
  is plain SQL that validates the calendar date with arithmetic (same
  results, and no subtransaction per row); the chain is V3 so a database
  stamped at 2 gets the new body.
- **BUG - MEDIUM.** `mix phoenix_kit_entities.import` left the index sync to
  the importer's background task, and a mix task's VM stops when `run/1`
  returns. An import that added an indexed field cut
  `CREATE INDEX CONCURRENTLY` off mid-build, leaving an INVALID index until
  the daily repair (or no index at all, on a host without Oban running).
  **Fixed**: the task switches the background sync off for its run and calls
  `FieldIndexes.sync_all/1` before returning. A host on
  `field_indexes: :manual` and a dry run are left alone.
- **BUG - MEDIUM (test).** "the planner uses the field's index" failed on
  every run against Postgres 18.4, before any change of mine: on three rows
  the `(entity_uuid, position)` index costs the same as the field's and also
  serves the default order, so the planner took it. The sibling test already
  drops that index for this reason. **Fixed** the same way.
- **IMPROVEMENT - MEDIUM.** `FieldQuery` answered `{:invalid_operator, key,
  op}` for a valid operator with a value of the wrong shape (`:between`
  without a `{low, high}`, `:in` without a list), and a `nil` compared as
  text became `""`, matching records with an empty string. **Fixed**: both
  are `{:invalid_value, key}`.
- **NITPICK, not changed.** `sync_all/1` without `repair_only` stops at the
  first entity that fails, where the repair goes on. It is the operator's
  explicit call and the error says which statement failed, so it stays.

Checked and found sound: the advisory-lock loop and its in-transaction
single try, the definition being re-read under the lock, index discovery
scoped to the data table, key quoting with the
`standard_conforming_strings` check, the plain-DDL fallback (it works in the
sandbox because each query runs in a savepoint), and the core floor: 3.7.0
already declares `oban_crons/0`.
