# PR #66 review: use core's shared pieces (migration reader and components)

- **Author:** mdon
- **State when reviewed:** open, head `0daf609`; merged into `main` with PR #65
  on 2026-12-31. It carries PR #67, which was closed in its favour.
- **Reviewer:** Claude, 2026-12-31, on core 3.15.0 from Hex

The swaps are correct and the floor they need (3.15.0) is released. One gap in
the new dialogs was fixed, and code that the new floor made unnecessary was
removed. The merge conflicted in `mix.lock` only; `main`'s newer `mdex` 0.16.2
was kept.

## What was checked

- **The version reader.** Core's `ModuleChain` gives the old reader's answer
  for every marker form, and raises where the old one answered `0`. Core's
  update and status tasks report a raising coordinator as unreadable.
- **Sortable rows.** The ids, events, item and handle selectors and
  `data-sortable-hide-source` are what the hand-written markup had. The records
  `<tbody>` now keeps its id when no entity is selected and only gains
  `phx-hook` when one is: the locked LiveView (1.2.18) mounts a hook that
  appears on an existing element and destroys one that goes away.
- **Dialogs.** Neither is nested in another form, their close events are
  accepted in every state (a refused one would let the dialog reopen), and
  nothing else on the page opens over them.
- **Badges and tiles.** Every badge passes its own label and colour, so
  statuses core does not know (`trashed`) are unaffected.
- **Tests and gate:** see the end.

Not checked: the pages in a browser, so not the look of the dialogs and tiles,
nor Esc in a real one.

## Findings

### IMPROVEMENT - MEDIUM: Esc could discard choices made without typing (fixed)

Both dialogs now close on Esc, which neither did before. Core's guard against
losing unsaved data hears only input in a form with `phx-submit`. The import
dialog has none, so one Esc dropped every per-record choice; in the field
editor the same went for a removed option or a generated key.

Fixed with the component's `unsaved` attribute: the import dialog compares the
choices with the defaults it opened with, the field editor compares the draft
with the one it opened with. The first Esc is refused, a second one closes.

### IMPROVEMENT - MEDIUM: the constraint guard and marker SQL were still local copies (fixed)

The PR moved the reader to `ModuleChain` and prepared the test for its
`DO $pk_guard$` block, but `migrations.ex` kept its own `constraint_guard/4` and
built the marker comment by hand. Both now come from `ModuleChain`. The objects
and the marker are the same, so V1 is unchanged in effect.

### IMPROVEMENT - MEDIUM: nothing tested the reason for the change (fixed)

No test covered a catalog that cannot be read. One now asserts that
`migrated_version_runtime/1` raises `UnreadableError` for it.

### NITPICK: AGENTS.md described the old reader and floor (fixed)

It still said the reader rescues and catches `:exit`, and that 0.11.0 was built
against 3.15.0 (it was 3.14.1).

### NITPICK: an upper-case schema prefix is refused now (not changed)

Core's prefix rules are lower case only. Core's own install refuses such a
prefix too, so no working install has one.

## Removed because the floor is 3.15.0

- `Web.CoreLabels`: `wrap_label` is passed to `<.translatable_field>` directly
  (this closes the open point of PR #63).
- `live_debounce/0` in `Web.DataForm`: `debounce` is a declared attribute.
- `entities_children/1`: core passes the locale to the two-argument callback,
  which `admin_tabs/0` now names. It was public, so the release notes should
  mention it.
- The advice in `AGENTS.md` to feature-detect `PhoenixKitWeb.CSP.nonce/1`.

## PRs #61 to #64 on core 3.15.0

Merged and reviewed before; run again on the new core. Nothing in its changelog
breaks them. The caption wrapping of #63, skipped until now, runs and passes.

## Tests and gate

Full suite with both PRs merged and the fixes applied: 1902 tests, 0 failures.
A source-matching test of `label_wrap_test.exs` was then replaced by checks on
the rendered captions, and that file passes. `mix precommit` passes. The eight
`SchemaOwnerGuard` tests that failed for the author pass here.
