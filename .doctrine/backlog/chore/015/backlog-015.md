# CHR-015: leave-mode writes seat-%focus-history directly; DEC-008 keeps it private to seat.lisp

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-008 design (author note, 2026-12-05). `leave-mode`
(`src/wm/mode.lisp:30`) commits a pending switch with
`(setf (seat-%focus-history seat) (seat-focus-history seat))`. DEC-008 keeps
the stored history private to `src/wm/seat.lisp`, written only through its
accessors. Smallest fix: a seat.lisp writer (e.g. `commit-switch`) that
`leave-mode` calls. Predates SL-008 (SL-006).
