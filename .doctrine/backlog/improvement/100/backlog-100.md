# IMP-100: Round plan edges half-up so equal exact widths publish at most one pixel apart

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Context

`round-rect` (`src/model/geometry.lisp`) rounds each edge with CL `round`,
halves to even. That is not translation-invariant: two tiles of equal exact
width can publish two pixels apart. Found by RV-081 F-2 on SL-019's centred
master-stack: nested at origin 67½, exact side widths 51, 168, 51 publish as
50, 168, 52.

Rounding every edge as `floor(x + 1/2)` makes a published width depend only on
the exact width and the origin's fraction: it is always ⌊w⌋ or ⌈w⌉, so equal
exact widths publish at most one pixel apart, and the rects still partition.
`round-rect` is the one rounding the leaf step and `sendable-rect-p` share, so
the change is one function; tests pinning published pixels may move.

SL-019 states the two-pixel bound and does not change the rounding.

## Sketch (agreed, user, 2026-12-29)

One change settles this item and IMP-176.

- `round-half-up` in `src/model/geometry.lisp`: `(floor (+ n 1/2))`. `round-rect` uses it
  for its four edges. Nothing else in `src/` changes: every published tile is rounded there.
- Why it settles both: rounding half up commutes with a whole shift, which rounding halves to
  even does not. So a whole extent stays whole wherever it starts (IMP-176: 51.5 to 88.5 is
  52 to 89, 37 thick, and the bar is 21), and equal extents differ by at most one pixel.
- New tests, red first: IMP-176's example, and a property over `round-rect`: a whole extent
  is kept, and any extent w comes out as its floor or its ceiling.
- `is-columns-tile` in `t/plan.lisp` tightens from 2 pixels apart to 1.
- SPEC-002 says "Common Lisp `round`, ties to even"; it is to say ties up.

**Measured with a prototype (not kept):** 62 checks in 25 unit tests fail. Those read are
values pinned to the old rounding, none a broken rule. Three kinds:

| kind | what to do |
|---|---|
| tests with stated pixels, most of them the float worked example (y 294.5: 294 becomes 295, height 522 becomes 521) | restate the numbers |
| the properties' oracle, `rounded` in `t/properties.lisp`, which repeats CL `round` | round half up there too, written out and not by calling the code under test |
| `t/zero-style-corpus.sexp`: 20 of 200 recorded plans move, by at most 1 pixel | record those 20 again, after checking that each differs by rounding alone; from the evaluator they were first recorded with (`c3630331`), its rounding changed and nothing else, since the file's header forbids a later one |

The integration suite was not run on the prototype.

**What the user sees:** a tile edge that falls on a half pixel may sit 1 pixel further right or
down than today. Nothing else moves.

## Done (2026-12-29)

As sketched, with IMP-176. The original evaluator, unchanged, reproduced all 200 recorded
plans; with only its rounding changed, 20 of them moved, each number by exactly 1, and
today's evaluator agrees. Gate, integration and the default-perturbation run are green.

Whole insets now commute with the rounding, so the tests that a tile is rounded before it is
inset, or before a title is cut from it, can no longer tell the two orders apart. Either
order gives the same pixels.
