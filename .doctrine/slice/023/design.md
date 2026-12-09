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

- **The float shadow as shipped.** `style-float-shadow` is `(offsets colour)`:
  one positive integer per layer, applied to both axes, with the opacity in the
  colour's alpha byte (`src/model/style.lisp:41,116-129`). A layer drew the
  border box moved `d` right and down, less the border box, as a right strip
  and a bottom strip; `shadow-strips` made them for visible `:floating`
  entries with area, and for none when the plan shows a zoom
  (`src/model/chrome.lisp:308-360`). D7 changes the strips; D6 extends what
  casts.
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

Deferred to promotion (2026-12-09): the prototype keeps `(offsets colour)` and
its layers. What only the screen can answer is whether a shadow on a tile
reads; the shape of the style value is pure model code, settled with tests
when the slice is promoted. The config handle `float-shadow` keeps working.

Open for the promotion design (review RV-104, F-1): one pair does not say how
thick a shadow is. The built formula (D8, D9) needs two quantities — a throw
`(x y)` and a growth D per layer — and the pair gives only the throw. How
thickness is expressed is a question for the promotion design, not a patch on
this slice.

**D3. Offsets of either sign.** `shadow-strip-rects` takes `(border-box d
&key offset)` and returns up to two strips, disjoint and — for a box at least
as big as its throw — together the shadow less the border box, pixel for pixel:
the property `t/chrome.lisp` checks. Their shape is the one D7 to D9 settled,
not the moved box's: the border box thrown by `(x y)`, then grown by D right
and down, less the border box — `:right`, the box's right edge down from `y`
below its top, `x + D` wide and reaching `D` below its bottom; then `:bottom`,
from `x` right of the box's left edge, `y + D` deep, absent when the box is
narrower than the throw. A box smaller than its throw casts less than that: a
box narrower than `x` has no bottom strip and no shadow under its bottom edge,
and a box shorter than `y` has a right strip that starts below its bottom edge
and leaves the corner bare. No window in a plan is taken to be that small (the
test helper says so, `t/chrome.lisp`). Either sign moves the throw's ends in
from the box's left and top edges or out past them; with a negative throw the
thrown box is not inside the border box and two strips no longer cover it, so
the prototype builds non-negative throws only (D8). Each strip keeps its layer
in its key, `(shadow-key window layer edge)`, which is what the overlap oracle
reads to exempt one shadow's layers from each other (review RV-104, F-9).

**D4. Hit state is not touched.** Nothing in `src/model/plan.lisp` changes;
the shadow stays outside `hit-rect` and keeps its empty input region. Step 4 of
the plan proves it on both sides rather than asserting it.

**D5. A plan showing a zoom casts no shadow**, as today.

**D6. A tile's shadow never paints over a tab bar.** A tile's strips are cut
by every placed bar's box, as well as by its own tile. The overlap oracle
(`chrome-fills-do-not-overlap` in `t/properties.lisp`) found the shape: a
window top inside a bar's outer band (ISS-006) has a tile whose top lies above
the bar's lower edge, so its right strip ran into the bar. A strip keeps its
rect; its picture holds the pieces left (`box-minus`, `cut-box`). Floats are
not cut: they lie above everything.

**D7. A layer is the border box grown by D right and down, less the border
box** — not the box moved by D, as shipped. The user's look note, 2026-12-09:
the inner layer stuck out past the outer one at the bottom-left and top-right
corners, which stopped the shadow feeling like it had depth. Moved, each
layer's strips began D px in from those corners, a larger layer further in
than a smaller one; grown, the right strip starts at the box's top edge and
the bottom strip at its left, and a layer lies inside every larger one. This
changes the float shadow too.

**D8. The shadow is thrown by an offset before its layers grow it.** The
user's look note, 2026-12-09, on the D7 build: the ends at the bottom-left and
top-right corners were 100% flush with the border edges, no offset. A layer is
the border box thrown by `(x y)`, then grown by D right and down, less the
thrown box: the shadow starts `x` px in from the box's left edge and `y` px in
from its top one, and reaches `x + D` right and `y + D` down. Every layer
starts at the thrown box, so the ends stay shared and a layer still lies inside
every larger one (D7 holds).

