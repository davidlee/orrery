Decided in SL-002 design (inq-focus-seat, option D; user assent 2026-12-03). Assumes per-seat focus (multi-seat) is wanted later; builds the parts whose change cost grows with code volume now, defers the policy.

Mechanism (now):
- Each seat record (DEC-007) holds an MRU focus history; its head is the seat's current focus. The global wm-focus is removed. A closed window drops out of every seat's history.
- Commands find their seat via (current-seat): *seat*, bound by dispatch to the seat whose binding fired, else the primary seat (first live seat in wm-seats) when called from the REPL. Focus is read and written only through accessors.
- manage sends focus for every seat that has one.

Policy (now; revisit with IMP-003 / IMP-004):
- A new window takes focus on the primary seat only.
- When a focused window closes, each seat that held it falls back to the next window in its own history.

Amended 2026-12-03 (user assent, same design run): single focus slot replaced by MRU history, prompted by the Super+Tab MRU-switcher example (IMP-006). Accessor-only access keeps the change local.

Note for IMP-003 (2026-12-03): argen keeps focus order per (context, output) (docs/GLIVER-VS-ARGEN.md §5.2, §5.4, unverified against argen source). With contexts, MRU scope likely becomes (seat, context) so Super+Tab cycles within the current task; accessor-only access keeps that local.

Unverified (verify at use): whether river accepts two seats focusing one window. Inference: integration tests (headless river + wtype) cover one seat only; multi-seat is covered by unit tests on pure parts.

Rejected: single derived primary seat (A) - focus storage and the command calling convention both get dearer to change as commands accumulate; same window on every seat (B) - contradicts multi-seat; full per-seat policy (C) - policy questions are better answered with contexts/outputs use cases.



Note (2026-12-04, SL-003 plan, user assent): the seam for scoping focus history by context and output is `seat-focus-history`. SL-003 PHASE-10/EX-3 makes the history slot private (`seat-%focus-history`, used only in seat.lisp) and `seat-focus-history` a function that accepts NIL; every reader outside seat.lisp goes through it. When history becomes (seat, context) or (seat, cell)-scoped, that function gains the scope and the storage changes behind it. Motivation: a window can sit in several cells (ADR-005), so a history shared across contexts would let focus in one context change the active child in another.

Amended (SL-003 reconcile, 2026-12-04): the layout reads the primary seat. Each container's active child (overlay's visible child) comes from the primary seat's focus history, and render raises the primary seat's focus. When history becomes scoped by context or output, this is the line to revisit. The PHASE-10/EX-3 change in the note above has landed: the history slot is private to seat.lisp and seat-focus-history accepts NIL.



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): the seat selection is per seat, as focus is; commands use the current seat's. Render draws the primary seat's selection outline only (DEC-081).



Note 2026-12-07 (SL-010 reconcile, RV-046 F-3; user reply "agreed"): the seat's MRU history holds occurrences (a cell and a window) rather than windows (DEC-095). A seat's focus in a cell is the head of its history read for that cell.



Amended 2026-12-24 (SL-054 reconcile, RV-306 F-8; user agreed; DEC-472): a seat that remembers no open window in the current context takes the window that context shows, recorded last in its history. It has no focus only when the context shows no open window.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

Which output is focused follows from the primary seat's focus (DEC-525).
