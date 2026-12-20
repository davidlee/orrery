# DEC-218: SL-020 camera: an opaque value owned by one module, applied as a pure step after evaluation

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-08 (user, on RV-087 F-1): the follow rule moves only when the rect is not wholly inside the viewport, and lands it a capped margin inside. The earlier margin-triggered rule scrolled columns that already fit, since a window sits only a gap share and ring (7 px by default) inside its column.


Amended 2026-12-08 (user, on RV-093 F-9, "a"): the follow rule alone landed an end column the margin inside the viewport's edge, scrolling past the strip's ends (camera −25 / +25 at defaults), so a strip that fits hopped on every focus change, against "columns that fit never scroll". The camera is now kept within the strip's extent after following (`camera-within`, `run-extent`): the strip's ends sit flush with the padded edge; the margin applies only between columns. Bounds round outward so a tile the leaf step rounds past a half-pixel end stays reachable.

Note 2026-12-16 (SL-034 reconcile, RV-207 F-1): a strip's columns now have widths of their own (DEC-306), so the strip's extent is the sum of the widths its columns are shown at, not the column count times `:width`.

Amended 2026-12-21 (user, IMP-163, "all of them"): the follow rule is now one of three placements, chosen by the root's `:centre` param, and a fourth param, `:centre-fitting`, centres a strip that fits. `strip-camera` (`src/model/plan.lisp`) owns the choice; `camera-centring` joins this module. `:never`, the default, is the rule above. `:always` centres the focused column, the root's child that holds the recent tile. `:on-overflow` centres that column when it and its neighbour on the side the focus came from cannot share the viewport, and otherwise follows the two as one rect. The column the focus came from is derived from the history (the most recent window in another column), so the camera gains no state. A centred camera is not kept within the strip's extent, so a centred end column shows space beyond the strip's end. A column wider than the viewport is always followed and kept within. "A strip that fits never scrolls" now holds only under `:never` without `:centre-fitting`.
