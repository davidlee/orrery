# DEC-294: The rule registry and rule cycles are separate: a cycle is an ordered list of registered rules, *rules* is the default cycle, and a command may cycle through another

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

The cycle is no longer the source of the rule of a new root: that is `*default-rule*` (DEC-507). `*rules*` is a cycle and nothing else.
