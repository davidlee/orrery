# IMP-102: Scrolling on multiple outputs: off-strip windows bleed onto an adjacent output

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

SL-020's scrolling strip rests on ASM-004: nothing lies past the laid-out
output's edges. Plan rects are global compositor coordinates
(`src/model/plan.lisp` `plan-tiles`; `src/wm/wm.lisp` `wm-area` includes
`output-x`), and orrery lays out only the first sized output
(`laid-out-output`). With a second output beside it, windows the camera moves
off-screen are drawn on that output and take pointer input there.

Deferred by the user, 2026-12-08: "when i get another display I'll worry
about it."

Known tension for whoever picks this up: hiding fully off-screen windows
(the plan's `:hide`) stops the bleed for whole columns, but `plan-neighbour`
skips hidden windows, so navigation would lose off-screen columns (REQ-013
criterion 1) unless "hidden off-camera" is told apart from "hidden as a tab
sibling". A partly visible column bleeds either way. Likely lands with
ADR-005's multi-output work.

## From SL-022 (2026-12-09)

SL-022 gives the mechanism and not the fix. Render clips each window's content
to its placement (DEC-226), and river's hit test follows the clip (QUE-011). So
clipping an off-strip window to the part of it on the laid-out output would stop
the bleed. It would stop both the paint and the pointer input on the other
output, including for a partly visible column. What is still missing is
computing that on-output rect. Today the clip box is always the whole placement.
