# PR #63 follow-up

What `CLAUDE_REVIEW.md` left waiting for a core release was done on 2026-12-31,
when the core floor became 3.15.0:

- **NITPICK, translatable captions do not wrap on core 3.14.1:** core 3.15.0 has
  `wrap_label`. The six calls pass it directly and `Web.CoreLabels` is gone.
- **NITPICK, one test reads the source with a regex:** replaced by checks on the
  rendered captions of all six fields.

Nothing is left open.
