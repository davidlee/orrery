# ISS-057: A window reports size 0 after an orrery restart until it resizes, so its preview is not cropped

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed

At SL-042 PHASE-07 VH-1 (2026-12-19), after the user restarted orrery, the
`windows` query served `width 0` for a Firefox window. The picker's preview
crops a capture to the reported size and keeps a 0 side whole, so the preview
showed a margin. The user waived it for SL-042. Source: RV-265 F-6.

## Hypothesis (unverified)

`window-width`/`window-height` are set only from river's dimensions event
(`src/river/river.lisp:67`). After an orrery restart, river may not send
dimensions again until the window changes size. `live-window-facts` gained
`width`/`height` in SL-042, but restart-state does not restore them.

Check first: does river send `dimensions` to a new WM client for existing
windows? If not, restore the size across a restart, or ask river for it.
