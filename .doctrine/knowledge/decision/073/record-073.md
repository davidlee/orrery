Decided in SL-008 design (inq-3; user assent 2026-12-05).

Target: a container-level command (set-rule, cycle-rule) acts on the selection's container. A selected window stands for the container holding it, as an edit target does today (PRD-002); a selected container stands for itself. Levels 0 and 1 therefore reach the same container, as in i3, and the marker shows what the command will change.

After acting: the selection is kept, so repeated cycle-rule steps through rules. The command stores the resulting tree with the selection (DEC-069). If the edit shortened the window's lineage (the selected container collapsed under a transparent rule, e.g. a one-child tabbed container cycled to master-stack), the level count drops by the difference, floored at 0, so the selection lands on what replaced the container. This adjustment is inside the selection's private code (DEC-064).

cycle-root-rule passes :root explicitly, does not act through the selection, and so voids it (DEC-069). It stays as a one-key shortcut; select-parent also reaches the root.