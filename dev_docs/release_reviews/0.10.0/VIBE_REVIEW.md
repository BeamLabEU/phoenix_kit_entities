# Release 0.10.0 re-check — Vibe (2026-12-20)

Independent re-check of `CLAUDE_REVIEW.md` beside this file, and of the release
tree itself (`v0.9.0..HEAD`: release commit `7b8a894` plus the dev_docs reorg
`0a8a9ac`). Every claim below was verified directly — diffs read, suite run,
tarball built and listed. Two findings were fixed in `c4057d1` and `64ae303`;
the rest are documented with the reason they were not fixed.

## Claude's claims, verified

| Claim | Result |
|---|---|
| Release commit: `@version` 0.10.0, pin `>= 3.13.0 and < 4.0.0`, CHANGELOG `## 0.10.0 - 2026-12-20`, conformance test updated | Confirmed via `git show 7b8a894`; `@must_admit` 3.13.0/3.13.1/3.14.0/3.99.9, `@must_reject` adds 3.7.0 and 3.12.9; CHANGELOG date matches today |
| `mix.lock` already on `phoenix_kit` 3.13.0 | Confirmed |
| CHANGELOG dep versions (live_view 1.2.18, phoenix 1.8.19, ecto/ecto_sql 3.15.0, gettext 1.1.0, mdex 0.15.3) | All match `mix.lock` exactly |
| `mix test`: 1767 tests, 0 failures, 2 excluded, DB reachable | Reproduced exactly on the release tree |
| `left_published?/2` callers safe | Confirmed: `selected_entity` is assigned `nil` at mount (no KeyError on `socket.assigns.selected_entity`); the entity form's lock owner returns early, only spectators reach `handle_remote_entity_update/2`; every non-redirect path refreshes the held entity (`refresh_entity_assignment/2`, `refresh_entity_state/2`, the navigator's `assign(:selected_entity, …)`) |
| Both "another session" msgids in all five catalogues; old interpolating msgid gone | Confirmed: non-empty `msgstr` in en/et/ru/de/fr + pot; `was %{status} in another session.` appears nowhere in `lib/`, `test/` or `priv/gettext/`; Yes/No/Decimal also present in all five |
| `Errors.message/1` handles the changeset reason; `label_for/1` has a catch-all | Confirmed (`%Ecto.Changeset{}` clause, binary catch-all in `FieldTypes`) |
| dev_docs reorg link sweep clean | Confirmed: every old path survives only inside CLAUDE_REVIEW.md's own move table (the intended exception); the shipped-file comments (`presence_helpers.ex`, `relations_test.exs`) were updated |
| ProjectDataLive cannot crash the host page on a DB hiccup | Confirmed: core's `Settings.get_setting/2` rescues and catches `:exit`; `date_updated` is a `:utc_datetime` schema field, so the removed `format_date` catch-all is unreachable |
| "3.7.0+" Turnstile mentions in docs intentionally left | Agreed — they describe the API's own floor, which the new pin sits above |

No new defects found in the `v0.9.0..HEAD` code range itself. The findings
below are about release hygiene and stale scaffolding around it.

## Findings

### 1. IMPROVEMENT - MEDIUM — stale `:needs_unreleased_core` scaffolding (FIXED in `c4057d1`)

The floor raise to 3.13.0 made the exclusion dead weight. Core 3.13.0 ships
V169–V241, so the default test database is migrated past V169 on every run
(verified: `phoenix_kit_entity_data.created_by_uuid` measures
`is_nullable = YES` there), and the excluded tests pass when included —
`mix test --include needs_unreleased_core
test/phoenix_kit_entities/entity_data_created_by_test.exs` on the DEFAULT
database: 16 tests, 0 failures. The "run against a SEPARATE database" advice
in the moduledoc, `test_helper.exs` and the AGENTS.md TODO was written for a
pre-V169 pin and is now wrong.

Fixed: dropped the `@moduletag`, the test-file V169 forks
(`anonymous_creator_supported?/0` and the `WithoutUsers` branch), the
`test_helper.exs` exclusion and its comment block, and the AGENTS.md TODO;
rewrote the stale moduledocs. The suite now runs **1769 tests, 0 failures,
0 excluded**.

