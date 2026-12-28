# IMP-177: Resizing a run counts the weight of the bars inside it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-036 PHASE-03 (RV-234 F-6). `resize-selection` groups the run for the edit, moves an edge of the group, and spreads the
change over the members by weight. The group's weight is the sum of its members', minimised ones included, though a bar takes its
space by extent and not by weight.

Example: `(share-h () a (:minimised b) c d)`, all of weight 1, the run `a` to `c` grown by 1/10: the open windows `a` and `c` gain 0.12
of the space the bars leave, not 0.1, and `b`'s own weight changes, so it comes back wider.

The edit could take its group's weight from the open members, and spread the change over them alone.

## Built (agreed 2026-12-28)

`resize-selection` moves the edge at the weight of the run's members that take space by weight
(`run-sharers`): the open ones, or all where the container's rule lays minimised children out
by weight. The change is spread over those alone. In the example, `a` and `c` gain 0.1 together
and `b` keeps its weight.

Only resizing changes. A moved run still scales every member when it is spread out, so that a
minimised one comes back in proportion at the new scale. A run of all its container's children
is still resized as the container.

Test: `a-run-grown-counts-the-minimised-only-where-they-take-space-by-weight` (`t/selection.lisp`).
