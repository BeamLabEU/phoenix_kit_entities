# PR #61 review: public forms, mirror files, lookups, record list, sitemap exclusion

- **Author:** mdon
- **State when reviewed:** open, head `d045aee`, with `main` (`3af1183`, core 3.14.1) merged in locally
- **Reviewer:** Claude, 2026-12-28

The public-form, record-list and sitemap-exclusion work holds up. The defects
are in the mirror's new uuid matching and in the shared translated-slug lookup.
All four are fixed in the commit that adds this file.

## Findings

### BUG - HIGH: the import preview did not match by uuid (fixed)

The import matches a record by uuid, then slug; `preview_import/0` still
matched by slug only. A record renamed since the export, or one without a slug,
was previewed as NEW. The import modal pre-selects NEW records with
`:overwrite`, so accepting the defaults overwrote the local record under a
"NEW" badge. `--dry-run` was wrong the same way.

Fix: both go through `existing_record/3`. An existing slug-less record keeps the
`new-<index>` key that `import_selected/1` looks up. The comparison also counts
`position`, which an overwrite now applies.

### BUG - HIGH: two file records could be written into one row (fixed)

File: `U1` renamed from `b` to `a`, and a new `U2` with slug `b`. Database: `U1`
still at `b`. `U1` matched by uuid, `U2` matched the same row by slug: the second
write replaced the first, and `U2` was never created.

Fix: a local record that the file names by uuid is never matched by slug. The
uuid lookup for matching is now one query per file instead of one per record.

Accepted limit: if `U1` is skipped while `U2` is imported, both hold slug `b`
until `U1` is imported too. Nothing enforces slug uniqueness, and
`get_by_slug/3` returns the oldest; no record is lost.

### BUG - MEDIUM: overwrite cleared the slug of a slug-less file record (fixed)

Creating such a record generates a slug. The next overwrite found it by uuid and
wrote the file's `nil` over it, so its public URL changed to the uuid. An
overwrite now keeps the local slug when the file has none.

### BUG - MEDIUM: the primary language could take a sibling dialect's slug (fixed)

`translated_slug/2` falls back to any key with the same base code. With primary
`en-US` (no `_slug`; its slug is `record.slug`) and an `en-GB` override,
`public_path(locale: "en-US")` and the canonical URL used the `en-GB` slug. The
fallback no longer applies to the primary language's base.

### NITPICK: not changed

- **Rename with mirroring off** deletes the old file and writes no new one, so a
  manual export of that entity is gone until the next export. The database
  still has everything, and a stale file would be offered as a new entity.
- **Route matching** (`name_candidates/1`) takes the first declared route:
  `/news/:slug` before `/new/:slug` gives an entity `new` the `/news` URL.
  Needs two entities named that way; a pattern setting on the entity overrides it.
- **Temporary mirror files** are named with `System.unique_integer/1`, unique
  per node only, and one is left behind if the VM dies mid-write. Listing
  ignores them.

### For the release notes

Entities that have or had a public form, with no saved choice, leave the sitemap
on the next build. This is deliberate
(`dev_docs/plans/2026-12-26-design-decisions.md`, EN3) but visible to hosts, so
the CHANGELOG must say it. So must `bulk_update_status/3` no longer accepting
`"trashed"` (it raises `FunctionClauseError`).

## Checks

- Six new tests; all six fail on the PR's code and pass with the fixes.
- `mix test`: 1825 tests, 0 failures (four partitions). The 8 `SchemaOwnerGuard`
  failures in the PR description do not occur here.
- `mix precommit`: passes.
