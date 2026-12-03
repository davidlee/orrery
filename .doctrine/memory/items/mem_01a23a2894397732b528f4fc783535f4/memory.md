# foot fills a proposed size exactly only when marked tiled

foot resizes by whole cells unless the window is tiled, maximized or
fullscreen. orrery's `adopt-new-windows` calls
`river-window-v1-set-tiled` with `(:top :bottom :left :right)` on each new
window, so foot takes the exact size from `propose_dimensions`.

- Integration tests compare reported sizes with layout sizes exactly; this
  depends on `set_tiled`. Without it, expect sizes rounded down to the cell grid.
