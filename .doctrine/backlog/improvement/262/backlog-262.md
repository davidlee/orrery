# IMP-262: New fixed-size windows float, with or without a parent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Split from IMP-091 (user, 2026-12-28). It covers dialogs that set no parent.

## Sketch (proposed 2026-12-28, not agreed yet)

River has no dialog flag. A client that allows one size only is the best sign available: the
`dimensions_hint` minimum and maximum are equal, and not 0, on both axes. orrery ignores the
maximum today (`src/river/river.lisp`).

- Record the maximum beside the minimum.
- Widen the default of IMP-260's predicate: true for a parent or a fixed size.

The cost: some fixed-size main windows, small utilities and some games, will float too. The
config can narrow the predicate. If that proves a nuisance in use, keep the predicate and
return its default to parents only.
