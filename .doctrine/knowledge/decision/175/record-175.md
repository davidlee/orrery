# DEC-175: A move with no place wraps only a share-h or share-v root, and only when other windows remain

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Revised 2026-12-20 (the user, IMP-120)

A root whose rule has no axis (`master-stack`, `tabbed`, `overlay`) now wraps too, on every side. The facet above states the decision as first taken. These parts of it stand: neither a step nor a climb gives a place, the side does not run along the root's axis, and another window remains. A root-only rule (`run-h`) still refuses (DEC-222).

**Why.** The first decision refused because successive presses dissolve a master-stack. The user lived with the wrap from 2026-12-09 as a config prototype and judged it "still better than just 'computer says no'": odd states that can be seen and repaired are better than a refusal.

**Accepted cost.** A two-window master-stack dissolves into a row or column in one press; a three-window one takes two. Put to the user with the simulation before the answer.

**Refused:** wrapping but not where the old root would collapse at once; keeping the refusal and shipping the tail as a separate command or option.



## Amended 2026-12-22 (SL-046 reconcile, RV-279 F-6; user reply "yes")

A join with no place wraps the root, or is refused, exactly as a move is: both run through `tree-travel`. An overlay now has no step (DEC-401), so a move or a join in an overlay root wraps on every side at once and no longer walks the child order first.
