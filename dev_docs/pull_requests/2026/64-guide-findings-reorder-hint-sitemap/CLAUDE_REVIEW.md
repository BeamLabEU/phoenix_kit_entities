# PR #64 review: reorder hint on a filtered list, sitemap checkbox for every entity

- **Author:** mdon
- **State when reviewed:** open, head `176f09d`, checked with `main` (`ca3607c` plus the fix below) merged in locally
- **Reviewer:** Claude, 2026-12-30

Both changes do what they say. Showing the sitemap box on every entity makes
one existing toggle path unsafe; that is fixed on `main` in `1cfebd7`, which merges
with the PR without conflicts. Two small text points are left for the PR.

## Findings

### BUG - MEDIUM: ticking and unticking the box before a public form exists lists its later submissions (fixed)

The toggle stored `sitemap_exclude: false` when unticked. Enabling the public
form sets the exclusion with `Map.put_new/3`, so a stored `false` won: an admin
who clicked the box twice on an ordinary entity and enabled a public form later
got visitor submissions in the sitemap. The help text beside the box would still
say the entity "is left out by default". Before this PR the box showed only once
an entity had a public form, so the page could not lead there.

Fix (`1cfebd7`): unticking on an entity that never had a public form removes the
key. That lists its records just the same, and the default still applies when a
form is enabled. An entity that has, or had, a form still stores `false`, so a
real choice survives switching the form off and on. The new test fails without
the fix.

### NITPICK: the README still places the box in the form settings (not fixed)

"so the form settings offer …" and "the form settings say so" (README, public
forms section) are out of date once the PR merges: the box is in System Settings
for every entity. "Unticking the box saves `false`" is now true only for an
entity that has, or had, a public form. Left out of `main` because the location
is right until the PR merges.

### NITPICK: two Estonian strings call an entity "olem" (not fixed)

The catalogue mostly says "üksus", including the label and the notice of this
same box; the two new sitemap texts say "olemi" / "olem". Should be "üksuse" /
"üksus". The strings exist only in the PR.

## What was checked

- **The hint matches the handles.** `reorderable?` keeps its old condition. The
  hint shows only when a filter is what hides them: not in Trash, and not when
  fewer than two rows are shown. It sits above both the table and the card view.
- **The sitemap source honours the setting for every entity**, through the same
  `sitemap_excluded?/1` the box reads.
- **The moved box keeps its behaviour:** same id, event, read-only state and
  default notice. The event still checks the editing lock.
- **Catalogues:** the replaced msgid is gone from all of them, and the three new
  ones are in all five locales.

## Gate

Core from the Hex lock, database-backed.

- `main` with the fix: 1878 tests, 0 failures, 1 skipped; `mix precommit` passes.
- The same with the PR merged in: 1878 tests, 0 failures, 1 skipped;
  `mix precommit` passes. The `SchemaOwnerGuard` failures the PR reports did
  not occur.

Not checked: the pages in a browser.
