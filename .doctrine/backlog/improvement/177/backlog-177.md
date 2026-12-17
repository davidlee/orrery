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
