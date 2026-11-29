# PR #58 review (Claude)

Reviewed the public form's languages as they stand on `main` at `063ffa7`:
`PublicFormLocale`, `FormBuilder`'s placeholder and help-text lookups, the
controller's Gettext wrapping, and the builder's per-language inputs and
save path. Part of a sweep of everything since the 0.8.0 Hex release.

No finding that needed a change.

Checked: the posted `_locale` selecting only among enabled languages, blank
texts falling through to the flat value and then the built-in default, the
per-key translation merge keeping texts the page did not post, and the
primary texts being read from the submit event.

- **NITPICK, not changed.** `merge_translation_params/2` raises on a crafted
  `entities[translations][<lang>]` that is a string, not a map. It did
  before this PR, and the page is behind the admin permission.
