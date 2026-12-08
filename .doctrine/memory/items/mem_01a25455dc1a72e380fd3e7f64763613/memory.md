A client is free to ignore a proposed size: a terminal will not shrink below
its own minimum. It then draws the size it kept, from the placement's origin,
and river clips nothing of itself. So `placement-rect` is *proposed* space.

**Since SL-022 (IMP-115) render trims that.** `window-render-operations`
(`src/model/plan.lisp`) emits `(:clip window …)` with every visible
`:show`/`:position`, sent as `set_content_clip_box`: the placement in the
window's own frame, recomputed from the plan each render, so the painted extent
*is* the placement. Content, not window: river clips a window's decoration
surfaces by its *window* clip box, and the rings round a placement are
decorations (`mem.river.clip-boxes`). Consequences:

- Anything drawn round a window — rings, shadows, the swap outline — reads
  `placement-rect`, never the client's size. `window-drawn-rect` is gone.
- Input reads the placement too. River's hit test follows the content clip
  (QUE-011, answered by the user's probe on 2026-12-09), so a clipped-away
  pixel takes no press. `hit-tile` reads the placement grown by its rings, and
  `window-client-rect` is gone. A window paints to, and takes input in, its
  placement and nothing more.
- `size-of` is still asked per window per render, for the client origin of every
  chrome item, which is window-relative.

The asymmetry does *not* make the reported size a floor. `dimensions` says where
the client is drawn, and a pane popped to floating while nearly fullscreen
reports nearly fullscreen; feeding that to a resize floor made the drag sticky
there and the float could never be made small again — the user hit this on the
first cut, 2026-12-08. A minimum comes from exactly one channel,
`river_window_v1.dimensions_hint` (0 meaning "no preference"), which orrery does
not handle yet (IMP-091); until then the floor is `+float-min-side+`, a
placeholder 100 px a side.
