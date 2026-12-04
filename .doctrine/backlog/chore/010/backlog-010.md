# CHR-010: One helper for the neighbour along axis-step: step-toward, trade-edge and swap-position

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-004 audit (RV-021 F-10). "Take the neighbour of a child
along `axis-step`, then build a position from it" appears three times:
`step-toward` / `toward` (`src/model/direction.lisp`), `trade-edge`
(`src/model/resize.lisp`), `swap-position` (`src/model/tree.lisp`). Each
builds a different position, so the shared part is small. Consider one
helper when next touching these files; pair with CHR-006.
