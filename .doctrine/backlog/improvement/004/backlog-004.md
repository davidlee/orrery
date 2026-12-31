# IMP-004: Multiple outputs

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** outputs tracked with add/remove (`src/river/river.lisp:52,157`) [read] and published to workspace groups (`src/wm/workspaces.lisp:53`) [read]; layout still one `laid-out-output` (`src/wm/wm.lisp:311-326`) [read]; context still one cell (`src/wm/context.lisp:44`) [read]. SL-030 done, pad is an overlay context [inferred].
- **Left:** Per-output cells/areas/layouts, moving windows and focus across outputs, crossing output edges in directional focus.
- **Out of date in the text below:** stale: "Where the pad slot lives" candidates (a)-(c) superseded — pads are overlay contexts (DEC-252), not seat slots.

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

## From RFC-003's Outcome (2026-12-08)

- **A pad across displays.** ADR-005 gives a context one cell per output. A
  pad (IMP-114) toggled on a second display should show the same windows, so
  a pad wants one floating layer whichever display shows it. Decide whether
  some contexts have one cell for every output.
- **Where a focus was shown.** Focus history entries are `(cell . window)`
  (DEC-095). With several outputs an entry may also need the place it was
  shown, so that "what has focus on this display" and "this context's focused
  output" (DEC-093) are filters over one list. The user's direction: keep the
  history global, record what a filter could need, read it through named
  filters.
- **Workspace groups.** One group over every output fits a single current
  context. A per-output current context means a group per output and, since
  river-workspace-v1 puts a workspace in one group, a workspace per cell.

## A pad on several outputs, 2026-12-10 (RFC-003 review)

Today a context has **one** cell (`context-cell`, DEC-093), holding tree,
floating list, last plan and camera. ADR-005's target is a cell per
(context, output), and that is this item's work. Until then "the pad is open on
output B" can only mean the same cell, evaluated in B's area.

The user's leaning: **a pad is open on at most one output at a time**; toggling
it on B moves it there. That keeps the cell model and ADR-005 intact and leaves
one piece of devil — the cell's dimensions change:

- Tiled structure is derived, so it re-evaluates; there is no stored geometry
  to fix.
- Float boxes are fractions of the padded area (DEC-180, DEC-184), so they
  rescale, and a window that sat comfortably in a large output may leave a
  small one.
- The camera (strip translation) is in plan units and can leave content
  offscreen.

Geometry already has the per-box rule: a float is scaled, then `clamp-box`
keeps at least a minimum visible margin inside the area (DEC-185, margin a
style value). A pad moved to a smaller output needs the **whole-plan**
analogue — keep the relative layout and move the plan, rather than clamping
boxes one at a time until the composition is gone. One pure function over a
plan and an area: find the containing rect of every placed element, translate
the plan so that rect sits inside the area by the margin, and report rather
than guess when the content cannot fit at all. Name it when this slice starts:
it is arithmetic that gets rediscovered by hand if it stays prose.

The other honest option — shared structure, per-output presentation — is the
minimal version of RFC-003's dropped split. Record why it was rejected when
this item is designed, rather than leaving it to be re-proposed.

## Where the pad slot lives (open, 2026-12-10)

Not settled. `seat` is a proxy with no output field, `laid-out-output` is "the
first one river has sized", and `wm-seats` is a list: orrery shows one output, so
"per display", "per seat" and "global" are the same object until this item
lands. The three candidate homes, from RFC-003 §2.8:

- **(a) slot on the seat**, the pad shown on the seat's output. Needs a
  seat→output fact; if a river seat is not bound to an output, this is a
  fiction.
- **(b) slot keyed by output**, beside `wm-outputs`, with one plan and camera
  per output. That is the shared-structure option above, and it costs one cell
  per context.
- **(c) slot on the seat, recording the output it is shown on.** Nothing new is
  needed, one pad is open at a time, and toggling it on B moves it — the user's
  lean, written down as state.

Lean: **(c)**. Decide it with the rest of this item, not before, and check river's
seat model first when the source is available.

## In v1 (user, 2026-12-31)

RFC-009's OQ-4: the user is buying a second display soon and has spares, so this moves from
`scope:post-v1` to `scope:v1`. Until then it can be built and tested with one display:
`WLR_HEADLESS_OUTPUTS=2` gives headless river two outputs, which a client in it sees (run
2026-12-31). Not tried: `WLR_WL_OUTPUTS=2` for a nested river, and disabling an output through
river's output-management protocol to test a removal.

### What a context switch does to the other output (user, 2026-12-31)

Asked: (A) one current context across every output, as ADR-005 has it, or (B) a current context
for each output, as i3 and xmonad have it. The user: "A. I think is right as a default but I'll
probably want flexibility here".

So A is the default, and the design must leave room for departing from it. Which departures is
not settled. One was offered and not ruled on: a toggle that keeps an output as it is while the
context changes. ADR-005 already asks for one accessor for the current context, so that a later
move to B changes one place.
