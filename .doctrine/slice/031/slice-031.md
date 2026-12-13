# A seat selection names its window or container by id, and keeps today's lifetime

## User Impact

None by design. Selection behaves as it does today: the same commands select,
raise, lower, extend and act through it, and it is void after the same events
(a focus change, an edit not made through it). The slice changes what the
selection stores, so that later work (IMP-093: several trees in a cell) can
find a selection's subject without carrying an `eq` tree.

## Context

Backlog item IMP-058. Ruling of 2026-12-09 (user; path): naming only. DEC-069
and DEC-083 lifetime rules stand. Relaxing the lifetime is IDE-028.

Today a `seat-selection` (`src/model/selection.lisp:23`) stores its window, a
level above that window, the cell tree it was made or last acted in, the seat's
stored focus history, and an extent (DEC-251). The tree and the history do two
jobs:

- **naming**: level arithmetic over the window's lineage in that tree says
  which item is selected;
- **lifetime**: `selection-applies-p` voids the selection when the tree is not
  `eq` (any edit not made through the selection, DEC-069) or the history is
  not `eq` (any focus change, DEC-083).

Containers carry stable ids from one WM-owned minter (DEC-085). Identity is
mechanical: a rebuild keeps the id, a group mints, a collapse drops (DEC-087).

The selection's cell is settled (DEC-261; DEC-248's 2026-12-13 note): the seat's
resolved focus, which SL-029 carries out as `focused-cell`. A selection lies on
its focus's lineage, so it needs no stored cell.

Sequencing (RFC-003 §3): implemented after SL-029 lands, before IMP-093. The
design is done now. Before planning, re-check it against SL-029's landed
`src/wm/seat.lisp` and `src/commands/commands.lisp`, and against the PHASE-04
hand-back (see IMP-058's note).

## Scope & Objectives

1. The selection names its item by id: a window, or a container id, in place
   of a level counted from the window. The extent stays as it is (DEC-251).
2. One way to find the selection again after an edit, where there are four
   today: level arithmetic (`selection-after-edit`), `selection-of`
   (DEC-176), container ids (`selection-after-unwrap`) and
   `arrived-selection`. Whether all four collapse into one is for the design.
3. The lifetime guards of DEC-069 and DEC-083 are kept, with a mechanism that
   does not depend on the selection storing a tree object (design question).
4. A property over the edits that change membership (move, group, wrap,
   unwrap): a container's id survives every edit that keeps the container, and
   a departed id never returns. Today's properties (`t/properties.lisp`) cover
   only the edits that keep membership.
5. A test that a container id looked up in a cell or tree that does not hold it
   finds nothing.

## Non-Goals

- Changing when a selection is void (IDE-028).
- Occurrence identity for a container drawn twice (IDE-024; RFC-004 T4).
- Floating containers and the forest lookup itself (IMP-093). This slice keeps
  the lookup to the one tiled tree, but must not prevent extending it.
- Changing which cell a command resolves (DEC-261, SL-029).

## Summary

Affected surface: `src/model/selection.lisp` (representation, resolver,
re-finding after edits), the sites that construct or store a selection
(`src/commands/commands.lisp`, `src/wm/seat.lisp`, `src/wm/context.lisp`,
`src/wm/wm.lisp`), the container lookup in `src/model/tree.lisp`, and tests in
`t/selection.lisp`, `t/span.lisp`, `t/span-commands.lisp`,
`t/commands.lisp`, `t/context.lisp`, `t/properties.lisp`, `t/fixtures/`.

Risks and open questions:

- **Lifetime guard without the tree** (central). Candidates for the design: keep
  an `eq` guard on the tree that holds the id; a per-cell edit counter; or
  clearing the selection at each writer. The last contradicts DEC-069's "no
  writer resets it" (DEC-019, DEC-058).
- **A level-0 selection is a window, not a container.** The anchor is "a window
  or a container id". Does a window need an id, or does the window object do?
- **A→B→A** (DEC-069 note): an `eq` tree check admits a restored tree object.
  Any new guard must keep or knowingly change this documented behaviour.
- **Ids unique across cells** is implied by DEC-085, not verified.
- **Code moving underneath:** SL-029 is in flight in the same files outside
  `src/model/`.

Verification: the existing selection suites pass unchanged except where a test
reads the representation (STD-002); the new property and the cross-cell lookup
test pass; the default-perturbation run is green (POL-002); zero warnings
(POL-001).

## Follow-Ups

- IMP-093 extends the lookup to the cell's forest.
- IDE-028 revisits the lifetime once the id is in place.
