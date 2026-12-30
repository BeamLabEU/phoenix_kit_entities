# PR #65 review: add Ukrainian (uk) translation

- **Author:** timujinne
- **State when reviewed:** open, head `a8481ad`, based on the current `main` (`bcbc880`)
- **Reviewer:** Claude, 2026-12-30

No defects found in the change; it can be merged as it is. One gap beside it
was fixed on `main`.

## What was checked

- **The catalogue is complete and well formed.** 586 entries, the same msgids
  and flags as `default.pot`; no fuzzy or empty entry, no Russian letters, no
  word mixing Cyrillic and Latin, end punctuation as in the msgids. The plural
  header is equivalent to the one `ru` uses.
- **Every msgstr was read against its msgid.** Terms are consistent (entity =
  сутність, record = запис, field = поле), the plural forms agree with their
  verbs, and strings that quote another control quote its real Ukrainian
  caption ("Browse", "Add Option", the sitemap checkbox). The 15 entries equal
  to English are placeholders, symbols and names (`Slug`, `URL`, `Email`, …).
- **Wording against core's `uk` catalogue.** Of the msgids both have, a few are
  worded differently, all harmlessly ("Rejected" is a counter here, "Options"
  are the choices of a field, "Business" is translated only here, "must be a
  valid email address" says "email" as the rest of this catalogue does).
- **Nothing in `lib/` lists the shipped locales**, and core maps `uk` already,
  so no code change is needed. `priv` is in the Hex package's `files:`.
- **Tests.** Full suite on the PR head: 1887 tests, 0 failures, 1 skipped. The
  two `SchemaOwnerGuardWiringTest` tests that could not run for the author pass
  here. `mix precommit` passes on the PR head with the fix below applied.

Not checked: the pages in a browser, so not how the longer labels wrap.

## Findings

### IMPROVEMENT - MEDIUM: only `uk` was guarded against a missing string (fixed on `main`)

`uk_locale_test.exs` compares `uk` with `default.pot`, but `en`, `et` and `ru`
are full catalogues too and nothing compared them: a string added to `uk` alone
would pass the suite and render in English for Estonian and Russian.

Fixed in `gettext_catalogue_test.exs`: `en`, `et` and `ru` must carry exactly
the msgids of `default.pot` (all three already do). `de` and `fr` stay out, as
they are partial on purpose. The test is separate from the lines the PR
changes, so the two merge without a conflict.

### NITPICK: `AGENTS.md` names only `uk` as required to be complete (not fixed)

The PR's sentence "`uk` must carry every msgid of `default.pot`" is now true of
`en`, `et` and `ru` as well. Editing that paragraph on `main` would conflict
with the PR; reword it after the merge.
