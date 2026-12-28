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

## Fix (agreed and built 2026-12-28)

The user ruled yes, "assuming the window to be moved is not itself minimised". So
`move-items-to-context` opens (`restore-item`) each window the destination already holds,
unless the window's own occurrence in the source is marked minimised. An unmarked window
inside a minimised container opens. DEC-210 is amended and SPEC-003 § Move follows.

One difference is left. Moving one window or a whole float (DEC-399) opens the
destination's occurrence even when the window is minimised in the source. Whether the
condition should hold there too was not asked before the ruling.

Test: `a-moved-container-opens-the-windows-the-destination-holds-unless-minimised-in-the-source`
(`t/context.lisp`).
