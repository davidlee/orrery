# DEC-120: A drag is a per-seat slot started by drag-resize or drag-swap and recomputed from its start tree on each op_delta

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amended (SL-012 reconcile, 2026-12-07; RV-064 F-7)

The choice now says one drag at a time in the WM: the start guard refuses while any seat's slot holds a running drag, because two seats' drags in one cell would invalidate each other at the first edit and their outlines could not say whose marker is whose (design.md § Lifecycle, guard 3). The slot stays per seat. The hit test reads the stored plan as rendered (DEC-128, DEC-133), not a fresh plan. Source: SL-012 locked design; user assent at reconcile, 2026-12-07.


## Amended (SL-040 reconcile, 2026-12-20; RV-266)

Bars start a drag through `grab-bar`, which shares the start guards. A `:move` step records motion only; the box and the drop are written elsewhere (DEC-387).
