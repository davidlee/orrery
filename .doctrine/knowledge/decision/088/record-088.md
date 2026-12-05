# DEC-088: A tab bar's chrome key is (:bar container-id); screen chrome is raised in desired order, not by key

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment (2026-12-05, adversarial review before drafting)

Two corrections from a reviewer (Codex), accepted by the user. (1) The desired list starts with window rings, which are decorations and cannot be raised: the raise is limited to :screen items. (2) Two visible tabbed containers without ids would both give (:bar nil) and reconcile as one: bar-key refuses a nil id, and the plan and chrome fixtures build stamped containers (the container constructor takes :id).