**Deliberately NOT done:** deleting the lib runtime gate
`EntityData.anonymous_creator_supported?/0`, despite its old comment ("Delete
the gate once the core floor is past it") and the TODO's "drop … the gate it
tests". The gate asks the DATABASE version, and a database can lag the code:
an app that boots before its release task migrates, or a host that has not run
`mix phoenix_kit.update`, runs a post-V169 core against a pre-V169 schema.
Deleting the gate would reintroduce the Postgrex 23502 on anonymous public
submissions in exactly that window — the bug V169 (BeamLabEU/phoenix_kit#706)
fixed. The gate is kept and its comment rewritten to say why. If the
maintainer wants it gone anyway, that is a behaviour change to make knowingly,
not scaffolding cleanup.

### 2. IMPROVEMENT - LOW — `priv/mirror_test/` unprotected, and a trailing-slash subtlety (FIXED in `64ae303`)

`Test.MirrorDir`'s scratch directories sat neither in `.gitignore` nor in
`exclude_patterns` — the same Hex-globs-off-DISK hazard that already burned
`priv/entities/` (test output shipping to consumers). `MirrorDir.use!/1`
removes its subdirs on exit, but a crashed run leaves files that
`mix hex.build` would pack.

While verifying the fix by building and listing the tarball, a second
subtlety surfaced: with a trailing slash (`"priv/entities/"`), the FILES are
excluded but the empty directory entry still ships — the pre-existing
`priv/entities/` exclusion had this too. Without the trailing slash both the
files and the directory entry are kept out. Fixed both: `/priv/mirror_test/`
in `.gitignore`, `exclude_patterns: ["priv/entities", "priv/mirror_test"]`
(no trailing slash), comment updated. Verified by extraction: the package
carries only `priv/gettext/*` and `priv/static/assets/phoenix_kit_entities.js`
under `priv/`, no `dev_docs`, no test output; the metadata requirement reads
`>= 3.13.0 and < 4.0.0`.

### 3. NITPICK — entity-form redirect flash names the entity in the primary language (documented, not fixed)

`Web.EntityForm.handle_remote_entity_update/2` fetches with
`Entities.get_entity!(entity_uuid)` — no `lang:` — so its "archived/unpublished
in another session" flash names the entity in the primary language, while the
navigator and data-form paths (which pass `lang: locale`) name it in the
viewing language. Pre-existing, but this range touched exactly that code.

Not fixed because the naive fix is wrong: passing `lang:` to the shared fetch
would feed a lang-resolved `display_name` into `refresh_entity_state/2` →
`change_entity/2` — the form's canonical-identity working copy — and a
subsequent save could write the translated name back as the primary-language
value (AGENTS.md: EntityForm intentionally reads raw primary). The correct fix
fetches raw for the comparison/refresh and resolves the name only on the
redirect branch, with a test that sets a `settings["translations"]` name.
Follow-up candidate.

### 4. NITPICK — `process_locale?/0` counts a key Gettext never falls back to (documented, not fixed)

`ProjectDataLive.process_locale?/0` treats `Process.get(PhoenixKitWeb.Gettext)`
as "the process has a locale", but Gettext's chain is backend key → global
`Gettext` key → default; it never falls back to ANOTHER backend's key. So if
only core's backend key were set, this module's translations would render in
the default locale, not the process locale. Unreachable today (the connected
embedded-LV process is fresh; the static render never calls `put_locale`), and
the test pins the current behaviour — recorded for whenever the guard is next
touched.

### 5. INFO — per-row uncached settings read in the Data tab render (follow-up)

`ProjectDataLive.format_date/1` now calls core's
`format_date_with_user_format/1` per row per render; that reads the
`date_format` setting UNCACHED (core caches only `time_zone` — its own comment
says the format keys are not cached). 50 rows ≈ 50 settings reads per render.
Degrades, never crashes (core's `get_setting/2` rescues). Candidate follow-up:
hoist the read or ask core for a cached variant. Not a blocker.

## Gate (run on the tree with the fixes, i.e. HEAD after `64ae303`)

- `mix test`: **1769 tests, 0 failures, 0 excluded** (release tree was
  1767/0/2; the two formerly excluded tests now run by default).
- `mix precommit`: clean, exit 0 — compile `--warnings-as-errors`,
  `deps.unlock --check-unused`, `hex.audit`, `format --check-formatted`,
  `credo --strict`, dialyzer (3 known errors, all in `.dialyzer_ignore.exs`),
  `test.js` 16/16.
- `mix hex.build` (local inspection only, tarball deleted afterwards):
  requirement `>= 3.13.0 and < 4.0.0`; contents = `lib/`, `priv/gettext/*`,
  `priv/static/assets/phoenix_kit_entities.js`, `mix.exs`, `README.md`,
  `CHANGELOG.md`, `LICENSE`, `.formatter.exs` — no `dev_docs`, no
  `priv/entities`, no `priv/mirror_test`.

## Release state

- Release commit `7b8a894` and the reorg `0a8a9ac` are on `main` and pushed;
  the two fix commits `c4057d1` and `64ae303` sit on top. 0.10.0 is not yet
  published, so they ship with it. No CHANGELOG entry needed: test
  scaffolding, package hygiene and comments only — no user-facing change.
- **Not done, and not mine to do:** `mix hex.publish`, the `v0.10.0` tag and
  its push, `gh release create`. Order per AGENTS.md: push → publish → tag; a
  tag must never precede a successful publish.
