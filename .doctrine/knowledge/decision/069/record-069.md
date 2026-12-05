Decided in SL-008 design (inq-2, option B; user assent 2026-12-05). The check and policy of CPT-005's transient kind.

The selection also stores the cell tree it was made or last acted in. It applies only while (1) its window is the seat's focus and (2) the cell's tree is eq to the stored tree. Trees are immutable values (ADR-004), so eq means nothing has edited the tree since. On a failed check the policy is void: the selection is the focused window.

select-parent, select-child and container-level commands acting through the selection store the resulting tree. Any other edit voids it: adoption, closing, window-level commands, another seat, the REPL, an explicit-target command. A cell switch voids it too.

The check is made by every reader (the resolver); no writer resets it (DEC-019, DEC-058). Seat removal drops it with the seat record (DEC-007). The stored tree is part of the private representation (DEC-064).



Note 2026-12-05: refined by DEC-083 — the selection also voids on any focus change (stored focus history eq).



Note 2026-12-05 (SL-008 design review round 2, operator Q3; user reply "A accept it"): the eq check admits A→B→A. Restoring an earlier tree object (a deliberate REPL edit-tree back to a saved tree) restores a selection made in it. Accepted and documented; no tree revision counter.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): built as the A→B→A note above says: eq admits A→B→A, so a restored tree object restores its selection.
