# ISS-036: Accordion movement: a step onto a container child takes its slot, not its inside

Raised by the user, 2026-12-11, in the config-prototype session that also produced
IMP-135 (directional focus onto a container strip). The same symptom, one input
path over: in a concertina, moving the focused window towards a neighbouring
child that *is* a container drops the window inside it instead of taking the
slot.

## Reproduction

Checked headless through `tree-move` (`move-outcome` in `t/direction.lisp`),
nothing reproduced in a running session.

```
(accordion () a (tabbed () b c) d)      move a :bottom
  now   (accordion () (tabbed () b a c) d)   a became a tab; the slot did not move
(accordion () (share-v () a b) c)       move c :top
  now   (accordion () (share-v () a b c))    c swallowed into the column
```

The other direction already behaves:

```
(accordion () (share-v () a b) c)       move b :bottom
  ->    (accordion () a b c)                 column's step exhausted, b climbs beside it
```

So leaving a slot works and taking one does not. That asymmetry is the
complaint.

## Cause (checked)

`take-step` (`src/model/direction.lisp:202`) decides by what the sibling holds: a
container is entered, whatever the step answer said. `accordion` has no `:step`
handler, so its answer is plain adjacency — `default-step`
(`direction.lisp:43`) next to the neighbour — and a container child on that side
is entered.

## Decision to take

Proposal: **an accordion's children are its slots, and taking a slot is a swap,
container or window.** The accordion's axis is the whole meaning of its child
order, so a step along it is never a dive. A dive is what a perpendicular step
into a column means — `(share-h …)` moving right into a `share-v` — and that
stays as it is.

## Sketch (two small pieces, no new machinery)

1. `take-step`: honour `:swap`. The answer already means "exchange places"
   (`move-child`, `src/model/tree.lisp:170`) and `master-step` already answers it
   (`swap-with`, `direction.lisp:71`); today the container test runs first, so
   `(:swap C)` with a container sibling enters too. For adjacent members a swap
   and the place path give the same order, so no other movement changes.
2. Accordion gets `:step 'accordion-step`, answering `(swap-with neighbour)`
   along its axis and nil at an end, so `climb-beside` and the root wrap are
   untouched. `master-stack-step` is the precedent.

Not touched: focus (IMP-135 is that half), weights (the accordion derives heights
from strips), and `tabbed`'s non-axis step, which walks tab order in every
direction by design.

## Verification

The move table in `t/direction.lisp` gains both reproductions and the leaving
case beside them. Layout is unaffected — the accordion's rules read the same
child order — so no plan fixtures move. Live check: a concertina holding a tab
group and a column, drag the focused window through both, then a nested
accordion.
