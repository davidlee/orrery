# DEC-218: SL-020 camera: an opaque value owned by one module, applied as a pure step after evaluation

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-08 (user, on RV-087 F-1): the follow rule moves only when the rect is not wholly inside the viewport, and lands it a capped margin inside. The earlier margin-triggered rule scrolled columns that already fit, since a window sits only a gap share and ring (7 px by default) inside its column.


Amended 2026-12-08 (user, on RV-093 F-9, "a"): the follow rule alone landed an end column the margin inside the viewport's edge, scrolling past the strip's ends (camera −25 / +25 at defaults), so a strip that fits hopped on every focus change, against "columns that fit never scroll". The camera is now kept within the strip's extent after following (`camera-within`, `run-extent`): the strip's ends sit flush with the padded edge; the margin applies only between columns. Bounds round outward so a tile the leaf step rounds past a half-pixel end stays reachable.

Note 2026-12-16 (SL-034 reconcile, RV-207 F-1): a strip's columns now have widths of their own (DEC-306), so the strip's extent is the sum of the widths its columns are shown at, not the column count times `:width`.

Amended 2026-12-21 (user, IMP-163, "all of them"): the follow rule is now one of three placements, chosen by the root's `:centre` param, and a fourth param, `:centre-fitting`, centres a strip that fits. `strip-camera` (`src/model/plan.lisp`) owns the choice; `camera-centring` joins this module. `:never`, the default, is the rule above. `:always` centres the focused column, the root's child that holds the recent tile. `:on-overflow` centres that column when it and its neighbour on the side the focus came from cannot share the viewport, and otherwise follows the two as one rect. The column the focus came from is derived from the history (the most recent window in another column), so the camera gains no state. A centred camera is not kept within the strip's extent, so a centred end column shows space beyond the strip's end. A column wider than the viewport is always followed and kept within. "A strip that fits never scrolls" now holds only under `:never` without `:centre-fitting`.


Amended 2026-12-21 (user, IMP-175, "y" to the sketch): in selection mode the camera follows the selection's far end, not the focus. The plan's inputs gain `follow`, the item the camera keeps in view in place of the recent tile; the WM sets it to the far end of the seat's run (`selecting-far-end`, `run-end`) while the seat is selecting and the cell has its keyboard, and to nil otherwise. The plan records `follow` and `plan-current-p` compares it, so a change of selection alone makes a stored plan stale. In `strip-camera`, after `:centre-fitting` (a strip that fits is still centred), a `follow` below the root whose rect fits the viewport is edge-followed whatever `:centre` says, so the anchor stays in view while the run fits and the view does not jump on each step. A far end wider than the viewport, the root, or an item the plan does not hold leaves the rule above. A container is followed by its tile, a window by its placement. Leaving the mode sets `follow` to nil, so the camera returns to the focus by the rule above; the camera still gains no state.
