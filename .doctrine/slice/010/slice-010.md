# Contexts: named task workspaces; a window attaches to several

## Context

Fulfils IMP-003, which delivers PRD-001's REQ-006 (named contexts), REQ-007
(attach a window to several contexts) and REQ-008 (per-output arrangement
within a context). ADR-005 fixes the model: a matrix of cells, one per
context × output, each owning a layout tree; windows join cells through
memberships, many-to-many; exactly one context is current, read through one
accessor.

Today the WM holds one cell (`src/wm/wm.lisp`, `src/wm/cell.lisp`), as
ADR-005 § Neutral anticipated: code was written against the cell from the
start.

RFC-001 (open; evidence, not canon) feeds this slice its recommendations 1-3:
the `child` as the occurrence record, minted context ids, and a closed
operation set (move, attach, detach, borrow). Its next step 1 names this
slice as their destination.

SL-009 (stable ids) comes first: context ids are minted, and the derived keys
cell = (context-id, output-key) and membership = (cell, window-id) are
SL-009's recorded shape. SL-009's design is locked; SL-010's code follows
SL-009's.

## Scope & Objectives

Amended 2026-12-05 by the design inquiry and review RV-040 (DEC-091,
DEC-093 to DEC-108).

1. **Contexts as entities** (REQ-006). A context is an L2 struct with a
   minted id (SL-009's minter), an optional unique name and its place in a
   sequence. The last context in the sequence is always empty and unnamed;
   other unnamed empty contexts are collected when not current. There is no
   create command: a context comes into use by entering the trailing one, or
   by switching to a name no context has. A context can be switched to by
   position or name, stepped to along the sequence, toggled with the most
   recently used context that still exists and has been visited (DEC-104,
   DEC-105), renamed and closed. Exactly one is current. The sequence rules
   hold after every operation that writes contexts (DEC-104).
2. **One cell per context** (ADR-005, DEC-093). `current-cell` stays the one
   accessor and is the seam for many outputs. The current context's cell is
   shown; render hides every live window with no entry in its plan. Switching
   away and back restores the arrangement (REQ-008).
3. **Memberships** (REQ-007). A membership is a leaf in a cell's tree.
   Attach, detach and move. Attaching an explicit window to the current
   context is REQ-007's pull; a move to the window's own context is a no-op
   (DEC-104). A window in no context is an orphan: derived,
   hidden, and brought back by `attach-orphans` (PRD-001 invariant). Closing
   a context orphans the windows that were only in it.
4. **Focus history as occurrences.** Each seat holds one MRU list of
   (cell, window) occurrences; per-cell history and focus are filters over
   it. `send-focus` clears river's focus when a seat's focus becomes nil.
   Any write to a seat's history voids SL-008's selection (DEC-104).
5. **Window lifecycle across cells.** Reap removes a closed window from every
   cell and every seat's history (fulfils IMP-025).
6. **Commands and default bindings** (DEC-103), through the commands layer
   (L5).
7. **Verification** (DEC-102, DEC-104): four tiers: L1 unit, WM-level,
   ADR-005's property suite with eight invariants on the stepped test WM, and
   a small headless-river tier for what no other tier can show.

## Non-Goals

- More than one output, output hot-plug, grafting and restore (IMP-004,
  REQ-018). A keyed collection of cells and the per-context focused output
  come with IMP-004 (DEC-093).
- Context persistence across restarts (PRD-001 OQ-3).
- Borrow, tags and multi-context views (PRD-001 OQ-1; IDE-013).
- History traversal across contexts, per application or per output
  (IMP-049).
- Selection-steered insertion (IDE-011); an orphan landing context
  (IDE-012).
- Text entry, a picker, or choosing the window to pull by key: they wait on
  the control interface (QUE-002).
- Reordering contexts in the sequence.
- Pinned windows and scratchpads (OQ-4, OQ-10); the predicate layer and
  window rules (RFC-001 rec. 4, IMP-033).
- Feed and control interface (IMP-008, QUE-002).
- Cross-tool contexts (RFC-001 rec. 6).

## Summary

### Affected surface (coarse)

- `src/wm/context.lisp` (new): the context struct and every write to the
  WM's list of contexts; attach, detach, move; orphans.
- `src/wm/wm.lisp`: the current-context accessor, reap across cells, the
  manage order, show/hide through render.
- `src/wm/seat.lisp`, `src/model/focus-history.lisp`: the occurrence history
  and its filters; `clear_focus`.
- `src/model/plan.lisp`: `render-operations` hides live windows outside the
  plan.
- `src/model/lists.lisp`, `src/model/switch.lisp`: list helpers the
  sequence and history share; the switcher over occurrences. The model layer
  gains no context type.
- `src/wm/mode.lisp`: committing a switch raises one occurrence.
- `src/commands/commands.lisp`, `src/packages.lisp`, `README.md`: commands,
  bindings, exports, documentation.
- `t/`: unit, WM-level and property tests.

### Open questions

Settled by the design inquiry and RV-040; see the design and DEC-091,
DEC-093 to DEC-108. PRD-001 OQ-2 is answered by DEC-098; OQ-1 stays open (IDE-013).

### Risks and assumptions

- ADR-005 § Negative: per-window vs per-membership state sorted wrongly is a
  quiet bug. The property tests target it.
- Assumption: SL-009's minter and its id-on-container design hold (SL-009's
  design is locked; its code is not yet landed).
- Assumption: river's show/hide (`src/wm/wm.lisp:216-217`) is enough to hide
  non-current windows.

### Verification intent

L1 unit tests for the pure list, history, switcher and render decisions;
WM-level tests for switch, attach, detach, move, close and reap; ADR-005's
property suite; directed tests named by DEC-104 and DEC-105; a small
headless-river tier, including orrery's share of REQ-023 timing (DEC-107); POL-001 zero warnings;
POL-002 default-perturbation run green.

## Follow-Ups

- Multiple outputs and grafting (IMP-004) build on this matrix.
