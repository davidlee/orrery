# DEC-180: Floating is per occurrence (a floating entry on the cell); the box is per window behind a cell-taking accessor

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Refined in drafting and review (SL-016 design.md): a floating entry is a tree child whose item is a window; the pure layer is given ((child . box) ...) as data (DEC-189).

## Note, 2026-12-17 (IMP-094, the user's ruling)

The box is per occurrence now: a floating entry holds its own, and `floating-box` reads
and writes the entry in the cell it is given. The window keeps the box of its last float
that went, and its next float anywhere starts there. That floating is per occurrence, and
the accessor, stand.

## Note, 2026-12-17 (IMP-180)

The pure layer is given the cell's floating list as it is, not `((child . box) ...)`: each
child holds its own box.
