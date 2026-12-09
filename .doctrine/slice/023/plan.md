# Plan — shadow for every gapped window

Four steps, each saying what it must show when it is done. TDD: the tests are
written to steer the step and are kept. `just gate` after every step.

The prototype keeps the shipped style value, `(offsets colour)`, and changes
what casts and where the strips start. The style shape the end state names
(an x and a y offset, an opacity, a colour) is left to promotion.

## 1. Strips flush with the border box

`shadow-strip-rects` answers the border box grown by D to the right and D
down, less the border box: the right strip from the box's top edge, the bottom
strip from its left edge. Each layer then lies inside every larger one, where
today the inner layer sticks out past the outer one at the bottom-left and
top-right corners (the user's look note, 2026-12-09).

**Shows:** for the usual box and for boxes smaller than D, the strips are the
grown box less the border box, each pixel once; with ascending offsets each
layer's pixels lie within the next layer's; a float's strips are still planned
from its border box and follow the size its client reports.

## 2. Tiles cast, clipped to their tile

`shadow-strips` covers visible tiles with area as well as floats, each tile's
strips cut to `leaf-outset` of its placement (D1).

**Shows:** a gapped tile has strips inside its tile and none outside it; a
style with `inner-gap` 0 gives a tile none; an offset larger than the gap
share is cut at the tile's edge; a float's shadow is whole; hidden entries,
entries without area and a plan showing a zoom give none.

## 3. Hit state

No change to `src/model/plan.lisp`; tests on both sides.

**Shows:** `hit-tile` answers nil for every pixel of a tile's shadow strips;
headless, a click on a float's shadow still focuses the tile beneath it.

## 4. Gate, perturbation, look

**Shows:** `just gate` and `just perturb` green (POL-001, POL-002); then the
nested session (design § 5) with the user: offset, opacity and colour on a
gapped tiling, a float over tiles, a small gap, a large one. What the screen
says goes in `notes.md`, with the settings that produced it.
