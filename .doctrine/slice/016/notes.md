# Notes SL-016: Floating core: per-window fractional boxes above the tiles, published in the plan

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

## 2026-12-07: inquiry state before drafting

Design run `dr-01a24d1a-fc67-75b0-a2d3-42b827d36b3a`, revision 27, stage
inquiring. All 13 nodes are resolved (DEC-180..DEC-192). Governance-confirmed
and graph-reviewed are current. **The user has not yet given
`sufficiency-accepted`**: ask for it, record it, then draft.

A sufficiency review of the map added inq-9..inq-13 and settled them:

- DEC-188: layers bind directional focus and cycling only. `focus-last` and
  `switch-window` cross layers. Tree-edit commands do nothing on a float.
  Cycling among floats uses the floating list's stored order, not stacking
  order (recency), or `focus-previous` oscillates.
- DEC-189: a floating entry is a tree `child` (item, weight unused, marks).
  `show-floating` places items through a step factored out of `evaluate`'s
  `visit` (`src/model/plan.lisp:306-317`). No container path is built.
- DEC-190: adopt, attach and unfloat pass the same anchor, the cell's most
  recently focused tiled window, to the shared placement function.
- DEC-191: floats stay tiled to their client (`src/wm/wm.lisp:343`).
- DEC-192: the clamp stays; placement classes and the `plan-neighbour`
  off-screen filter leave the slice.

The draft must state the refined form of older decisions, whose records were
not edited:

| Older | Refined by |
|---|---|
| DEC-180: entry is `(window, marks)` | DEC-189: entry is a `child` |
| DEC-181: `show-floating` places windows | DEC-189: it places items |
| DEC-183: tiled anchor for unfloat | DEC-190: same anchor for adopt, attach |
| DEC-185: placement classes and filter | DEC-192: withdrawn |
| DEC-186: marks copied on toggle | DEC-189: the `child` moves with its marks |

The draft must also state:

- The invariant: a window occurs at most once per cell, as a tree leaf or a
  floating entry. DEC-180 implies it; IMP-004 depends on it.
- The departure from RFC-001's third thesis: the box is per window for now,
  read and written by `(cell window)`; per occurrence is the direction
  (REQ-016 as amended by REV-018, IMP-094).
- The size risk: 6–8 phases by the agent's estimate; shadows (DEC-184) are the
  most separable part.

Checked 2026-12-07: `river-window-management-v1.xml` has `get_decoration_below`
(line 687), `set_position` with negative coordinates (1317) and the decoration
z-order (1199). orrery calls only `get_decoration_above`
(`src/wm/chrome.lisp:241`).

Raised from this inquiry: IMP-092 (`swap-last` with floats and zoom), IMP-093
(floating containers), IMP-094 (per-occurrence boxes). IMP-091 (slice B) and
IMP-004 (hot-plug) carry notes. IMP-052 is no longer partly fulfilled here.
