# Release 0.11.0 review (Claude, 2026-12-28)

Range: `v0.10.0..68ecb64` (11 commits: PR #61, the 0.10.0 leftovers, the move to
the built-in `JSON`, core 3.14.1). PR #61 has its own review in
`dev_docs/pull_requests/2026/61-public-form-mirror-sitemap-fixes/`; this one
re-read the whole range. The fixes are in the commit that adds this file.

**Verdict:** ready to publish after a second agent's review. Not pushed, tagged
or published.

## Findings, all fixed

The first five were reproduced with probe tests before the fix.

### BUG - MEDIUM: a refused import showed an Elixir term

`Errors.message/1` had no clause for the new `{:definition_failed, name}`, so the
settings page flashed `Nothing was imported: Unexpected error:
{:definition_failed, "brand"}` and never the reason. The tuple now carries the
reason, with a message in all five catalogues.

### BUG - MEDIUM: a long or blank title value failed the public submission

The record title comes from the `name`, `title`, `subject` or `email` value. Past
255 codepoints, or made only of spaces, it failed the changeset, and the visitor
got "There was an error" on every retry. The title is now cut to 255 codepoints
and a blank value is passed over; `data` keeps the value whole. This changes a PR
#61 test that pinned the refusal.

### BUG - LOW: an unticked required checkbox group got the generic error

It posts `[""]`, which `PublicFormFields.missing_required/2` did not count as
blank.

### BUG - LOW: a null byte in the entity name raised

`get_entity_by_name/2` takes the name from the un-authed submit URL; Postgres
raised on `%00`. It now answers `nil`. Older than this range.

### IMPROVEMENT - MEDIUM: route order decided which entity owned a URL

`/news/:slug` declared before `/new/:slug` gave an entity `new` the `/news` URL
(left open in the PR #61 review). Routes spelled like the entity now win over
singular matches, for index paths too.

### NITPICK: a workaround for older cores

`Storage` re-encoded content for cores up to 3.13. The floor is 3.14.1, whose
`Json.encode_pretty!/1` handles dates and decimals, so it is gone.

## For the next reviewer

- **Sitemap default.** Entities that have or had a public form leave the sitemap
  on upgrade. Deliberate (EN3 in `dev_docs/plans/2026-12-26-design-decisions.md`)
  and first in the CHANGELOG's upgrade notes, but the most visible change.
- **One refused definition stops the whole import.** `update_entity/3` rolls back
  inside the run's transaction. A mirror holding a changed managed blueprint can
  therefore not be imported with `:overwrite` in one go; skip that entity.
- **Global mirror switches.** `Storage.data_enabled?/0` and
  `definitions_enabled?/0` are public but nothing in the library calls them now.
- **Open, accepted:** the remaining nitpicks of the PR #61 review (a rename with
  mirroring off, temporary file names); an overwrite matched by uuid can give a
  record a slug another local record already has.

## Checks

- `mix test` in four partitions: 1829 tests, 0 failures (1825 before, 4 added).
- `mix precommit`: passes (compile, format, credo, dialyzer, `hex.audit`, JS tests).
- `mix hex.outdated`: every direct dependency is at its latest version.
- Not run: `mix hex.build`, and the module inside a real host app.
