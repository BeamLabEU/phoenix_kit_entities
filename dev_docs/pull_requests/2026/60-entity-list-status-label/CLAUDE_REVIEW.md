# PR #60 review (Claude)

Reviewed the PR head `79deda2` merged onto `main` at `c82d7a0`: the status
labels on the entity list, the "another session" flash and its shared helper
in `Web.Hooks`, the field-type label in the two "requires options" errors,
the boolean preview on the record cards, the `decimal` type's label and
description, the settings switch going through `Errors.message/1`, the
project Data tab's language and dates, and the five catalogues.

The catalogues were compared entry by entry against `main`: `en`, `et` and
`ru` lose the interpolated flash and the unused `Thank you for your
submission!`, gain the two new sentences and the two `decimal` strings, and
change nothing else but the quotes around the field type; `de` and `fr` gain
24 entries each; no entry is fuzzy or empty. `status_badge`'s `label`
attribute and `Date.format_date_with_user_format/1` both exist at the core
floor (3.7.0).

- **BUG - MEDIUM.** The flash now says an entity "was unpublished in another
  session", and the three pages that show it redirected on every update of
  an entity that is not published, whatever it was before. Renaming a draft
  entity, adding a field to it, or dragging a record on its own list (the
  first drag saves the entity to flip `sort_mode`) threw the record list,
  the record form and a spectator of the entity form back to the entity list
  with a message about an unpublishing nobody did. The redirect predates the
  PR ("was draft in another session"); the rewording turned a clumsy message
  into a false one. **Fixed**: `Web.Hooks.left_published?/2` compares the
  entity the page holds with the stored one, and only leaving `published`
  redirects. A draft or archived entity that is saved again refreshes the
  page instead.
- **BUG - MEDIUM.** The project Data tab's links lost the page's language
  once the LiveView connected. `Routes.path/1` takes the language from
  core's Gettext backend; the PR sets only this module's backend in the
  connected process, so on a `/ru/…` project page the tab read Russian and
  its "New record", "Open in Entities" and record links led to the
  primary-language admin (the static render, in the host's process, had the
  prefix; the connected one dropped it). **Fixed**: the tab keeps the
  session's language and passes it to `Routes.path/2`, as the admin pages do.
- **IMPROVEMENT - MEDIUM.** The tab still named the entity, the candidate
  entities and the records in the primary language: it read them without
  `lang:`. **Fixed**: the three reads pass the session's language, as
  `Web.DataNavigator` does with `@current_locale`.
- **IMPROVEMENT - MEDIUM, not changed.** `format_date_with_user_format/1`
  reads the `date_format` setting from the database on every call (core
  caches the time zone, not the format keys), so the tab now runs one
  settings query per listed record, up to 50, on each of its two renders.
  The record list and the entity list already format their dates this way,
  and the helper is the only one that applies the site time zone and the
  viewer's format; caching the format key belongs in core.
- **NITPICK.** German `Steuersätze` (tax rates) for "rates" in the `decimal`
  description. **Fixed**: `Sätze`.
- **NITPICK.** `AGENTS.md` listed fewer `de` / `fr` admin strings than the PR
  added. **Fixed**: it names the flashes and the settings and import
  messages too.
- **NITPICK, not changed.** `process_locale?/0` in the Data tab can only be
  true in a test that calls `mount/3` directly: the connected mount of a
  nested LiveView is always a new process. It also reads the process keys
  Gettext stores a locale under. Harmless, and the hub's own helper does the
  same for its router-mounted pages.
- **NITPICK, not changed.** A refused settings switch reads "Failed to enable
  entities: a record is not valid (…)": the changeset clause of
  `Errors.message/1` is worded for imports. The page no longer crashes, and
  the detail in the brackets is the part that matters.
- **NITPICK, not changed.** The PR ran `mix gettext.extract`, which this
  repo's workflow does not use; most of the `.po` / `.pot` diff is source
  references. The result is clean (see above), so it stays.
