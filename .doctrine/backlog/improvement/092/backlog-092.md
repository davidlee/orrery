# IMP-092: swap-last across layers: a float and a tile exchange roles and boxes

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised in SL-016 design inquiry (inq-9), 2026-12-07. The user wanted
`swap-last` to work when a float is involved, and deferred it to control
SL-016's scope. In SL-016, `swap-last` does nothing unless both windows are
tiles.

Wanted behaviour:

- **Float and tile:** they exchange roles. The float takes the tile's place and
  weight in the tree; the tile floats and takes the float's box.
- **Float and float:** they exchange boxes.

Open points for whoever picks this up:

- The box is per window (DEC-180). "The tile takes the float's box" writes the
  tile's remembered box, and the window that tiles keeps or loses its own.
  Decide which.
- Marks (zoom) live on the occurrence record and move with a float toggle
  (DEC-186). Decide whether they follow the window or the place.
- Whether "previous" for float and float is the most recent float, or the
  cell's previous window whatever its layer (as `focus-last` reads it).

Fits naturally with or after slice B (IMP-091), which adds box edits.

## Also: swap-last with a zoomed window

Reported by the user, 2026-12-07: `swap-last` appears to do nothing when the
focused window is zoomed (fullscreen or maximised). The user wants the swap to
exchange the zoom as well.

Likely cause (read from the code, not reproduced): `tree-swap-items`
(`src/model/tree.lisp:523`) exchanges the two places, and each window keeps its
own marks. The focus stays on the window that moved, and zoom shows on the
focused window, so the same window still covers the area and the exchange
underneath is not visible.

Open point: what "exchange the zoom" means, given zoom shows only on the
focused window (SL-013). Either the marks stay with the place, so the previous
window arrives zoomed and takes the focus, or the marks are exchanged and the
focus stays. Decide with the float cases above: DEC-186 raises the same
"marks follow the window or the place" question for a float toggle.
