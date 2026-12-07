# ISS-025: A vertical move on a run-h root wraps the strip below a new root

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-020 PHASE-01 (C1, 2026-12-08).

`tree-move` (src/model/direction.lisp) wraps the root when the root's rule
has an axis that the move's side runs across and another window remains: a
new root of the side's rule holds the old root and the moved window. `run-h`
has `:axis :horizontal` (design § Traits), so `move-up` / `move-down` on a
column of a `run-h` root puts the strip below a new `share-v` root. That is a
shipped, user-facing path that nests a root-only rule, which SL-020's design
§ Where a rule reaches a container says none does ("Code that calls the model
directly can still build a nested `run-h`; none ships"). The camera step then
sees a non-strip root and answers the origin camera; the strip lies
unscrolled inside the new root.

Evidence: the Sonnet test writer asserted `:unchanged` for `b :top` on a
`run-h` root; the pi implementer made it pass by guarding the wrap in
`direction.lisp` (reading `rule-root-only-p` in the model, against DEC-222
and PHASE-01/VA-1). C1 reverted that guard and dropped the assertion: the
design does not decide this case.

Options: refuse the wrap for a root-only root (a model read of the trait;
amends DEC-222's "model stays general"), or accept the nesting. Decide at
SL-020 audit/reconcile or in a follow-up slice.
