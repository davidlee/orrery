Decided in SL-004 design (inq-verification; user assent 2026-12-04, with a Codex review the user conveyed, adjudicated point by point and accepted in full).

## Division of labour

Named cases state what was decided; properties state what must never break. Exact handler answers and focus winners live in named rows, because a one-way property passes for a handler or selector that always answers nil.

## Named trees (one catalogue, reused by every test file)

flat-row (share-h: a b c); column-in-row (share-h: a (share-v: b c) d); row-in-row (share-h: a (share-h: b c) d); tabs-in-row (share-h: a (overlay: b c) d); three-deep (share-h: a (share-v: b (share-h: c d))); master-stack (m s1 s2 s3); centred (share-h: (share-v: l1 l2) m (share-v: r1 r2 r3)).

The fixtures must discriminate:
- column-in-row carries unequal weights on the column and on its children, so a climb proves both that the mover resets to weight 1 and that the survivor inherits the column's weight.
- Recency cases choose a child other than the first.
- Resize: a case where an inner and an outer edge both qualify and the inner edge is at its floor (the climb must stop), and a row where the inner handler returns nil (the climb must reach the outer edge).
- cycle-root-rule: a root whose children are all containers.

## Decision tables

One row per decided behaviour, read as 'in this tree, this operation on this window gives this tree': directional move, the handler contract (step, beside, entry per rule), the hint, tree-group, the resize climb, directional focus. Each row of DEC-024 to DEC-029 has a row.

Directional focus rows include: a farther strict candidate beats a nearer diagonal one; the diagonal fallback; no wrap at the edge.

## The hint as cell state

Run the real split, adopt and remove paths in the compositor-free WM fixture, with explicit focus changes:
- hint A, focus B, insert X, focus A, insert Y: both inserts use ordinary placement (no accidental persistence).
- hint A, focus B, focus A, insert X: the insert uses the hint (no eager clearing on focus change).
- replacing a hint; removing its target.

## Properties (generated nested trees and edit sequences)

- From a canonical start, after each edit: the leaf ids from an independent walk and the plan's ids, hidden entries included, both equal the expected multiset. The expectation is seeded from the input literal, so a traversal that omits a subtree cannot bless its own omission.
- Canonical form by an independent predicate, not by normalise being a fixed point (today's only check, t/properties.lisp:210).
- Generation is biased toward valid moves, cross-container groups and hint/adopt pairs.
- Handler against geometry (DEC-022): compare immediate-child rects from the rule's unrounded placement with an independent directional comparison.
- Directional focus returns a visible window whose centre lies beyond the current one, or nothing.
- A hint whose target is not focused does not change where the window lands.

The deferred insert is two data edits, set-hint then insert, for the windows-after oracle.

## Headless river tests: three, each with an observable failure

- Split: a perpendicular hint; wait passively for fixture-derived sizes keyed to the clients.
- Move out: a settled client size changes to the expected flat-layout size. The exact collapse is asserted in the pure table, because a transparent one-child container gives the same dimensions as its collapsed form.
- A real binding: start on b in column-in-row and press Super+Right; a freshly typed marker must reach d. The old tree-order binding would send it to c.

## Carried forward

Which plan a second command reads within one manage cycle: inq-plan-freshness.


## SL-007 reconcile note

Note 2026-12-05, SL-007 reconcile (RV-035 F-14): the property runner
(`run-steps`, `t/properties.lisp`) now steps a test WM (`make-test-wm`)
through the real entry points, and the properties read snapshots of the
tree, the primary seat's focus and the cell's hint (DEC-071, DEC-075). The
deferred insert is the steps `(:split side)`, which runs the `split`
command, then `(:adopt window policy)`, which calls `adopt-window`. The
unfocused-hint property and its generator are gone (RV-022 F-8). The
generator's case 1 reaches the unfocused path through the real adopt, and
the `policy-position` examples in `t/tree.lisp` pin the decision.
