# IDE-008: Directional focus between containers at the selection's level (i3 focus left/right with a parent focused)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From SL-008 design (inq-4, user, 2026-12-05). SL-008 voids the transient
selection on any focus move (DEC-069). i3 instead moves focus to the
neighbouring container at the same level while a parent is focused.

Shape: with a container selected, a directional focus move picks the
neighbouring container at that level; the anchor becomes its active window and
the level becomes that window's depth below it. Needs a directional neighbour
for containers (DEC-018 reads window rects in the plan; container entries have
rects too, DEC-035) and a rule for neighbours at a different depth and moves
past the root. Weigh with the ambient selection kind (CPT-005) and selection
extension (IDE-007), which also move a selection by direction.
