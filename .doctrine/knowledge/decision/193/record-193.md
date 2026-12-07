# DEC-193: The restart state holds contexts, cells, per-window facts, seat histories and the minter's next value; nothing derived or transient

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-07 by DEC-201: the per-window facts also hold the client's fullscreen and maximise requests.


Note 2026-12-08 (SL-017 reconcile, REV-023; user reply "agreed"): drafting gave two types, `snapshot` (live, window objects as keys) and `saved-state` (identifier strings at leaves), sharing their fact records; the text also admits finite floats and `t`.
