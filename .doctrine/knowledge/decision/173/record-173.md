# DEC-173: Every attribute write passes through one WM-layer function, the seam the state feed will broadcast from

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): its consequence "the state feed broadcasts from the write funnel" is superseded by DEC-196: the feed subscribes to the one publish point at the end of each manage sequence (IMP-008). The write funnel stays as the one writer of attributes.
