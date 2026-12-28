# DEC-410: SL-046 the column rule is a param of the strip, with one configurable default

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

The one configurable default is the entry for `:column-rule` in the defaults of `run-h`, not the variable `*column-rule*`, which is gone. A stored nil gives `share-v`; clearing the param gives the default (DEC-503).
