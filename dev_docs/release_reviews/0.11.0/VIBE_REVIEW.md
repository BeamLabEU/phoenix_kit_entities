# Release 0.11.0 review (Vibe, second reviewer, 2026-12-28)

Range: `v0.10.0..b798ecc` (12 commits). Method: three read-only sub-reviews
(mirror subsystem, public-form path, sitemap/URL/admin LiveViews) plus my own
pass over the module entry point, `mix.exs`/core pin, gettext catalogues and
the first reviewer's fixes. Every finding below was verified against the code
at HEAD before being fixed or reported — the sub-reviewers had no shell, and
several of their claims needed narrowing (noted where it matters). The fixes
are in the commit that adds this file; the two importer fixes carry
regression tests proven to fail on the pre-fix code (stashed and re-run).

**Verdict:** the first reviewer's six fixes are correct and pinned by tests.
This pass found 13 more issues, all fixed with tests where a test was
feasible; 6 findings remain open below with recommendations. Ready to publish
once the maintainer has read the open items. Not tagged or published.

## Fixed in this review

### BUG - HIGH: a mirror import rolled back whole runs over links to trashed records

`Importer.verify_links/1` called `Relations.check_references(fields, written.data, nil, nil)`
— the write-path check with `record_uuid: nil`, so every link counted as
*added* and a trashed target was refused (`field_errors/4`), rolling back the
**entire run** with a flash misreporting "records that do not exist". The
state is legitimate: `Relations.export_data/2` has no status filter (the
exporter writes links to trashed targets into the file), and the write path
never re-checks held links. Re-importing such a file (the backup-restore use
case) killed every entity in the run.

Fix: new `Relations.verify_import_links/2` — existence and target entity
only, status deliberately not checked (documented in the moduledoc);
`verify_links/1` uses it. Test: `relations_test.exs` "a link to a trashed
target survives the import" (fails on the old code).

### BUG - MEDIUM: two records of one file sharing a slug were written into one row

`plan_op/5` matched both by slug to the same local row (`get_by_slug/3`
answers the oldest); the second write silently replaced the first —
contradicting the 0.11.0 CHANGELOG's "two records of one file are never
written into one row". Duplicate slugs are a state this module explicitly
supports (nothing enforces slug uniqueness on write).

Fix: `plan_op/6` tracks the rows earlier records of the unit already write
(`taken`); a later claimant is **created** instead. Test:
`importer_test.exs` "two records of one file sharing a slug" (fails on the
old code). Open limitation, recorded below: the preview still shows both
records against the same row.

### BUG - MEDIUM (pre-existing): the catchall index route was undetectable

`build_routes_cache/0` pre-filtered index routes to param-less paths, but
`find_catchall_index_route/1` matches `^/:[a-z_]+$` — a path that by
definition contains `:`. `entity_index_paths[:catchall]` was therefore always
nil on the production path, and a host with a catchall index route
(`/:entity_name`) got no index sitemap entries. The content-route catchall
works only because its filter keeps `:slug`/`:id` paths.

Fix: build `entity_index_paths` from **all** GET routes — param and
multi-segment paths never match the single-segment index pattern, so the
segment map is unchanged and only the catchall detection starts working.
Test: `url_resolver_extras_test.exs` drives `build_routes_cache/0` end to end
against a real router with a `/:entity_name` route.

### BUG - LOW: unreadable mirror files flashed a raw term plus the host path

`{:decode_failed, path, reason}` / `{:read_failed, path, reason}` (storage.ex)
had no `Errors.message/1` clause — the same defect class the first reviewer
fixed for `{:definition_failed, name}` — so a corrupt file flashed
`Unexpected error: {:decode_failed, "/host/priv/entities/brand.json", …}`,
leaking the directory layout. Fix: clauses naming the **basename** only, with
msgids in all six catalogues and tests in `errors_test.exs`.

### BUG - LOW: an unrecognized stored security action failed open

Honeypot, time-check and rate-limit read their action raw from settings; an
unknown value (hand-edited settings or a hand-edited mirror file) matched
neither the reject nor the save list in `handle_security_result/4`, and the
submission was saved as `published` with no markers — the check silently
neutered. Only Turnstile read actions through the fail-closed
`security_action/1`. Fix: all four reads go through `security_action/1`.
Test: "an unrecognized stored action refuses the submission instead of
opening the form".

### BUG - LOW: the rejection message could name the wrong check

