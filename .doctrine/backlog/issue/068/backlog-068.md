# ISS-068: A tab group or overlay whose only open content is an embed counts as minimised

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-046 audit (RV-279 F-7), 2026-12-22. Older than that slice, which did
not touch the predicate.

`all-minimised-p` (`src/model/tree.lisp`) asks only about windows: some, and none
open. An embed is not a window, so `(tabbed () (:minimised x) EMBED)` answers true to
`closed-stack-p` and `minimised-p`, though the embed is there to be shown.

Seen on the model, not yet in a session:

- `(share-h () a (tabbed () (:minimised x) EMBED) b)`, a joining right: a passes the
  tab group. Without the fault it would go in.
- `(master-stack (:left-max 1) m l (:minimised x) EMBED)`, the run of x and the embed
  moving up: the run takes the left column and l crosses to the right. The run is
  gathered in an `overlay` while it moves, and that counts as minimised.

Likely fix, not tried: count an unmarked embed as open content there. Check what the
evaluator draws for such a group first.

## Fix (agreed and built 2026-12-28)

Probed first. The evaluator was right: a plan is made from the shown tree, where the embed is
replaced by its home's windows, and they are drawn. Only edits, which read the stored tree, took
the group for minimised. Both cases above were reproduced.

`all-minimised-p` now asks for no open window *or embed* (`open-leaves`, which `open-windows`
also reads). An embed that is minimised, or inside a minimised container, stays closed.

Accepted: when everything in the embed's home is minimised, or it has nothing to show, the
group is drawn folded, but the stored tree cannot tell. A window then joins the folded group
instead of passing it, and the group opens.

Tests in `t/embeds.lisp`: `a-group-with-an-open-embed-is-not-minimised`,
`a-window-joins-a-group-whose-open-content-is-an-embed`,
`a-run-of-a-minimised-window-and-an-embed-moves-as-with-an-open-window`.
