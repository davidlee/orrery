`river_window_v1` (window-management protocol v7) carries the only mask river offers: two rects, both *rendering* state, so both may be sent every frame with no client round-trip.

- `set_clip_box(x, y, w, h)` — clips content, borders and decoration surfaces.
- `set_content_clip_box(x, y, w, h)` — clips content only; border edges are re-placed around the intersection of the content and this box.
- Coordinates are relative to the window's top-left corner. Only `width`/`height` must be ≥ 0; `x`/`y` may be negative. A zero width or height (the initial state) disables that box. Both may be enabled at once and river intersects them.
- Ignored entirely while the window is fullscreen (river substitutes the output's box).

Implementation (`river/Window.zig`, `applySurfaceClip`, `drawBorders`): disjoint non-empty boxes disable the surface tree outright; otherwise the intersection reaches wlroots as `wlr_scene_subsurface_tree_set_clip`. Border edges are truncated by intersecting each of the four rect nodes with the clip box.

Consequences worth remembering:

- There is no soft mask — no gradient, feather or rounded corner. Clipping is a hard wipe.
- There is no clip on `river_shell_surface_v1`, layer surfaces or node objects. WM-drawn chrome is clipped by drawing less of it.
- Popups escape: river clips the xdg subsurface tree, but `popup_tree` is a sibling and stays unclipped.
- Because the box is anchored to the window, masking a window against some other rect means sending `(rect − window origin)` each frame.
- The content clip trims input as well as paint: a press on a clipped-away pixel does not reach the window (QUE-011, answered by eye on 2026-12-09 with the accordion prototype: presses in the seams between folded strips and columns hit nothing). Likely mechanism, unchecked in source: `wlr_scene_subsurface_tree_set_clip` crops each surface buffer node, so the scene hit test sees the cropped node.

Because the box is window-local, it also expresses "clip this window to its cell (or the on-strip rect)" — the fix for off-strip bleed onto a second output, built by SL-058 (DEC-527, `cut-rect`; IMP-102), and for the on-screen/clipped classification in IMP-052. See IMP-103.


**A window clip also trims the window's decoration surfaces** — river hands
`requested.clip` to every `Decoration` (`Window.renderFinish`), and
`Decoration.renderFinish` translates it by the decoration's offset before
clipping its surface tree. `set_content_clip_box` excludes "borders and
decoration surfaces". So a WM that draws chrome as a decoration (orrery's rings
are `get_decoration_above`, shadows `get_decoration_below`) must use the
*content* clip to trim a client: `set_clip_box` cuts its own chrome away. Cost:
one user's first look, SL-022.