`handle_rejection/3` took `List.first(reject_flags)` regardless of action,
while `has_error` was computed over any `reject_error` flag — a silent flag
firing first lent its cause to the error flash. Fix: the message names the
first flag whose action is `"reject_error"`. Test: "the rejection message
names the flag that asked for an error, not an earlier silent one".

### BUG - LOW: the metadata cap counted graphemes, not bytes

`cap_string/2` tested `byte_size > cap` but sliced with `String.slice/3`
(graphemes): one grapheme cluster (a base character plus arbitrarily many
combining marks) was stored whole, bypassing the 255-byte cap on
user-agent/referer/`_form_loaded_at` — the JSONB-bloat defense. Fix: the
longest valid-UTF-8 prefix within the byte cap (`take_bytes/3`). Test:
"caps a header in bytes, not graphemes".

### BUG - LOW: a field's `max_length` was bypassable on the public path

`public_value_fits?/2` counted graphemes (`String.length/1`) and gave fields
with `max_length` the flat 20 KB byte room (`max(20_000, max*4)`), so a
combining-mark stack passed a `max_length: 255` field. Fix: codepoints (as
the title/slug varchar(255) checks count them) and `max * 4` bytes.

### BUG - LOW: `get_entity!/2` in the `{:entity_updated}` handlers could kill the socket

DataNavigator and DataForm re-read the entity with the bang variant; an
entity deleted between the broadcast and the handling (messages from
different senders are not ordered) raised `Ecto.NoResultsError` instead of
taking the `{:entity_deleted}` clause's redirect. Fix: `get_entity/2` with
`nil` answered exactly like the deleted clause (extracted into
`handle_selected_entity_updated/2` / `handle_own_entity_updated/2`).

### BUG - LOW: a refused single-entity import flashed "Import complete, 0 created"

`put_import_flash/3` looked only for `{:rolled_back, _}` tuples, but the
failing unit of a definition-refused run carries its **raw** reason — so a
single-entity, definition-only refused import showed the info counts next to
the error. Fix: when no result is `{:ok, _, _}`, flash the failure alone.

### BUG - LOW: the definition relink ran for `:leave` units

`load_unit_entity/1` relinked name-based relation targets for every unit,
including ones whose definition the user explicitly excluded — rewriting a
definition the user left alone, or rolling back the run with
`{:definition_failed, name, …}` blaming the excluded entity. Fix: `:leave`
units skip the relink write; name-based targets still resolve through
`Relations.target_entity/1`.

### BUG - LOW: a stale `public_form_fields` list opened an empty form

Both the rendering component and the controller gated "form enabled" on the
raw `public_form_fields` list. A list naming only no-value types (file /
image / video were selectable before this release) rendered a form with no
inputs and accepted submissions, creating empty records. Fix: both gate on
`PublicFormFields.public_fields/1` being non-empty.

### IMPROVEMENT - LOW: the rate-limit fail-open logged at debug

Invisible at default production levels, while the Turnstile fail-open logs
at error — same class of event. Fix: `Logger.warning`.

## Verified correct, no change

- The first reviewer's six fixes: route precedence (`put_route_paths/3`
  simulated in both declaration orders), title truncation/blank pass-over,
  the `[""]` checkbox blank, the null-byte guard, the
  `{:definition_failed, name, reason}` message end to end, and the
  `Storage.encode_pretty/1` simplification (valid for core 3.14.1's
  `Json.encode_pretty!/1`).
- The core pin `>= 3.14.1 and < 4.0.0` and its conformance test. No stale
  pre-3.14.1 shims remain: the `Code.ensure_loaded?(Jason.Encoder)` derives
  serve the **optional dependency**, not core versions; the
  `sitemap_settings_schema/0` / `file_references/0` comments document
  optional core callbacks, not workarounds.
- `bulk_update_status/3`'s new guard against every caller (all pass literal
  `draft`/`published`/`archived`); `no_public_value_types/0` used
  consistently by picker, component and endpoint (the heading exclusion is
  defense-in-depth — the v0.10.0 picker already excluded headings);
  defense ordering, locale resolution, stats atomicity, and PII in `Logger`
  calls on the public path.

## Open findings (not fixed — recommendations for the maintainer)

1. **BUG - LOW (pre-existing): the Required checkbox cannot be unticked.**
   The field editor's Required toggle has no hidden `false` twin (unlike
   `allow_multiple`/`allow_other`), and posted params merge over the old
   value — once ticked, required stays. The stored `"true"` string also
   misses `FormBuilder.validate_required/2`'s literal `%{"required" => true}`
   match. Recommended: hidden twin + boolean normalization in `save_field`
   (the `process_relation_settings/1` pattern) + a truthy
   `validate_required/2`. Not fixed here: pre-existing, and normalizing
   stored values is a maintainer call.
