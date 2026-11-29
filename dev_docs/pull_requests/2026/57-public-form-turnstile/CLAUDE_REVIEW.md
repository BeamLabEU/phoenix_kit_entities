# PR #57 review (Claude)

Reviewed the Turnstile option as it stands on `main` at `063ffa7`:
`PublicFormTurnstile`, the controller's check and its statistics, the widget
markup, the JS fallback and the builder's events. Part of a sweep of
everything since the 0.8.0 Hex release.

No finding that needed a change.

Checked: a non-string or oversized token (core's `verify_with_secret/3`
answers `:missing` / `:rejected` without a request), a `_locale` or token
posted as a list, the check being skipped once a local check rejects, the
`none` action flagging the stored record, the connection select accepting
only a listed choice, and the core floor (3.7.0 ships
`PhoenixKit.Integrations.Turnstile`).

- **NITPICK, not changed.** The JS fallback marks a widget as started before
  the Cloudflare script has loaded, so a blocked script is not retried on the
  next LiveView navigation. The message it shows asks for a page reload,
  which does retry.
