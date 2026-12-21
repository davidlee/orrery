# ISS-062: Strip weights leak: grouping in a run-h sums weights the strip ignores, so a window that later joins a column gets a shrinking share

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the user, 2026-12-21, in the IMP-162 join trial: a window that joined a
strip column got a quarter of its height, not half. Present in shipped code;
the trial only exercises it often.

## Reproduction (headless, `tree-join` from the IMP-162 prototype)

```
(run-h a b c)                     b joins c
(run-h a ((share-v c b) 2))       the column takes the summed weight, 2
(run-h a (c 2) b)                 b leaves: c inherits the column's 2
(run-h ((share-v (c 2) a) 3) b)   a joins c: c keeps 2, a gets 1, so 1/3
… one more leave/join cycle: c at 3, a at 1, so 1/4
```

## Cause

`run-h` lays out by width and ignores weights, so they grow unseen.
`group-children` (`src/model/tree.lisp`) gives the group the summed weight of
the siblings and keeps their weights inside it. A one-child container that
`normalise` collapses passes its weight to the child. The `group` command does
the same in a strip; so does an entry (`fresh-child`, weight 1) into a column
whose members carry leaked weights.

Inside the group, sibling weights from the parent's axis carry over to the
group's axis even outside a strip (a `share-h` grouped into a `share-v`).
Whether that is wanted is a separate question; the strip case is clearly wrong.

## Direction (not decided)

Weights are meaningful only under a rule that uses them. Grouping under a
weight-blind parent (a rule trait, or `run-h` by axis/root-only) gives members
and group weight 1. Possibly also: weights cross into a group only when the
group shares the parent's axis. Existing sessions keep their leaked weights.

Related: IMP-162 (the join trial and its column sizing: the user's options
1 equal / 2 split the neighbour / 3 fair share, still open).

User, same session: resized the joined window to 50%, it left and rejoined,
and was back at the small share. The resize evened the two windows' weights;
on rejoining, the window enters at weight 1 (`fresh-child`) against the
neighbour's leaked weight, so the resize is lost. With no leak the neighbour
would be at 1 and the rejoin at half.

## Fix (2026-12-21)

Agreed with the user. A `weightless-p` rule trait (`run-h`, `tabbed`, `overlay`,
`accordion`; nil by default). Where the incumbent's container has it,
`tree-group` gives the group the incumbent's weight alone and each member weight
1. `tree-gather` passes `:keep-weights`, so a run edit gives its weights back.
DEC-026 and SPEC-002 amended.

- A leaked weight stops mattering when its window is next grouped. A column
  that is already uneven stays so until it is equalised or regrouped.
- A run grouped with a neighbour under such a rule enters as one item: two
  windows joining one get 1/4, 1/4, 1/2, not thirds.

Not fixed: `master-stack` ignores the master's own weight, so grouping the
master with a stack window can still build up weight unseen. Weights carried
from one axis to another outside a strip also stay as they were.