The style value has no room for a throw (D2 and D3 are deferred), so the
prototype holds it in `orrery.model::*shadow-offset*`, `(0 0)` by default, and
the config's `float-shadow` takes `:offset`. That is a reach into the model: it
marks D3's gap, and promotion replaces it with the style value. Non-negative
only for now — with a negative throw the thrown box is not inside the border
box, and two strips no longer cover it.

Not built, to be judged by eye: throw, then grow on all four sides, which
feathers the ends. Its outer layer would start `x - D` from the left edge,
flush or further out — the opposite of what was asked.

**D9. A thrown layer is cut by the border box, not by the thrown box.** The
user's look note, 2026-12-09, on the D8 build with throw `(2 6)` and layers
`(4 8)`: on a tile the right band stood 2 px off the ring with 2 px of shadow
showing, and the bottom band was gone. Cutting by the thrown box opens a gap of
the throw between the box and its band on each side; on a tile, where the
shadow has only half the gap beyond the box, a band that starts past that
clip is cut away whole — the bottom band at throw 6 starts 2 px beyond it.
Cut by the border box instead, each strip lies against the box along one edge
(the right strip from its right edge, the bottom strip from its bottom edge),
reaches `x + D` right and `y + D` down, and still starts `x` in from the box's
left edge and `y` in from its top one. The ends stay shared across layers and
a layer still lies inside every larger one (D7 and D8 hold). A box narrower
than the throw casts no bottom strip.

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
`.worktrees/shadow-proto`. The user's choice, 2026-12-09: **nested**, so that
nothing in the live session is redefined (ISS-003, IMP-046). `just nested` from
the workspace starts a river in a window and prints the `WAYLAND_DISPLAY` to
start orrery against. The look is then tuned with the `float-shadow` handle of
the config, which works unchanged, the style value being the shipped one.
Hot-loading the workspace's `src/model/chrome.lisp` into the live session
remains the quick way, for whoever accepts the risk.

## 6. Deliberate rough edges

- `leaf-outset` inverts `leaf-placement` only up to `round-rect`, so a tile's
  clip may sit a pixel off the true tile. Not corrected.
- No softness or rounding: the picture is one flat fill per piece.
- The layers still stack in one colour: a smaller layer darkens the inner band
  of a larger one. That is the shipped value, kept (D2 deferred).

## 7. Code impact, as built

| path | change |
|---|---|
| `src/model/chrome.lisp` | `box-minus`, `cut-box`; `shadow-strip-rects` flush with the box (D7), thrown by `*shadow-offset*` or its `:offset` (D8) and cut by the box (D9); `window-shadow-strips` takes `:bounds` and `:cuts`; `shadow-strips` covers tiles and floats, a tile's cut to its tile (D1) and by the bars (D6), and takes the placed bars its caller has |
| `t/chrome.lisp` | the shadow tests: the grown box, layers nesting, tiles casting and cut, the bar cut on both sides (a tile's shadow never over a bar, a float's shadow whole under one), the throw's domain, hit state |
| `t/fixtures/plans.lisp` | `stacked-shadow-layers-p`: the overlap oracle admits the layers of one shadow, one strip per layer |
| `t/properties.lisp` | `gen-chrome-style` states its float shadow and a seeded throw, the `plans-with-shadows` reach guard, `chrome-fills-do-not-overlap` |
| `t/properties.lisp` | the properties state their shadow: `gen-style` draws one, the bar exemplars cast one, the invariant reaches a shadow meeting a bar |
| `src/model/plan.lisp` | none — D4 |
| `src/model/style.lisp`, `src/packages.lisp`, `src/wm/cell.lisp`, `scripts/perturb-defaults.lisp` | none — D2 and D3 deferred to promotion |
