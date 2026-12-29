# ISS-030: Camera property fails on a zero-width recent tile at the strip's far end (property seed 4)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** reproduction workspace `shadow-proto` is absent from `.worktrees` and SL-023 is done, so "before its changes are merged" is stale; property path/name still valid.


## Problem

`the-camera-shows-the-recent-tile-and-keeps-still-when-it-is-in-view`
(`t/properties.lisp`) fails for one generated plan: the recent tile has no
width and sits past the right end of the view, and the recorded camera does
not bring it in.

Found while reviewing SL-023's shadow prototype, by running the properties
suite on seeds other than the fixed one. The prototype's `gen-style` draws a
float shadow, which shifts the random stream, so seed 4 now generates a
different plan; the plan that fails has nothing to do with shadows (the camera
property never reads `style-float-shadow`).

## Reproduction

In the `shadow-proto` workspace, before its changes are merged:

```lisp
(let ((orrery/tests::*property-seed* 4))
  (run! 'orrery/tests::properties))
```

The failure:

```
THE-CAMERA-SHOWS-THE-RECENT-TILE-AND-KEEPS-STILL-WHEN-IT-IS-IN-VIEW in PROPERTIES []:
     (RUN-H (:MARGIN 49) 0 (1 3)
       ((SHARE-H NIL 2
                 ((OVERLAY NIL (3 4) (4 2)
                           ((MASTER-STACK (:RATIO 3/5 :LEFT-MAX 6) 5 6) 2)
                           ((MASTER-STACK (:RATIO 19/20 :LEFT-MAX 5) (7 5/2)
                                          (8 2) (9 5/2))
                            1/3))
                  2))
        2/3)) in #S(RECT :X -1017/8 :Y 150 :WIDTH 1631 :HEIGHT 607), history (9 7 15 12):
     the tile (1503 194 0 525) is out of view -127..1498
```

The view spans `-127..1498`; the tile's left edge is at `1503`, 5 px beyond
it, and its width is 0.

## Question

Which side is wrong is not settled:

- **The model** could be expected to bring even a zero-width tile into view —
  moving the camera 5 px would put it at the right edge.
- **The property** could be expected to skip a tile with no area, as the shadow
  and ring code does (`has-area-p`), since nothing of it can be seen.

Either way the property should not fail on a generated plan.

## Not a regression of SL-023

The default seed passes with and without the prototype. The failing plan is
generated only because the stream shifted; `main` at seed 4 passes because it
generates a different plan.

## Resolved, 2026-12-29: the property was wrong

The recorded tree still failed after the rounding change (IMP-100): 1,367 of 20,000
generated styles and cameras, each with a recent window 0 wide and hidden. (The item does
not record its style or previous camera, and its exact numbers did not come up.) Seeds 25, 67
and 110 failed too.

The tile is no wider than its gap share and rings, so its window's empty rect starts past
the strip's end, where the camera rightly stops. The "in view" clause now asks nothing of a
window with no width; the clauses on the strip's ends and on stillness still do. Seeds 0 to
999 pass.
