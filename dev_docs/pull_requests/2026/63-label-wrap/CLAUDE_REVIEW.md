# PR #63 review: long labels and explanations not wrapping in entity forms and the entity editor

- **Author:** timujinne
- **State when reviewed:** open, head `9ae2e2f`, checked with `main` (`b31031a`) merged in locally
- **Reviewer:** Claude, 2026-12-29

No defects found in the change; nothing needed fixing.

## What was checked

- **Every long text in a `.label` is covered.** All captions and descriptions
  of `FormBuilder` (so the public form and `LiveDataForm` too), and every
  explanation in the record form and the entity editor, carry
  `whitespace-normal`. The `<.label>`s left without it hold short fixed
  captions ("Status", "Parent", "Field Type", …).
- **Option rows are not affected.** Radio, checkbox and relation options are
  plain `flex` labels without daisyUI's `.label`, so they never had its nowrap.
- **`wrap_label` is really absent from core 3.14.1's `translatable_field`.** It
  takes `attr :rest, :global` and spreads it on the input, so not passing the
  attribute there is right. `CoreLabels.wraps?/1` reads
  `__components__/0` at call time and answers `false` for a missing module,
  function or component, so a core change can cost only the wrapping.
- **No behaviour changed.** Only classes and the one conditional attribute
  differ: ids, names, `for`, events and strings are the same.
- **Tests and gate, on core 3.14.1 with `main` merged in.** Full suite: 1877
  tests, 0 failures, 1 skipped (the `wrap_label` test, which needs a newer
  core). This is the full run the PR lists as not done. `mix precommit` passes.

Not checked: the layout in a browser, and the wrapping on a core that has
`wrap_label`.

## Existing limits

### NITPICK: translatable captions and their hints still do not wrap on core 3.14.1 (not fixed)

Core draws them, so they need the core release that adds `wrap_label`; the PR
says so. After that release the skipped test runs by itself. Once the core floor
includes it, `Web.CoreLabels` can go and the six calls can pass `wrap_label`
directly.

### NITPICK: one test reads the source with a regex (not fixed)

"every one of them is told to wrap its caption" matches the `<.translatable_field`
tags in `data_form.ex` and `entity_form.ex` and pins their number, so adding a
field fails it. It is the only guard for the attribute until core has it; drop
it with `Web.CoreLabels`.
