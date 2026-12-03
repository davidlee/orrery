# IMP-003: Contexts: named task workspaces, windows attachable to several

argen's central idea: named *contexts* replace numbered workspaces/tags, one
per task, fuzzy-searchable by name, global across outputs. A window can be
attached to several contexts so shared tools (mail, chat) appear without
switching away.

Reference: `~/.local/src/argen` (`Context.zig`, `ContextWindow.zig`,
`ContextOutput.zig`, README "Concept"). Likely the first slice that needs a
real design: window membership, per-context layout state, visibility
(`show`/`hide`), focus history.

The PRD (not yet written) should define the requirement this delivers.


Note (2026-12-04, SL-003 plan, user assent): the seam for scoping focus history by context and output is `seat-focus-history`. SL-003 PHASE-10/EX-3 makes the history slot private (`seat-%focus-history`, used only in seat.lisp) and `seat-focus-history` a function that accepts NIL; every reader outside seat.lisp goes through it. When history becomes (seat, context) or (seat, cell)-scoped, that function gains the scope and the storage changes behind it. Motivation: a window can sit in several cells (ADR-005), so a history shared across contexts would let focus in one context change the active child in another.
