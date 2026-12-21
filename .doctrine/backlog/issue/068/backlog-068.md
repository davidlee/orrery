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
