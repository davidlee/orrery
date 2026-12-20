# ISS-061: A tiled container moved onto windows the destination holds keeps them minimised; a one-window move opens them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found 2026-12-21 in SL-045's design review (inq-12, DEC-399).

## What differs

- One window moved to a context that already holds it: `:detached`, and the
  destination's occurrence is opened with `restore-item` when minimised
  (ISS-054, SPEC-003 § Move).
- A floating entry (window or container) moved by SL-045's
  `move-float-to-context`: the same, for every held window (DEC-399).
- A tiled container or run moved by `move-items-to-context`: windows the
  destination already holds stay as they are there, minimised included
  (DEC-210, `src/wm/membership.lisp` `move-items-to-context`).

## Question

Should a tiled container move open held destination occurrences too, so every
move follows "a move arrives open" (DEC-326)? Would amend DEC-210.
