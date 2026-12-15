# CHR-038: Author the restart-state tech spec under SPEC-001, before SL-032 (pads coverage map gap 2)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the pads coverage map (gap 2; OQ-D, user 2026-12-15). A component
tech spec, child of SPEC-001: the restart-state file format, decoding,
partition and repair, restore at first manage, the saver. About 1,600 lines
unspecified: `src/model/restart-state.lisp`, `src/wm/restore.lisp`,
`src/session/restart-state.lisp`, `src/session/saver.lisp`.

Author before SL-032 starts, after CHR-037, so SL-032's reconcile amends it
by REV. Drafting sources: SL-017 design; DEC-195 to DEC-202, DEC-262,
DEC-285; SL-030 design § Save and restore. Note `restore.lisp:215-220`
writes pad fields and drops claims directly.
