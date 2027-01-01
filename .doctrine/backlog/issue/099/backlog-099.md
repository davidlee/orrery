# ISS-099: With the only display gone during a drag, every manage sequence fails until the button is released

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-13; it predates that slice, judged by the diff. One display is enough.

If the only display goes while a window is dragged, `write-carried-boxes` (a float) or `propose-drops` (a tile) meets an area
of NIL and signals "NIL is not of type RECT". The steps after it are skipped in every manage sequence, the exit request among
them, until the button is released. No window is lost.

Repair, tried in a probe and working: `drag-live-in-p` also asks that the drag's cell has an area, so the drag ends. Near
ISS-095, whose repair (`write-float-box` with no area) covers the float's half.
Reproduction: `read-r1.lisp` and `read-patch2.lisp` in SL-058's harness, `p13/` (gitignored).
