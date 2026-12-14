# DEC-183: Unfloating re-enters the tree through the one placement policy, anchored on the cell's most recent tiled window

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Refined in drafting and review (SL-016 design.md): one anchor serves adopt, attach and unfloat (DEC-190).

Note 2026-12-14 (IMP-153; DEC-280 gave "anchor" to the seat selection): the tile a window enters beside is now called the *recent tile* (`recent-tile`), not the anchor, in docstrings and tests. The decision stands.