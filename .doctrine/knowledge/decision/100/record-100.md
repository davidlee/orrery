# DEC-100: Per-occurrence state lives in the cell, on the occurrence’s record; the window struct holds only what river reports about the client

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Note, 2026-12-07 (SL-016 reconcile, RV-075)

Applied by SL-016 after SL-015's refinement: the floating box is orrery's own per-window state (the window struct's floating-box slot); whether a window floats, and its marks, stay on the occurrence's record (the floating entry, a child). Per-occurrence boxes are IMP-094.

## Note, 2026-12-25 (SL-052 reconcile, RV-301 F-2; DEC-457)

The window struct also holds the client's pid, which river reports once. It is per window: it does not differ between contexts. Whether a window waits for a claim is on neither record; it is WM state (`wm-holds`), as such a window has no occurrence yet.