2. **BUG - LOW (pre-existing): the record title reaches activity metadata.**
   `log_data_activity/3` stores `"title"` — derived from visitor-typed values
   including `email` — in `phoenix_kit_activities` on every data lifecycle
   row, against AGENTS.md's PII guardrail. Admin-visible surface only (the
   same admins can open the record). Recommended: omit the title for
   anonymous submissions, or drop `email` from the title candidates. Not
   fixed: changes audit metadata shape on all paths.
3. **BUG - LOW: definition writes inside an import run notify before commit.**
   Records use `defer_notify: true` + `announce/1` after commit; definitions
   have no defer path, so a run that later rolls back has already broadcast
   `entity_created`/`entity_updated` and fired the mirror export task for
   changes that never happened. Recommended: collect definition
   notifications and emit them in `announce/1`.
4. **BUG - LOW: imports attribute every row to the first admin.** `Importer`
   accepts no actor opt; `created_by_uuid` falls back to
   `get_default_user_uuid/0` and activity rows follow, against the
   `Actor.opts(socket)` convention. Recommended: thread `actor_uuid` through
   `import_selected/1` / `import_all/1` and the mix tasks.
5. **BUG - LOW (core-dependent): sibling dialects sharing the primary's base
   code defeat the sitemap's translation guard.** Core's Generator passes
   only the base code (`en-US` primary + `en-GB` secondary both arrive as
   `en`), so `record_has_translation?/2` counts the primary's own data as a
   translation and `translated_slug/2`'s override is never used for the
   sibling. Recommended: document the limitation or ask core for dialect
   codes.
6. **BUG - LOW: DataForm re-subscribes on every `handle_params/3`.** Live
   navigation within the same LiveView re-runs `hydrate_data_presence/5`:
   duplicate PubSub delivery and a presence re-track that can reorder the
   FIFO lock. DataNavigator has the dedup pattern (`follow_data_topic/2`);
   DataForm does not. Recommended: the same guard plus unsubscribing the old
   form topic.
7. **NITPICKs, recorded:** `singulars/1` false positives ("class" → "clas";
   the test pins the old symptom, not the new false positive); the
   sitemap source's `map_size == 0` early-exit is dead (`:catchall` always
   present); `broadcast_bulk_change/1` re-queries without the UPDATE's status
   filter (spectators of skipped rows get refreshes); the sitemap checkbox is
   invisible when `sitemap_exclude` is saved but `public_form_used?/1` is
   false; `Storage.contained_path/1` fails open when the app boundary cannot
   be determined; `data_records_match?/2` defaults a missing file status to
   `"published"` while `update_attrs` keeps the existing one; the import
   preview still keys records by slug, so a same-slug pair shows both against
   one row (the import now creates rather than overwrites — the safe
   direction); `safe_referer_path/2` does not reject backslashes; setting
   coercion is spread (`== true` vs truthy — a hand-edited `"false"` string
   turns honeypot/time/rate-limit **on**); the global
   `Storage.data_enabled?/0` / `definitions_enabled?/0` switches are now
   unused by the library (an export test pins the global key as unused) —
   consider `@doc deprecated` pointing at the per-entity functions; the de/fr
   catalogues lack several import-failure msgids AGENTS.md says they carry
   (my two new msgids went into all six).

## Checks

- `mix test`: **1838 tests, 0 failures** (1829 at the first review + 9
  added here), run after the final edit.
- Regression proof: with `relations.ex`/`importer.ex` stashed, the two new
  importer tests fail (2 failures); restored, all pass.
- `mix precommit`: **passes** (exit 0) — compile `--warnings-as-errors`,
  format, credo `--strict` (no issues), dialyzer (only the 3 pre-existing
  `.dialyzer_ignore.exs` errors; the one new warning this review introduced
  — a dead `|| %{}` after `link_data/1`, which always returns a map — was
  found and removed), `deps.unlock --check-unused`, `hex.audit`, JS tests.
- Not run: `mix hex.build`, and the module inside a real host app.

## For the next reviewer

- The sitemap default change (EN3) remains the most visible upgrade note;
  one refused definition still stops the whole import run (deliberate).
- The 0.11.0 CHANGELOG gains bullets for this review's user-visible fixes
  (import rollback over trashed links, same-slug records, the catchall index
  route, the security-action fail-open, the metadata byte cap) in the same
  commit — 0.11.0 is not published yet, so the section still describes what
  will ship.
