# PR #60 follow-up

## Claude review (2026-12-19)

The record list, the record form and the entity form redirect only when the
entity leaves `published` (`Web.Hooks.left_published?/2`). Tests save a draft
and an archived entity again under each of the three pages and find them
open; a draft entity that is archived says nothing about unpublishing. The
PR's own tests for published to archived and published to draft are unchanged.

The project Data tab passes the session's language to its links and to the
entity and record reads. Tests check the three links on a site with a second
language, a translated plural name and record title, and a session with no
language.

The German `decimal` description says `Sätze`, and `AGENTS.md` lists the
`de` / `fr` admin strings the PR added.

Each of the nine new tests fails against the PR head and passes with the
fixes.

During validation the suite had one failure that is not this PR's: the
`Lib upgrades` commit on `main` (`c82d7a0`) moved MDEx to 0.15.2, whose
sanitizer writes `style="display: none"` back as `display:none`, and
`public_form_turnstile_sanitized_test.exs` selected the hidden wrapper by the
exact string. The texts are still hidden and the bundle does not read the
style; the test now compares the declaration without whitespace.
