Orrery draws in three roles, and which one it picks decides what can clip it,
move it, and press it (`src/wm/chrome.lisp`, `give-chrome-role`):

- **`:window` — a decoration above its window.** Rings. Input region kept, as a
  ring is part of its window. Placed by `river-decoration-v1-set-offset`, so the
  coordinates are the window's frame. **Clipped by the window's clip box**:
  river hands `requested.clip` to every decoration (`Window.renderFinish` →
  `decoration.renderFinish(&clip)`), and `Decoration.renderFinish` translates the
  box by the decoration's own offset before clipping its surface tree. So any
  window clip that does not contain the ring's band erases it — `set_clip_box`
  instead of `set_content_clip_box` cost every ring and shadow on screen (DEC-226).
- **`:window-below` — a decoration below its window.** Float shadows. Same
  placement and the same clipping, with an empty input region.
- **`:screen` — a shell surface with a node.** Bars, the selection outline, the
  swap outline. Positioned absolutely on screen (`river-node-v1-set-position`), so
  never affected by a window's clip. **Always empty input region**, which is why
  a bar passes a press through to whatever the node tree has beneath it.

Consequences: chrome that must lie outside a placement has to be `:screen` or
untouched by the clip; chrome that should move with a window wants a decoration;
and no chrome takes a press today except a ring, which takes it as part of its
window.
