# DEC-085: One WM-owned minter issues every id; its set of issued ids only grows

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): ids now cross a process boundary. The restart-state file holds orrery ids, and a restored WM takes its minter from `restored-minter`, which counts every saved id as issued, so no id minted after a restore collides with a restored one.
