# DEC-287: A pad's spawn is a one-shot window claim admitting the matching window straight into the pad as a float

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Note 2026-12-14 (ASM-006 evidence): the default match predicate treats a null app-id as no app-id (it never matches), distinct from the empty string. If phase 1 finds a pad launcher that sets its app-id after its first commit, the fallback is to re-match pending claims when an app-id arrives (river delivers it in a later manage sequence); that window will already have appeared in the workspace, so the same-pass no-flash guarantee covers adoption-time matches only.


Amended 2026-12-25 (SL-052 reconcile, RV-301 F-2; DEC-451, DEC-453, DEC-458): matching may follow adoption. A claim may carry an activation token; a new window that no predicate accepts then waits, hidden and in no context, and the claim takes it if it sends the token before a deadline. The box is optional: a match floats only with one, and is otherwise placed normally in the claim's context. A claim may carry attributes, written before placement. It settles when its window is placed, not when its new mark clears. A pad's claim has a box and no token, so pads behave as before.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

The claim enters the pad's cell on the claim's monitor. Its key is the pad when the pad travels, else the pad
and the monitor (DEC-526).
