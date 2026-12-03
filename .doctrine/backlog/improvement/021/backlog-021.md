# IMP-021: Tree edits: separate whole-tree edits from window-targeted edits (no implicit NIL-means-root)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-7 (`doctrine review show RV-010 -f F-7`).

`EDIT-CONTAINER` (src/model/tree.lisp) applies its function to the root when
the window is NIL, and `TREE-CONTAINER-OF` returns the root for NIL *or an
absent* window. Each edit copes with NIL in its own way (only `TREE-MOVE-EDGE`
guards explicitly). Split a whole-tree edit (`EDIT-ROOT` or `:root`) from a
window-targeted `EDIT-CONTAINER` that requires a present window; commands pick
the root explicitly when nothing is focused. Size S–M (tree.lisp, two
commands, tests that pass NIL). Pairs naturally with IMP-009 (nested
containers).
