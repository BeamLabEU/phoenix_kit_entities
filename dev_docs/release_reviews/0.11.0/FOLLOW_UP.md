# Release 0.11.0 follow-up (Claude, 2026-12-28)

Answers `VIBE_REVIEW.md`. Its commit, `c5b8130`, was read in full. Its fixes are
accepted, except that two of them brought a regression, fixed in the commit that
adds this file.

| Fix in `c5b8130` | Regression | Now |
|---|---|---|
| Catchall index route detected | Every one-param root route (`/:locale`, `/:slug`, `/:username`) matched, so each eligible entity got a sitemap index URL such as `/product` that the site may not serve | Only `/:entity_name` counts; other hosts set `sitemap_index_path` |
| `max_length` counts codepoints | A browser posts a line break as CRLF, two codepoints, but its `maxlength` counts one: a multi-line value at the limit was refused | CRLF counts as one |

Both were reproduced before the fix and have a test.

## Open, not blockers

- The review's own seven open findings are unchanged. Findings 1 (Required cannot
  be unticked) and 2 (visitor-typed titles in the activity log) deserve the next
  release: the first is a visible bug, the second breaks the PII rule in
  `AGENTS.md`.
- **Same-slug records in a file without uuids** (exported before 0.11.0): the
  second one is created again on every `:overwrite` import, since nothing
  identifies it. Files exported by 0.11.0 carry uuids and converge.
- `verify_import_links/2` takes no lock on the linked rows, unlike the check it
  replaced. A target hard-deleted during an import can leave a dangling link;
  reads skip those.

## Checks

`mix test` in four partitions: 1840 tests, 0 failures. `mix precommit` passes.
