Decided in SL-008 design (inq-1, option A; user assent 2026-12-05).

Each seat stores its selection as a window and a count of levels above it. It resolves to (nth levels (lineage tree window)): level 0 is the window, the root is the last level. select-parent adds one, clamped at the root; select-child subtracts one, floored at 0, so it lowers toward the window. A lineage shorter than the stored level (after a collapse) clamps to the root.

Encapsulation is part of the decision: only the seat slot and one resolver know the representation. Commands, the marker and tree edits see the resolved container; a command resolves the selection inside its edit, against the tree it edits. DEC-020's target type gains no selection form.

Known gap: an edit that adds or removes a container between the window and the selected container shifts the selection by a level. inq-2 (lifetime) and inq-4 (window-level commands) close it.

Moving to a container id later (IMP-029) replaces the slot and the resolver only; the cost of that path is IMP-029 itself.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): the clamp lives in raise (raise-selection). A stored level never exceeds the stored tree's depth (DEC-069, DEC-073), so the resolver needs no clamp.


Note 2026-12-06 (SL-009 reconcile, RV-044 F-1; user reply "agreed"): alternative B (a stable container id) is now available. Containers carry ids since SL-009 (DEC-087), and `find-container` resolves one. IMP-058 tracks moving the selection to an id.



Note 2026-12-14 (SL-031 reconcile, RV-155 F-7; user reply "yes"): DEC-275 replaces the (window, levels) representation: the seat selection stores the item it stands for. The representation stays private to the selection module, read through one resolver.
