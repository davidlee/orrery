# IMP-088: drag-finish compares the shown plan with a rule plan (the seam left after QUE-009)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

QUE-009 is answered by a live check (user, 2026-12-07): Super+left-drag (swap) and Super+right-drag (resize) on a fullscreen or maximised window do nothing, and the user calls this "roughly the ideal case". No test pins it, so a change to SL-012's drag session or to SL-013's shown plan could start swapping or resizing under a zoom without anything failing.

Work: a test (unit over the drag start, or headless beside `t/zoom-headless.lisp` / `t/drag-headless.lisp`) showing that a drag started on a window showing a zoom changes neither the tree nor the marks. Read why it is a no-op today first (`hit-tile` on the shown plan hits only the zoomed window; the drag start guards). Then state that reason in the test.

Links: QUE-009, SL-012 (drag session), SL-013 (shown plan).

## Why it is a no-op today (RV-065 F-6, audit of SL-013)

Two incidental guards, neither designed for a zoom:

- **Start.** `drag-start-site` hit-tests the stored plan (`src/wm/drag.lisp`, `(hit-tile (cell-plan cell) position)`). Under a zoom that is the shown plan: only the zoomed window is visible. A swap drag starts on it but finds no other target. A resize drag finds no movable edge on a rect that fills the area.
- **Drop.** `drag-finish` swaps only when `(same-tiles-p (drag-plan drag) (fresh-plan))`. `drag-plan` is the shown plan; `fresh-plan` (`src/wm/wm.lisp`) evaluates the rule plan without `show-zoom`. Under any zoom they differ, so the drop never runs. `drag-live-in-p` compares against `cell-plan` (the shown plan), so the drag stays live while it can never drop. This is a seam mismatch from merging SL-012 and SL-013: a shown plan compared with a rule plan.

The test should pin the outcome (tree and marks unchanged after a swap or resize drag on a zoomed window) and state which guard it relies on. Decide whether `drag-finish` should compare like with like (the stored plan against a freshly shown plan) so the no-op does not rest on the mismatch.

## Narrowed at SL-013 reconcile (2026-12-07; user reply "b")

The pin is delivered on `main` by SL-012's audit (RV-064 F-11): `drag-start-site` refuses a plan that shows a zoom, for resize and swap, and `t/drag-session.lisp` `a-press-while-the-plan-shows-a-zoom-starts-nothing` pins it. The start no longer rests on the incidental guards above.

What remains is the drop seam: `drag-finish` compares `drag-plan` (the shown plan) with `fresh-plan` (a rule plan without `show-zoom`). Decide whether it should compare like with like (stored plan against a freshly shown plan), and test that choice. Under a zoom no drag starts, so today the mismatch is unreachable at drop; it matters only if the start guard changes (a zoom that appears mid-drag ends the drag, per QUE-009).

## Resolved by SL-040 (2026-12-20)

A drop applies the proposal its hint showed, under guards that compare the stored plan
(DEC-375, DEC-387), so no drop is judged against a plan the user never saw. The no-op
under a zoom is pinned by `a-press-while-the-plan-shows-a-zoom-starts-nothing`.
