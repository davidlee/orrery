# Design: accordion fold animation (prototype run)

Serves IMP-103 (a pure motion layer over the plan). The question: does a
focus change in an accordion read better when the old child folds and the new
one unfolds over 180 ms, ease in-out, with the mask and the chrome moving as
one?

## What the code already gives (research, 2026-12-22)

- **The mask exists.** `window-render-operations` (`src/model/plan.lisp`)
  sends every visible window a `:clip`, its placement in the window's own
  frame, through `set_content_clip_box`: rendering state, per frame, no client
  round-trip. River re-places the inner border around the clipped box.
- **Content stays top-anchored.** `align` (`src/model/geometry.lisp`) puts a
  client larger than its rect at the rect's origin. A child shorter than its
  client shows the client's top rows: an unfold reveals downward, a fold hides
  upward.
- **No resize mid-fold.** A folded child's bar takes its whole tile, so its
  client rect has no area and `arrange-operations` proposes it nothing. The
  folding child keeps its client size throughout. The unfolding child is
  proposed its open size at once, in the manage sequence; until its client
  commits, the clip covers the difference.
- **Chrome and windows come from one plan.** `render` derives both window
  operations and `tier-chrome` from `wm-tiers`, whose plans are
  `cell-frame-plan`. The strip slide (SL-037) already draws motion this way:
  a frame plan per render, a ticker that asks for manage sequences while
  `wm-motion-handoff` is full.

## The decision

**Animate by evaluating the layout at an in-between fold**, not by moving
placements after the fact. A plan carries windows, container entries and bars
(`plan-with :windows :containers :bars`); editing a finished plan would repeat
the leaf step and the bar derivation. Evaluating again with the accordion's
child rects replaced gives all three consistently. Mask and chrome are then
pixel-synced by construction: same plan, same render, same `render_finish`.

```
target plan (stored, arrange proposes from it)
        │
render: evaluate the cell again, *frame-placements* bound
        │   rule-placements → accordion placements → tween → frame placements
        ▼
frame plan ──► frame-plan (strip offset) ──► window ops + chrome, one render
```

## The shape

1. **A hook in `rule-placements`.** `*frame-placements?*`, a function of
   (container, placements) answering placements; identity by default. Called on
   the rule's placements in the rule's own space, before the outsets. Reaching
   evaluation by a special variable is a gap (DEC-223): a real form would pass
   the fold state in `plan-inputs`.
2. **The tween, pure** (`src/model/animation.lisp`, beside the strip motion).
   - The state of one accordion is its child **edges**: the n+1 y positions
     that bound its children. Edges, not heights: each edge rounds once, so
     neighbours always abut and the sum never drifts by a pixel.
   - `fold-motion?`: from-edges, to-edges, start, duration, easing.
   - `edges-at?`: each edge eased from `from` to `to`, rounded.
   - `fold-placement?`: a child at a frame height above the strip is **open**
     (visible, a strip-high title); at or below it, it is the target's
     **folded** placement. An open child of no content height is never made:
     a zero-area clip box disables the clip.
   - `fold-after?` (record, target placements, instant) → frame placements and
     the next record. Target edges equal to the record's: the motion goes on.
     Different: a new motion **from the edges drawn at this instant**, so a
     focus change mid-fold turns around smoothly. Child count changed, or no
     record: at rest.
3. **Easing.** `:cubic-in-out` and `:expo-in-out` join `easing-remaining`. The
   accordion takes `:duration` (220) and `:easing` (`:expo-in-out`) from its
   params, as a run does; `fold-after` gives the defaults.
4. **Render.** `wm-drawn-folds?` beside `wm-drawn-strips`, keyed by container
   id, advanced in `advance-strips` from one reading of the motion clock.
   `cell-frame-plan` evaluates with the hook bound when a fold moves, then
   shifts by the strip offset. `signal-motion` keeps the handoff full while a
   fold moves, so the existing ticker drives it.

## Scope edges (deliberate)

- **Window children only.** An accordion holding a container snaps: its
  subtree would be squeezed, not masked.
- **Vertical accordion only**: the only axis it has.
- **Hit-testing reads the frame plan** during a fold, as during a slide (DEC-332).
  *Corrected by RV-309 F-3:* this said the target plan. A press in mid-fold is safe,
  since the child pressed opens to a rect that contains where it was drawn (F-5).
- **An accordion whose own rect changes does not fold** (DEC-488, RV-309 F-1).
- **The bar's look may jump** at the frame a child crosses the strip height
  (folded strip ↔ title). Look first; fix if it shows.
- **Popups escape the clip** (river: `popup_tree` is a sibling).

## Alternatives that lost

- **Move placements in the finished plan** (as `moved-plan` does for x). Bars
  and leaf insets would need a second derivation; the sync would be by care,
  not by construction.
- **Resize the clients each frame.** `propose_dimensions` needs a manage
  sequence and the client's commit; clients snap to cells. Not frame-exact.
- **A fold parameter in the accordion rule.** Couples rule to time; the hook
  keeps rules pure and time-free, and could serve other rules later.
