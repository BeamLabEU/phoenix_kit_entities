# Release 0.10.0 follow-up (Claude, 2026-12-21)

Answers `VIBE_REVIEW.md`. Its two commits were read and accepted, and its open
findings were checked against the code.

| Finding | Outcome |
|---|---|
| 1. Stale `:needs_unreleased_core` scaffolding | Accepted as fixed in `c4057d1`. Keeping the runtime gate is right: it asks the database, which can lag the code. |
| 2. `priv/mirror_test/` could ship | Accepted as fixed in `64ae303`. |
| 3. Entity-form redirect flash names the entity in the primary language | Open, not a blocker. Older than this range. |
| 4. `process_locale?/0` counts core's backend key | Open, not a blocker. Unreachable today. |
| 5. One uncached `date_format` read per row in the project Data tab | **Fixed** in the commit that adds this file. |

## Finding 5

This came in with this range (`format_date_with_user_format/1` replaced a plain
`Calendar.strftime/2`), and `CLAUDE_REVIEW.md` missed it. `Web.ProjectDataLive`
now reads the format and the site time zone once at mount and formats each row
with core's `format_date_with_cached_settings/2`. That helper shifts to the
site's zone only when the settings map carries `"time_zone"`, so the zone is
passed explicitly.

Tests in `project_data_live_test.exs`:

- "reads the date format once, not once per row" fails on the previous code
  (12 reads for six rows, 2 for one) and passes now.
- "a date is the site's day, not the UTC one" pins the zone.

Still open from `CLAUDE_REVIEW.md`: the tab loads every record to count them.

## After the release (2026-12-21, for the version after 0.10.0)

The items left open above are fixed in the commit that adds this section:

- **Finding 3.** The entity form still fetches the raw row; only the redirect
  message resolves the name to the viewer's language, so a translated name
  cannot reach the working copy.
- **Finding 4.** `process_locale?/0` looks only at this module's backend and
  the global key. The test that pinned the old behaviour for core's key now
  expects the session's language.
- **The record count.** The tab loads at most the 50 rows it shows and counts
  in SQL (`EntityData.count_by_entity/2`), only when the list is full.
- **Two broken references in the docs build** (`ExpectedSchema`, which is
  hidden, and the `file_references/0` callback).
