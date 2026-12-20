# DEC-039: tabbed is its own rule: overlay's placement function plus a reserve trait; overlay stays bare

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment (2026-12-21, DEC-392; SL-044 reconcile, RV-269 F-2)

Tabbed's traits are now overlay's plus `:reserve`, `:step` (`tabbed-step`) and
`:entry` (`tabbed-entry`). Tabbed no longer keeps overlay's default direction
handlers, so it differs from overlay in more than one trait. Stepping between
tabs is still a separate action (IMP-032), and overlay is unchanged.
