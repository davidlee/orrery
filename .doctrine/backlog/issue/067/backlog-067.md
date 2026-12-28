# ISS-067: Floating a selection that includes the master sends a left-column window right

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found while implementing SL-046 PHASE-07, 2026-12-21. Shipped behaviour, not
changed by that slice.

`(master-stack (:left-max 1 :ratio 2/3) m a b)` shows a left of the master m and b
right. Select m and a and float them (`toggle-floating`): the float is a
master-stack of the two with the same params, and shows a on the right.

`run-container` in `src/model/tree.lisp` copies the params as they are, and a
finite `:left-max` leaves one stack window on the right. Checked with a call of
`run-container`, not in a running session.

SL-046 repairs the same fault for a selection that moves or joins: `kept-run` in
`src/model/direction.lisp` refits the kept container from its old one
(`rule-refitted`). `run-container` could do the same. It also clears the windows'
widths, which `kept-run` does not.

## Fixed (2026-12-28)

`run-container` now builds the float through `kept-run`, which the move path uses, so both
refit `:left-max` the same way; `kept-run` moved to `src/model/tree.lisp`. Test:
`floating-a-run-with-the-master-keeps-each-window-in-its-column` (`t/tree.lisp`).
