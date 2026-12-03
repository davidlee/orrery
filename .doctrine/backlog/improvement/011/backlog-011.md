# IMP-011: A non-keymap value in a keymap variable stops every manage sequence

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (SL-002 PHASE-04 review, Opus, 2026-12-03; by reading)

`reconcile-bindings` (src/wm/bindings.lisp) runs outside `run-contained` in
`manage`. If a keymap variable holds a non-keymap (a REPL `setf`, or an
`update-keymap` function returning the wrong type) or is unbound,
`keymap-keys`/`symbol-value` signals on every manage sequence, and
`reap-removed-seats`, `arrange` and `send-focus` never run. design.md calls a
REPL `setf` "safe", which holds only for well-typed values.

## Fix sketch

`(check-type new keymap)` inside `update-keymap`'s update, so the caller gets
the error; and/or contain errors per seat in reconcile.
