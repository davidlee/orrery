# IMP-004: Multiple outputs

The spike lays out on the first output river has sized (`wm-area`). Support
several outputs: per-output areas and layouts, output add/remove, moving
windows and focus between outputs. Interacts with contexts (IMP-003): argen's
contexts are global and span all outputs.

## Direction across an output edge

Added from `docs/GLIVER-VS-ARGEN.md` §5.10, re-read 2026-12-05.

Directional focus is currently a query over one cell's plan:
`plan-neighbour` (`src/model/direction.lisp`) takes a plan and a side. gliver
crosses monitors for free because `container-active-global` maps every
container on every output into one coordinate space; orrery cannot, because a
plan is cell-scoped (ADR-005) and carries no output. So "focus left" from the
left-most window on the left output stops at the edge where gliver's would
continue onto the other screen.

What makes this cheap when the time comes: `wm-area` already returns the
output's global position (`rect (output-x) (output-y) ...`), so a plan's rects
are already in one coordinate space. The missing piece is only that a plan
does not record which output it was evaluated for; add that, and a direction
query across cells is a union of plans passed to the existing nearest-centre
function.

Decide it here rather than later: REQ-014's acceptance criterion says
"directional focus ... considers other visible windows ... in any layout"
without saying whether "any layout" means "any output". Either settle it as
deliberately output-scoped, or implement crossing; leaving it unstated means
the behaviour is decided by accident.

Also relevant: §5.4's per-context focused output is already in ADR-005, and
river supplies `river_output_v1.position` and `non_exclusive_area`, so neither
the output's position nor panel-reserved space needs to be tracked by hand.

Floating (SL-016), for the graft and restore design, as RFC-001's outcome asks
(noted 2026-12-07):

- Membership of a cell is a tree leaf or a floating entry (DEC-187), and a
  window occurs at most once per cell. Whether it floats is per occurrence
  (DEC-180), so one window can be tiled in one cell and floating in another.
- A floating entry is a tree `child` (DEC-189), so it can travel as tiled
  children do.
- The box is per window (DEC-180, QUE-004), in fractions of each cell's padded
  area. Two cells holding the same floating window therefore never hold
  conflicting boxes, but the same fractions give different pixel sizes on
  outputs of different size.
- Stacking and the active layer are derived from the seat's occurrence history
  (DEC-181, DEC-182), so a graft that merges cells must say what happens to
  the history entries of the vanished cell.
