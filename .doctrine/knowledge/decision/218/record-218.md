# DEC-218: SL-020 camera: an opaque value owned by one module, applied as a pure step after evaluation

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-08 (user, on RV-087 F-1): the follow rule moves only when the rect is not wholly inside the viewport, and lands it a capped margin inside. The earlier margin-triggered rule scrolled columns that already fit, since a window sits only a gap share and ring (7 px by default) inside its column.


Amended 2026-12-08 (user, on RV-093 F-9, "a"): the follow rule alone landed an end column the margin inside the viewport's edge, scrolling past the strip's ends (camera −25 / +25 at defaults), so a strip that fits hopped on every focus change, against "columns that fit never scroll". The camera is now kept within the strip's extent after following (`camera-within`, `run-extent`): the strip's ends sit flush with the padded edge; the margin applies only between columns. Bounds round outward so a tile the leaf step rounds past a half-pixel end stays reachable.

Note 2026-12-16 (SL-034 reconcile, RV-207 F-1): a strip's columns now have widths of their own (DEC-306), so the strip's extent is the sum of the widths its columns are shown at, not the column count times `:width`.
