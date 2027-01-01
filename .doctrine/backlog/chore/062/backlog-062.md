# CHR-062: Two test helpers are each defined twice: rect-form and focused-after

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-19. Both pairs are in the tests package, so the definition loaded last serves both files.

- `focused-after`: `t/pending-split.lisp` takes `(wm command)`, `t/embeds.lisp` takes `(wm command &rest arguments)`. The
  two differ.
- `rect-form`: `t/tree-literal.lisp` and `t/fixtures/oracle.lisp`.

STD-003 wants one helper for each idea, in `t/fixtures/`.
