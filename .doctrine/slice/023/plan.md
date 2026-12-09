# Plan — shadow for every gapped window

Six steps, each saying what it must show when it is done. TDD-lite: the tests
are written to steer the step and are kept. `just gate` after every step.

## 1. The style value

`style` gains `shadow` and loses `float-shadow`: `checked-shadow`, the
`style-shadow` reader, the package exports, `default-style`, and the
perturbation row.

**Shows:** `t/style.lisp` proves the shipped default, a legal value of each
sign, `nil`, and a refusal for each bad shape (offsets not two integers,
opacity outside [0, 1], a bad colour); the derived fill colour is
`#xRRGGBB` + `round(opacity × 255)`; `just gate` is green with the
`:float-shadow` references gone.

## 2. Strips for an `(x y)` of either sign

`shadow-strip-rects` takes `(dx dy)` and answers the strips of D3; `shadow-key`
loses its layer; `window-shadow-strips` draws one layer.

**Shows:** for each sign combination and for the boxes smaller than the
offset, the strips are the moved box less the border box, each pixel once; a
float's strips under a positive offset keep the rects SL-016 recorded.

## 3. Tiles cast, clipped to their tile

`shadow-strips` covers visible tiles with area as well as floats, each tile's
strips intersected with `leaf-outset` of its placement.

**Shows:** a gapped tile has strips inside its tile and none outside it; a
style with `inner-gap` 0 gives a tile none; an offset larger than the gap is
cut at the tile's edge; a float's shadow is unclipped; hidden entries, entries
without area and a plan showing a zoom give none.

## 4. Hit state

No change to `src/model/plan.lisp`; tests on both sides.

**Shows:** `hit-tile` answers nil for a point in a tile's shadow strip that no
`hit-rect` holds, and the tile beneath a float's shadow for a point in both;
headless, a click on a shadow pixel in a gap does not focus the window that
casts it, and one on its border does.

## 5. Gate and perturbation

**Shows:** `just gate` and `just perturb` green (POL-001, POL-002).

## 6. Look

Hot-load or nest (design § 5) and iterate with the user: offset, opacity and
colour on a gapped tiling, a float over tiles, a small gap, a large one.
Record what the screen says in `notes.md`, with the settings that produced it.

**Shows:** a screenshot the user accepts, or a note of what reads badly and
which of D1/D2 it indicts.
