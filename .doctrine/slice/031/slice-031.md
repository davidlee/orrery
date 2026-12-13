# A seat selection stores its anchor item and re-finds it by stable identity; lifetime unchanged

## User Impact

None by design, except two fixes. Selection behaves as it does today: the same
commands select, raise, lower, extend and act through it, and it is void after
the same events (a focus change, an edit not made through it). The slice
changes what the selection stores and how it is found again after an edit, so
that later work (IMP-093: several trees in a cell; IDE-028: lifetime) can
re-find a selection's item by identity rather than by position.

The fixes: a no-op edit no longer revives a void selection (ISS-037), and an
ancestor collapsing above the selection no longer moves it down a level
(DEC-277).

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

1. The selection stores its anchor item, an object in its guarded tree, in
   place of a level counted from the window, and re-finds surviving containers
   by stable identity across selection-preserving edits (DEC-275, DEC-274). The
   extent stays as it is (DEC-251).
2. Two re-find rules, matching the two promises commands make, in place of
   four mechanisms (DEC-277): `item-after-edit` (identity, else the occupant of
   its place) for container edits and unwrap's parent; identity only for
   movement. `arrived-selection` and `group-selection` name their item
   directly. A kept selection crosses the id stamp by the stamping pair in
   `selection-in-tree` (DEC-276), which also fixes ISS-037.
3. The lifetime guards of DEC-069 and DEC-083 stay as they are: the `eq`
   tree and history checks (user, 2026-12-13). This slice is naming only.
4. Every object comparison in the selection code says which question it asks
   (user, 2026-12-13). Identity across tree versions goes through one
   identity predicate: the same object, else containers by id (DEC-274 and
   its 2026-12-13 note). `eq` stays where it
   checks that a whole value is the same version, and where it locates a node
   within one tree value. Default-`eql` sequence calls get an explicit test.
   Classification: `research/research.md` § Identity audit.
5. A selection-contract property, by edit kind (DEC-277): the kept item is
   the same item, or, only when that item has left the tree, the occupant of
   its place (container edits, unwrap's parent) or nothing (a move). Unwrap
   joins the random edit generator, so the existing id properties cover it.
6. A test that `item-in-tree` finds nothing in a tree that does not hold the
   item (both trees stamped by one shared minter). The full test plan is in the
   design (inq-6).

## Non-Goals

- Changing when a selection is void (IDE-028).
- Occurrence identity for a container drawn twice (IDE-024; RFC-004 T4).
- Floating containers and the forest lookup itself (IMP-093). This slice keeps
  the lookup to the one tiled tree, but must not prevent extending it.
- Changing which cell a command resolves (DEC-261, SL-029).

## Summary

Affected surface (design § Code impact and governance):
`src/model/selection.lisp` (representation, resolver, re-finding after
edits), `same-item-p` and `item-in-tree` in `src/model/tree.lisp`, their
exports in `src/packages.lisp`, one call in `src/commands/commands.lisp`
(`edit-through-seat-selection`), and tests in `t/selection.lisp`,
`t/span.lisp`, `t/tree.lisp`, `t/commands.lisp`, `t/properties.lisp`. The
other readers (`src/wm/seat.lisp`, `src/wm/context.lisp`, `src/wm/wm.lisp`,
`src/model/resize.lisp`, `src/model/direction.lisp`) go through the resolver
and do not change.

Risks and open questions:

- **Structural sharing is relied on, not stated.** `kept-run` and
  `unwrap-containers` find an item from an older tree by `eq`. That works only
  because an edit rebuilds just the edited path. Moving them to the identity
  predicate removes the dependency.
- **Pure tests on unstamped trees.** Identity across a rebuild needs real ids
  (DEC-274), so tests that keep a container selection across an edit move to
  the `stamped` fixture. The plan counts them.
- Settled: the anchor is the item object (DEC-275); ids are unique across cells
  (every cell is built with the WM's minter, `src/wm/context.lisp:165`).
- **Code moving underneath:** SL-029 is in flight in the same files outside
  `src/model/`.

Verification: the existing selection suites pass unchanged except where a test
reads the representation (STD-002); the new unit tests, the ISS-037 regression
and the selection-contract property pass; the default-perturbation run is green
(POL-002); zero warnings (POL-001).

Governance owed at reconcile (inq-7): notes on DEC-064, DEC-073 and RSK-011; an
edit to CPT-005; a REV to SPEC-002 § container edits through a selection.

## Follow-Ups

- IMP-093 extends the lookup to the cell's forest.
- IDE-028 revisits the lifetime once the id is in place.
