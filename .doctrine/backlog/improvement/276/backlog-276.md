# IMP-276: Drag a window from one output to another

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Left out of SL-058 (multiple outputs) by the user, 2026-12-31: "leave for later but make
sure it's tracked". SL-058 moves windows across outputs by command.

Today a drop onto another output is refused, and PRD-001's REQ-069 says so in a criterion:
"A drop into another tier or onto another output is refused." That criterion must be
amended before this is built.

A drag is tied to one cell: its start tree, plan and camera (DEC-120, SPEC-006). Crossing
an output means changing the cell during the drag, or at the drop.

Neighbours: IMP-185 (drag feel), IMP-266 (drags in pads and pins).

## Floats over an edge (user, 2026-12-31)

SL-058 cuts every window at its output's edge, floats too (DEC-527). The user accepts that for
now, and wants floats to hang over onto the next output once this item is built. That needs a
stacking order against the other output's windows, and presses that reach a float of another
output.
