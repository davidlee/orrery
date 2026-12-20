# DEC-127: A drag ends when its cell stops being current, its tree is replaced, its window closes or leaves the tree, or the WM area changes; checked in manage and before every edit

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



## Amended (SL-012 reconcile, 2026-12-07; RV-064 F-7)

The focus history is among the inputs drag-live-p compares, beside area and style (design.md § Lifecycle, Liveness): it picks each container's active child, so it can decide which tab is visible and, for a configured rule, rects. Source: SL-012 locked design; user assent at reconcile, 2026-12-07.


## Amended (SL-040 reconcile, 2026-12-20; RV-266)

These premises hold for a `:resize` only. A carry follows DEC-375 and, at the release, DEC-387.
