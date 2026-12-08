river-window-management-v1 (v7) splits the two: rendering state and window-management state.

Rendering state — applied by river at `render_finish` via wlroots scene nodes, arbitrary rate, no client round-trip:
- `river_node_v1.set_position`
- `river_window_v1.set_clip_box` / `set_content_clip_box` (window-local rects; see mem.river.clip-boxes)
- `river_node_v1.place_top` / `place_above` / `place_below` (z-order)
- `river_window_v1.set_borders` (RGBA + width), `hide`
- `river_shell_surface_v1` surfaces with their own node; `sync_next_commit` makes a surface commit atomic with the same frame

Window-management state — needs a `manage` sequence and the client's cooperation:
- `propose_dimensions`/`suggest_dimensions`. `manage_finish` waits on a tracked configure with `startTimeoutTimer(wm, 100)` (100 ms) before `render_start`, and the client picks its own size anyway (foot snaps to cells).

So: per-frame motion is a position problem. Animate slides, reveals, z-order, border colour. Do not plan on animating size, opacity, scale or a content cross-fade — the protocol has nothing for alpha or transform, so a "genie" or a size morph would mean buffering and replaying client content ourselves. See IMP-103.
