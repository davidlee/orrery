# DEC-206: Rule-owned params: a container holds one params entry per rule; a rule sees only its own

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

`rule-params` no longer gives the entry alone: it lays the stored entry over the defaults of the rule (DEC-501). `stored-rule-params` gives the entry. One entry per rule, and a rule seeing only its own, stand.
