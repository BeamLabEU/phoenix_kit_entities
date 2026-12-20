# Release 0.10.0 review — Claude (2026-12-20)

Written by the agent that prepared the release, for re-checking by others.
Range reviewed: `v0.9.0..HEAD` (10 commits, PR #60 plus follow-ups and two
lock refreshes), then the release commit itself.

## What the release commit changes

| File | Change |
|---|---|
| `mix.exs` | `@version` 0.9.0 → 0.10.0; core pin `>= 3.7.0 and < 4.0.0` → `>= 3.13.0 and < 4.0.0` (comment says why) |
| `test/core_pin_conformance_test.exs` | `@must_admit` now 3.13.0, 3.13.1, 3.14.0, 3.99.9; `@must_reject` adds 3.7.0 and 3.12.9; moduledoc and messages say 3.13.0 |
| `AGENTS.md` (`CLAUDE.md` is the same file) | "Depends on" and the pin landmine name 3.13.0 |
| `CHANGELOG.md` | `## 0.10.0 - 2026-12-20` entry |
| `dev_docs/release_reviews/0.10.0/CLAUDE_REVIEW.md` | this review (first committed as `dev_docs/2026-12-20-release-0.10.0-report.md`, moved by the dev_docs reorganisation below) |

`mix.lock` was already on `phoenix_kit` 3.13.0 (commit `975c952`), so
`mix deps.get` changed nothing.

Left as is on purpose: `public_form_turnstile.ex`, `OVERVIEW.md` and
`DEEP_DIVE.md` say Turnstile needs "core 3.7.0+". That is still true about the
API, and the floor is now above it.

## Why 3.13.0

The maintainer asked for it. The code needs no 3.13-only API. The parts most
tied to newer cores are `Routes.path/2` turning a full dialect such as
`"en-US"` into its URL segment, and `PhoenixKit.Utils.Date.format_date_with_user_format/1`
in the site's time zone, both used by `Web.ProjectDataLive`. The suite is run
only against the locked 3.13.0, so a floor below the tested core would promise
something nobody checked.

## Review of the changes since v0.9.0

The `Fixed` section of the CHANGELOG lists each item. What I checked and what I
found:

1. **`Hooks.left_published?/2`** (data navigator, data form, entity form
   spectators). It compares the status the page holds with the stored status.
   Checked that each caller updates its held entity on the non-redirect path:
   the navigator assigns `:selected_entity`, the data form
   `refresh_entity_assignment/2` assigns `:entity`, and the entity form
   `refresh_entity_state/2` assigns `:entity`. So the next comparison is not
   made against a stale status. In the entity form only spectators reach this
   path (the lock owner returns early). A spectator's socket entity takes only
   `settings` from remote form state, never `status`, so an unsaved status
   change cannot trigger a false "unpublished" redirect. The navigator with no
   selected entity gets `nil`, which falls to `false`. **OK.**
2. **`Hooks.unavailable_entity_message/1`** has one msgid for archived and one
   for every other case. Both are in all five catalogues. **OK.**
3. **`Errors.message({:requires_options, type})`** now uses
   `FieldTypes.label_for/1`. That function has a catch-all binary clause, so
   an unknown type cannot raise. **OK.**
4. **`EntitiesSettings` enable/disable failure flash.** The `{:error, reason}`
   from `Settings.update_boolean_setting_with_module/3` is a changeset;
   `Errors.message/1` has an `%Ecto.Changeset{}` clause and a catch-all.
   **OK.**
5. **`DataNavigator.preview_text/1`.** The `true`/`false` clauses come before
   the `is_atom` clause; `nil` still renders `""`. **OK.**
6. **`Web.ProjectDataLive`:**
   - The locale is written only when `connected?/1`, so the host page's
     process is never touched. `process_locale?/0` reads the process-dict keys
     Gettext uses (`Gettext` and each backend module). **OK.**
   - `lang:` gets the session value, which may be a full dialect. Entity
     lookups normalise through `DialectMapper.extract_base/1`, and
     `Routes.path/2` accepts dialects in core 3.13. **OK.**
   - **Not changed, noted:** it still queries in `mount/3`. A LiveView embedded
     with `live_render` has no `handle_params/3`, so this is the only place it
     can load. The queries run twice (static and connected), as they did
     before this range. It also loads every record of the entity to count
     them, then keeps the first `@records_limit`. That is also older than this
     range. Fixing it needs a count query (`EntityData` has none scoped this
     way today). Candidate for a follow-up, not a release blocker.
