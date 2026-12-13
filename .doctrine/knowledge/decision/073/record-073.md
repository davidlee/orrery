Decided in SL-008 design (inq-3; user assent 2026-12-05).

Target: a container-level command (set-rule, cycle-rule) acts on the selection's container. A selected window stands for the container holding it, as an edit target does today (PRD-002); a selected container stands for itself. Levels 0 and 1 therefore reach the same container, as in i3, and the marker shows what the command will change.

After acting: the selection is kept, so repeated cycle-rule steps through rules. The command stores the resulting tree with the selection (DEC-069). If the edit shortened the window's lineage (the selected container collapsed under a transparent rule, e.g. a one-child tabbed container cycled to master-stack), the level count drops by the difference, floored at 0, so the selection lands on what replaced the container. This adjustment is inside the selection's private code (DEC-064).

cycle-root-rule passes :root explicitly, does not act through the selection, and so voids it (DEC-069). It stays as a one-key shortcut; select-parent also reaches the root.



## Note (2026-12-08, SL-018 reconcile, RV-086 F-4; user reply "agreed")

When the acted-on item leaves the cell (a container moved or carried to another context, SL-018), DEC-214 says what keeping the selection means: carry outlines the item where it arrived; a move that stays leaves no outline.

## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

`adjust-left-max` is an exception (DEC-208): it acts on the nearest master-stack at or above the selection's container, because with a container in the master slot the selected container is that inner one.



Note 2026-12-14 (SL-031 reconcile, RV-155 F-7; user reply "yes"): DEC-277 replaces the mechanism. The level arithmetic is gone, and a container edit through the selection keeps the old item if it survives, else what took its place. Landing on the replacement after a collapse stands.
