# CHR-005: refresh docstring in session.lisp still says 'after redefining the layout' (spike wording)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the SL-003 PHASE-05 review (F-11). `refresh` in
`src/session/session.lisp` documents itself as used "after redefining the
layout", the spike's wording; layouts are now rules in a tree (SL-003).
src/session/ is unchanged by SL-003 by design; reword after the slice.

## Done

`refresh` now says what it does: asks for one more manage sequence, which
evaluates every tree into a plan and renders it again, so a rule, its params or
the style changed at the REPL takes effect.