7. **`Entities` list** passes `label={Relations.status_label(...)}` to core's
   `status_badge`. `status_label/1` has a fallback for unknown statuses.
   **OK.**
8. **Test support** (`LiveCase.with_gettext_locale/2`, `Test.Hooks`): affects
   tests only, and is not shipped (`elixirc_paths` for `:test` only).
9. **Sanitizer test** (`0fef271`): it now matches `display:none` without
   whitespace, which is what MDEx 0.15 outputs. The allow-list copy it pins
   did not change.

I found no new defects in this range, so the release commit contains no code
fixes, only the pin, the version and the docs. The PR #60 review and its
follow-up are in `dev_docs/pull_requests/2026/60-entity-list-status-label/`.

## Gate (run on the release tree)

- `mix deps.get`: lock unchanged, `phoenix_kit` 3.13.0.
- `mix test`: **1767 tests, 0 failures (2 excluded)**, with the database
  reachable, so the `:integration` tests ran. The excluded ones are the
  `:needs_unreleased_core` tests in `entity_data_created_by_test.exs`, which
  are always excluded (see the AGENTS.md TODO).
- `mix precommit`: clean. That covers compile `--warnings-as-errors`, format,
  `credo --strict`, dialyzer, `deps.unlock --check-unused`, `hex.audit`, and
  `test.js` (16 of 16).
- The re-run after the version bump of `test/phoenix_kit_entities_test.exs`
  and `test/core_pin_conformance_test.exs` (`version/0` against `mix.exs`, and
  the new pin) is green.

## How to re-check

```bash
git show --stat HEAD                       # the release commit
mix test test/core_pin_conformance_test.exs test/phoenix_kit_entities_test.exs
mix precommit
mix hex.build                              # package contents and the 3.13.0 requirement
git diff v0.9.0..v0.10.0 -- lib            # the reviewed code range (after tagging)
```

## Release state

- Release commit `Bump version to 0.10.0` is on `main` and pushed to
  `origin/main`.
- **Not yet done:** `mix hex.publish --yes`, then the `v0.10.0` tag (the form
  of `v0.9.0`) and its push, then `gh release create v0.10.0` if the repo uses
  GitHub releases (check with `gh release list`). The order is push → publish
  → tag, per AGENTS.md. A tag must never come before a successful publish.

## Addendum: dev_docs reorganisation (after the release commit)

A follow-up commit adopts core's `dev_docs` layout (`AGENTS.md` → "dev_docs",
`dev_docs/README.md`). The only shipped file it touches is the comment in
`lib/phoenix_kit_entities/presence_helpers.ex` that cites a moved path, so the
package contents for 0.10.0 are otherwise unchanged. Moves (all `git mv`, with
links updated):

| From | To |
|---|---|
| `2026-12-20-release-0.10.0-report.md` | `release_reviews/0.10.0/CLAUDE_REVIEW.md` |
| `2026-09-27-relations-codex-review.md` | `release_reviews/0.5.0/CODEX_REVIEW.md` |
| `2026-09-27-relations-follow-up.md` | `release_reviews/0.5.0/FOLLOW_UP.md` |
| `2026-09-27-relations-review-repro.exs` | `release_reviews/0.5.0/review_repro.exs` |
| `2026-09-27-relations-handoff.md` | `handoffs/2026-09-27-relations.md` |
| `2026-08-28-quality-sweep.md` | `audits/2026-08-28-quality-sweep-audit.md` |
| `quality-sweep-baselines/2026-04-25/{TRIAGE,DELTA_AUDIT}.md` + PNGs | `audits/2026-04-25-quality-sweep/` (PNGs under `screenshots/`) |
| `pull_requests/2026/0e84bab-multilang-data-form-flattening/` (a direct commit, not a PR) | `reviews/2026-07-29-multilang-data-form-flattening/` |
| `guides/entity-data-lifecycle.md` | `guides/2026-09-08-entity-data-lifecycle.md` |

Also fixed: a broken link in `TRIAGE.md` that pointed at a local agent memory note.
To check: `git grep -n` for any of the old paths should only find this table
and old CHANGELOG entries.
