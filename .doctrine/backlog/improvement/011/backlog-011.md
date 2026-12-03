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

## Handoff (2026-12-04)

User ruling: fold into SL-002's audit/reconcile (RV-006), owned by the
SL-002 session, rather than fix separately. Since the ISS-001 merge
(`utlpkzkq`), a closed gate makes `request-manage` signal `not-running`,
which removes ISS-004's crash; the rest of ISS-004 stands. See also ISS-005.

## Resolution (2026-12-04)

Fixed in SL-002 PHASE-07 (f2f16100), found by audit RV-006; design.md updated at reconcile (6673d86b).
