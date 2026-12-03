# IMP-022: Headless harness: split river lifecycle from observation; encode nesting order in with-session

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-19 (`doctrine review show RV-010 -f F-19`).

t/headless.lisp (~460 lines) holds river lifecycle, wtype input, WM-thread
reads, a passive observer installed as global `:after` methods on protocol
generics, a debugger-hook error skipper and recorders. `*observer*` is a
global set by `setf`; "wrap outside WITH-SESSION" ordering rules live only in
docstrings. Split lifecycle from observation, and give `WITH-SESSION` options
(`:observe :skip-errors :save-keymap`) so nesting is encoded once. Size M.
Related: IMP-014, IMP-015, IMP-016 (integration helper consolidation).
