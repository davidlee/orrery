# CHR-026: reconcile-layer-outputs repeats the store-then-send step ensure-seat-object names

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`ensure-seat-object` (src/wm/seat.lisp, CHR-014) names "make the per-object
proxy, store it, then send its get request, so a failed send is never
repeated". `reconcile-layer-outputs` (src/wm/wm.lisp) spells the same steps out
for get_output. Generalise the macro (e.g. `ensure-proxy`, not seat-specific),
move it to a file loaded before wm.lisp, and use it at all three sites.

First found 2026-12-05 doing an earlier attempt at CHR-014, filed then as
CHR-016 on a side line that never merged (commit 07f30bb3); re-filed here.
