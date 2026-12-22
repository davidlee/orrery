# CHR-052: Context property test generates attribute writes

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by RV-283 F-3 (SL-048 audit).

REQ-053's first acceptance criterion: generated sequences of context and window
operations keep every context rule after each step (`t/properties.lisp`).
SL-048 added a context operation that changes blankness: an attribute write
(`merge-context-attributes`), including deleting the last key. The generator
does not produce it (`grep -ci attribute t/properties.lisp` = 0), so the new
blank rule (DEC-414/415) is witnessed only by unit tests in `t/context.lisp`.

Done when the generator includes attribute set and last-key delete on sequence
and overlay contexts, and the invariant check runs after each.
