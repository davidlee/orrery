# Centred master-stack: left/right/centre columns by :left-max, with rule-owned params

## Context

REQ-009 (master-stack layout) has three criteria; only the second (adjustable
master width) is built. `master-stack` (`src/model/builtin-rules.lisp`) puts
the master on the left at `:ratio`; there is no right or centre position, and
"a new window becomes the master" is configurable only for a master-stack at
the root (`*new-window-policy* :first`). IMP-080 records this, and its notes
hold the sketch agreed with the user on 2026-12-07, choice by choice, with
rejected options and reasons. This slice implements that sketch.

The sketch adds a second master-stack param that must survive rule switches.
`tree-set-rule` keeps a container's params on purpose (so `:ratio` survives a
trip through overlay), but unrelated rules share key names: a `:ratio` left
by one rule can break another (IMP-023). The user folded IMP-023 into this
slice so the new param does not widen that hazard.

```
 children: [m  s1 … sn]      param :left-max k  (integer, or :all)
 left column = min(k, n−1)   (k = :all → every stack child left)

 ┌──┬─────┬──┐   towards m    → swap with the master (as today)
 │s1│     │s2│   up at top    → top of the other column, k ∓ 1
 │  │  m  ├──┤   down at end  → bottom of the other column, k ∓ 1
 │  │     │s3│   (a hop never empties a column; there the move climbs)
 └──┴─────┴──┘   entry moving right → top of left column, k unchanged
```

## Scope & Objectives

From the IMP-080 sketch (each settled with the user unless marked):

1. **Column model.** `master-stack` places three columns: left stack,
   master, right stack. One new param, `:left-max` (k), caps the left
   column at min(k, n−1) for integer k (the right column fills first, so a
   single stack window keeps the master left); `:all` puts every stack
   child left (master right). Centred: `:ratio` is the master width and the
   side columns split the rest equally. Columns placed via `split-weighted`
   (absorbs IMP-026 F-21). One pure `master-columns` function feeds the
   placement and all four handlers.
2. **Handlers over columns.** step, beside, entry and move-edge written once
   over column adjacency. Moving towards the master swaps with it. Up at the
   top / down at the bottom of a stack column hops to the same end of the
   other column (a ring), changing k by one; a hop that would empty its
   column climbs instead, so a step between window children never changes
   the number of columns. (A move that enters a child container, or climbs
   out, takes a child away and can.) Either master edge moves `:ratio`; both
   side columns stay equal.
3. **Entry.** A window entering from one side joins the top of that side's
   column if the column will hold a window once it is in, k unchanged (a
   full column overflows its bottom window to the top of the right column);
   otherwise it becomes the master (design inq-11). One answer differs from
   today's: moving `:left` into a master-left stack lands at the top of the
   stack, not the bottom.
4. **Master slot may hold a container**, not necessarily an empty one.
   Already possible through `:beside` grouping; pinned by a test.
5. **Lone master** fills the area, as today.
6. **New window becomes master (criterion 3).** A new `*new-window-policy*`
   value, `:first-in-focused`: first in the container holding the focus.
7. **`adjust-left-max` command**: ±1 from the *visible* left count;
   reaching every stack child stores `:all`; floor 0. Acts on the nearest
   master-stack at or above the selection's container (DEC-208). Bound in
   `shape-mode`: `period` +1, `comma` −1.
8. **Mirror.** A per-rule `:mirror` trait; the default reverses children
   (DEC-161 as is). master-stack's swaps the columns: the master stays
   master, each column keeps its order, k becomes the old right count.
9. **Rule-owned params (IMP-023).** One params entry per rule, keyed by the
   rule's name as a keyword; a rule sees only its own (DEC-206, DEC-207).
   The stored shape is one type, checked and copied by the `container`
   constructor and checked by the restart decoder; flat params are a type
   error. The restart-state format number goes up. Keep the `:ratio`
   round-trip test.
10. **Beside over columns.** Beside the master answers the top of the column
   on that side, else the newcomer becomes master; inserting into a full
   column overflows, `:left-max` unchanged (design inq-5).

Decisions recorded in design: DEC-205 (step answer `(:replace CHILDREN ENTRY)`),
DEC-206 (rule-owned params), DEC-207 (entry key), DEC-208
(`adjust-left-max` target), DEC-209 (mirror trait). Revisions of DEC-024,
REQ-035/SPEC-002, DEC-028, DEC-161, ADR-004, CPT-002/003, DEC-017, DEC-011
and DEC-073 follow at reconcile.

## Non-Goals

- Panes and master layouts as composed trees, persistent empty panes
  (IDE-003; needs an ADR-004 revision).
- A centred lone window on an ultrawide: the scrolling layout's job
  (REQ-013).
- A per-container "newcomer becomes master" param or window/container rules
  (rejected for now; only on a felt need).
- Declared param schemas and validation (IMP-055), a `set-param` command
  (IMP-019), the swap cursor (IDE-002), the general geometry algebra
  (IMP-051).
- IMP-026 F-22 (`clamp-transfer` `:minimum`).

## Risks, assumptions, open questions

- **SL-017.** DEC-206's per-rule entries change the saved shape of params,
  so this slice bumps the restart-state format number (SL-017's rule for
  every shape change), filters unsaveable params inside an entry, and checks
  the entry shape on decode. The saved new-window-policy check reads the
  `new-window-policy` type, so adding `:first-in-focused` there covers it;
  this slice adds the round-trip test and closes CHR-024.
- **Handler vocabulary.** Settled by DEC-205: a tagged
  `(:replace CHILDREN ENTRY)`, guarded by an unordered membership check,
  distinct from DEC-028's move-edge convention.
- **Entry overflow** is the user's pick "for now"; it may change.
- **`:all` vs integer k**: `adjust-left-max` must normalise between them
  without a stale large k needing several presses.

## Verification / closure intent

- Pure tests over `master-columns`, placement, the four handlers, hop, mirror
  and `adjust-left-max` (STD-002: behaviour, not shape; fixtures per
  STD-003; no dependence on default config, STD-001).
- The `:ratio` and `:left-max` round trip through `cycle-rule`, and the
  IMP-023 shared-key failure, as tests.
- A test pinning a container in the master slot.
- Zero warnings (POL-001); default-perturbation run green (POL-002).
- REQ-009's three criteria covered.

## Summary

Make `master-stack` place its master left, right or centre with uneven side
stacks, from one capped count that survives layout cycling and is changed by
directional moves and one command; make "new window becomes master" work in
any container; and give rules their own params.

Affected surface: `src/model/builtin-rules.lisp`, `src/model/direction.lisp`,
`src/model/resize.lisp`, `src/model/rule.lisp`, `src/model/tree.lisp`
(params, mirror, `policy-position`), `src/model/geometry.lisp`,
`src/commands/commands.lisp`, `src/wm/cell.lisp`, `src/packages.lisp`, and
their tests.

## Follow-Ups
