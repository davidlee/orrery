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
SL-009's recorded shape. SL-009 and SL-010 are designed concurrently; SL-010's
code follows SL-009's.

## Scope & Objectives

1. **Contexts as entities** (REQ-006). A context has a minted id (SL-009's
   minter) and a name; it can be created, switched to by name, switched back
   to the previous, renamed and closed. Exactly one is current.
2. **The cell matrix on today's one output** (ADR-005). One cell per context
   on the current output; the current context's cell is shown; windows not in
   it are hidden. Switching away and back restores the arrangement (REQ-008).
3. **Memberships** (REQ-007). Attach a window to the current context (from
   another context) and detach it; a window in no context stays alive and
   reachable (PRD-001 invariant).
4. **Focus history per (seat, cell).** The seam is `seat-focus-history`
   (IMP-003 note, SL-003 PHASE-10), so focus in one context does not change
   the active child in another.
5. **Commands and default bindings** for the operations above, through the
   existing commands layer (L5).
6. **ADR-005's verification**: property tests over random event and command
   sequences: every window stays reachable, a window is at most once per
   cell, exactly one context is current.

## Non-Goals

- More than one output, output hot-plug, grafting and restore (IMP-004,
  REQ-018). The matrix is built for many outputs and exercised with one.
- Context persistence across restarts (PRD-001 OQ-3).
- Tags or multi-context views (OQ-1), unless design adopts RFC-001's borrow
  as the answer; see open questions.
- Pinned windows and scratchpads (OQ-4, OQ-10); the predicate layer and
  window rules (RFC-001 rec. 4, IMP-033).
- Feed and control interface (IMP-008, QUE-002).
- Cross-tool contexts (RFC-001 rec. 6).

## Summary

### Affected surface (coarse)

- `src/wm/wm.lisp`, `src/wm/cell.lisp`: the matrix, the current-context
  accessor, show/hide on switch.
- `src/wm/seat.lisp`, `src/model/focus-history.lisp`: history scoped per
  cell.
- `src/model/`: new pure decisions (a context and membership model).
- `src/commands/commands.lisp`, `src/packages.lisp`: commands, bindings,
  exports.
- `t/`: unit, WM-level and property tests.

### Open questions (for design)

- **OQ-2: closing a context whose windows are only in it.** Move them to the
  previous context, to an "unsorted" context, or refuse (PRD-001 OQ-2:
  "blocks the contexts slice").
- **Per-occurrence state** (RFC-001 rec. 1, and its question to the author):
  decide the `child` as the occurrence record now, or when a consumer needs
  it.
- **Borrow** (RFC-001 rec. 3): is a transient occurrence the first answer to
  OQ-1, and in this slice or later?
- **Naming a context from the keyboard.** Switch "by name" and rename need
  text entry; no prompt or control interface exists. A picker over existing
  contexts (like the window switcher, `src/model/switch.lisp`) covers
  switching; creating and renaming need a name source.
- **Where a newly opened window goes**: the current context only (assumed).
- **Initial state**: one default context at startup; its name.
- **Attach placement**: where an attached window lands in the current cell's
  tree (the new-window policy, presumably).

### Risks and assumptions

- ADR-005 § Negative: per-window vs per-membership state sorted wrongly is a
  quiet bug. The property tests target it.
- Assumption: SL-009's minter and its id-on-container design hold; SL-010's
  design reads SL-009's draft, which may still move.
- Assumption: river's show/hide (`src/wm/wm.lisp:216-217`) is enough to hide
  non-current windows.

### Verification intent

Unit tests for the pure context and membership decisions; WM-level tests for
switch, attach, detach, close; ADR-005's property suite; POL-001 zero
warnings.

## Follow-Ups

- Multiple outputs and grafting (IMP-004) build on this matrix.
