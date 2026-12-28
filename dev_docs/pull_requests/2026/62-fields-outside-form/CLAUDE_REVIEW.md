# PR #62 review: import action choices and option inputs losing their events

- **Author:** timujinne
- **State when reviewed:** open, head `a3f8a53`, checked with `main` (`c94a7fc`) merged in locally
- **Reviewer:** Claude, 2026-12-28

No defects found in the change; nothing needed fixing.

## What was checked

- **Both diagnoses are right.** In the LiveView 1.2.18 client, `pushInput`
  throws when the input has no form, and takes `phx-value-*` from
  `inputEl.form`, never from the input. So the import selects sent nothing, and
  an option input's event had no `index`, which no `update_option` clause matched.
- **The option fix delivers what the handler reads.** The `value:` of `JS.push`
  is merged into the event's metadata, and an input with its own `phx-change`
  serializes only itself, so the event carries `index` (a string, as
  `String.to_integer/1` needs) and `option[<index>]`.
- **The import forms key on what the importer looks up.** `record.slug` in the
  preview is never nil: it is the file's slug or `new-<index>`, the same key as
  `record_selection/3`. Form ids are unique, also for repeated slugs.
- **No nested forms.** The settings page has no enclosing form, and the field
  modal's form is outside the entity form, so the browser drops none of them.
- **No other field has the problem.** Every other `phx-change` in `lib/` is on
  a form, or on a select inside one whose handler reads it by field name
  (`update_security_action`). The `phx-blur` inputs with `phx-value-setting`
  are fine: a blur event does read the attributes of the input itself.

## Existing limits, not from this PR

### NITPICK: records sharing a slug share one choice (not fixed)

Import selections are keyed by slug, so two records of one file with the same
slug change together. Before this PR the choice could not be made at all. A fix
means a new key in the preview, the selections and `import_selected/1`; not
worth it for a file shape that is already an anomaly.
