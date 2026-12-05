# IMP-053: Floating: store boxes as fractions of the usable area and publish them into the plan

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From `docs/GLIVER-VS-ARGEN.md` §5.11, §5.12.1 and §8, re-read against the tree
as built. No other item covers floating; PRD-001 §6 requires it ("toggling float
lifts a window above the tiled layer at its last floating geometry; modifier
plus drag moves it; modifier plus secondary drag resizes it").

Two decisions to take, both of which the note has already answered for a
comparable WM.

**1. The box is a fraction of the usable area, not a pixel rect.** Umbriel keeps
position and size as fractions and rescales on output resize, strut change and
scale change; gliver keeps absolute pixels and needs a repair pass at every
reload, which also loses sub-pixel remainders and grows gaps. Fractions make
geometry a function of `(fraction, usable, gap, border)` — nothing to repair.

**2. The boxes reach the plan.** ADR-005 puts floating boxes on the cell ("each
cell owns one layout tree, its floating boxes and its view state"), which is
right: argen's `floating_rect` lives on the occurrence, not the window, and a
window can be tiled in one cell and floating in another. But per-cell boxes are
a second source of rects beside the tree, and §5.11's lesson is that one
published plan serves five consumers. If floating rects sit beside the plan
rather than in it, direction focus, hit-testing (IMP-041), chrome drawing and
any future geometry query each grow a second path — which is exactly the
container-geometry-versus-usable-area-versus-window-size drift the note
criticises gliver for.

So: the plan gains the floating box, and its window entries are the one place
anyone reads a window's rect. That also reintroduces the question IMP-052
raises — a floating window's rect is its own, not a tile, so "on screen" and
"clipped" are computed against that rect, not against a parent's.

Related, from the same section: a layout may decline to place a window
(Umbriel's `targetBox` returning empty for stacking mode), and the plan falls
back to the window's own box. Orrery's rules have no such answer today. Whether
floating is "a rule whose leaves read stored boxes" or "windows outside the
tree" is the fork to take explicitly; ADR-005 implies the second.

Constraints to carry in: the plan must stay cell-scoped — no global "one rect
per window" index, since a window can float in one cell and tile in another
(ADR-005 already states this); and a window keeps its floating box while it
lives in a tiled cell, restoring it on return.

Trigger: the floating slice.

## Relations

- References ADR-005, IMP-041, IMP-052, IMP-010, PRD-001 REQ-016.
- Related to IMP-030 (fullscreen), which also needs a remembered previous
  placement.
