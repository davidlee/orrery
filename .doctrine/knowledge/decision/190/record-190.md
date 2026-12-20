# DEC-190: Adopt, attach and unfloat all anchor placement on the cell's most recently focused tiled window

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-14 (IMP-153; DEC-280 gave "anchor" to the seat selection): the tile placement anchors on is now called the *recent tile* (`recent-tile`) in docstrings and tests. The title keeps its wording, as written.
## Note, 2026-12-20 (IMP-204)

Superseded in part by the user's ruling in `IMP-204` (RFC-003, R2): a new window or a paste
from a lone float without a hint on it now floats, so it has no tiled anchor. The anchor still
stands for attach and unfloat.
