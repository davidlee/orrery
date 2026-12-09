# Design — shadow for every gapped window

**Abbreviated, informal.** A prototype run per `PROTOTYPE.md`, serving IMP-119:
this records the decisions and the mechanism, not a managed design run — no
gate, no review round. Revise it in place as the work teaches; the scope it
serves is `slice-023.md`.

## 1. The question

A float casts a shadow; a tile does not (SL-016 § The shadow, DEC-184). Does a
shadow on a gapped tile read as depth, or as clutter? And is
`(offset opacity colour)` the right shape for the style value?

## 2. What the code and river already do

- **The float shadow today.** `style-float-shadow` is `(offsets colour)`:
  one positive integer per layer, applied to both axes, with the opacity in the
  colour's alpha byte (`src/model/style.lisp:41,116-129`). A layer draws the
  border box moved `d` right and down, less the border box, as a right strip
  and a bottom strip; `shadow-strips` makes them for visible `:floating`
  entries with area, and for none when the plan shows a zoom
  (`src/model/chrome.lisp:308-360`).
- **Where it is drawn.** A `:window-below` origin asks river for
  `get_decoration_below` and gives the surface an empty input region
  (`src/wm/chrome.lisp:228-264`).
- **Where river stacks it.** A window's below-decorations are children of the
  window's own scene tree, under its surfaces: over everything below the
  window, under everything above it (`river/Window.zig:305-316,689-710`). The
  focused tile is raised (`raise-operations`), so an unclipped tile shadow
  would fall on a neighbour or be covered by it depending on focus.
- **What clips it.** Only the window clip box, which orrery leaves empty: SL-022
  clips content with `set_content_clip_box` precisely so that chrome survives
  (`river/Decoration.zig:140-171`, `src/model/plan.lisp:826-834`). Chrome that
  must not show is drawn less, with `box-overlap` / `clip-fills`
  (`src/model/chrome.lisp:66-95`).
- **Hit state.** `hit-rect` is the placement grown by the rings drawn; the gap
  and the shadow hit nothing (`src/model/plan.lisp:711-745`).
- **Gap room.** A placement is its tile inset by the gap share and the reserved
  ring width; `leaf-outset` inverts it (`src/model/plan.lisp:264-292`).

## 3. Decisions

**D1. A tile casts a shadow, clipped to its own tile.** The strips of a tile
are intersected with `leaf-outset` of its placement. The shadow then fills
exactly the room the gap gives it: with `inner-gap` 0 the tile is the border
box and no item is made, and no offset, however large, reaches a neighbour.
Floats stay unclipped — they lie above everything.

**Chosen 2026-12-09: this clip, (a) among the three below.** The consequence,
accepted: a tile's shadow is at most the gap share deep — `ceil(inner-gap / 2)`
right and bottom, `floor(inner-gap / 2)` left and top — so the gap, not the
style offset, sets its depth, and `inner-gap` 0 casts none. Thick shadows are
not wanted today; the look step says whether half the gap reads.

**D2. `:shadow ((x y) opacity colour)` replaces `:float-shadow`.** nil for
none. `x` and `y` are integers of either sign; `opacity` is a real in [0, 1];
`colour` is a colour designator whose alpha is replaced by the opacity
(`alpha = round(opacity × 255)`). The reader is `style-shadow`.

One layer, not a list: the user's end state names three knobs, and the layers
were a two-step stand-in for softness. Softness is a later question — a
picture is `:fill` and `:text` steps, and a blur is neither.

**D3. Offsets of either sign.** `shadow-strip-rects` takes `(dx dy)` and
returns up to two strips: the moved box's x-range outside the border box's,
across the moved height (`:right` or `:left`); then the border box's x-range
across the moved y-range outside the border box's (`:bottom` or `:top`). The
two are disjoint and together are the moved box less the border box, pixel for
pixel — the property `t/chrome.lisp` already checks. The key loses its layer:
`(shadow-key window edge)`.

**D4. Hit state is not touched.** Nothing in `src/model/plan.lisp` changes;
the shadow stays outside `hit-rect` and keeps its empty input region. Step 4 of
the plan proves it on both sides rather than asserting it.

**D5. A plan showing a zoom casts no shadow**, as today.

## 4. Alternatives that lost

- **Unclipped tile shadows.** The look would depend on stack order and on
  whether the offset exceeds the gap share. D1 removes both.
- **(b) Clip against the other windows' border boxes**, not the own tile. The
  shadow fills the whole gap and never touches a neighbour's ring or content.
  Pure geometry over the plan, but it needs rect subtraction and care where a
  diagonal neighbour's ring meets a strip. Held back with (a): half the gap is
  enough today.
- **(c) A shadow surface under every window**, so it shows wherever nothing
  covers it. The user's read, 2026-12-09: likely the most correct and the
  intended API, but not motivating yet. It is z-order rather than geometry:
  river's `river_node_v1` has `place_below` (protocol v7), orrery uses only
  `place_top` today, and the shadow would be a shell surface with per-render
  ordering rather than a window's below-decoration.
- **Layers, each with an `(x y)`.** Keeps the stepped edge of today's float
  shadow, at the cost of a shape the end state does not name. If one flat fill
  reads badly, the look step says so and layers return as a follow-up.
- **A shadow scaled to the gap share.** Shadow size would vary with the gap;
  clipping is simpler and says what it means.
- **A second style value for tiles.** Two knobs for one thing.

## 5. How it gets looked at

The live session runs from `~/dev/orrery`; the prototype is in
`.worktrees/shadow-proto`. Two ways, the user's choice:

- **Hot-load** the workspace's `src/model/style.lisp`, `src/model/chrome.lisp`
  and `src/wm/cell.lisp` from SLY, then `(set-style :shadow '((4 6) 1/8
  "#000000"))`. Cheap, but redefines functions in a running session (ISS-003,
  IMP-046).
- **Nested**: `just nested` from the workspace, and start orrery there against
  it. Slower, and nothing in the live session is redefined.

## 6. Deliberate rough edges

- `leaf-outset` inverts `leaf-placement` only up to `round-rect`, so a tile's
  clip may sit a pixel off the true tile. Not corrected.
- A tile under a tab bar: the bar lies outside the tile, so the shadow cannot
  reach it.
- One flat fill per strip; no softness, no rounding.
- `float-shadow` is gone, not aliased: a config or test naming it breaks. A
  prototype may do that; promotion decides whether it stays.

## 7. Code impact

| path | change |
|---|---|
| `src/model/style.lisp` | `shadow` slot, `style-shadow`, `checked-shadow`; `float-shadow` removed |
| `src/model/chrome.lisp` | `shadow-strip-rects` takes `(dx dy)`; `shadow-key` loses its layer; `shadow-strips` covers tiles (clipped) and floats |
| `src/packages.lisp` | the two exported names |
| `src/wm/cell.lisp` | `default-style` |
| `scripts/perturb-defaults.lisp` | the style row (STD-001) |
| `t/fixtures/styles.lisp`, `t/style.lisp`, `t/chrome.lisp`, `t/chrome-applier.lisp`, `t/chrome-headless.lisp` | the shadow tests and fixtures |
| `src/model/plan.lisp` | none — D4 |
