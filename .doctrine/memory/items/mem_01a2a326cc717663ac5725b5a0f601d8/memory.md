River sends a new window's first configure only from `Window.manageFinish`
(`river/Window.zig:797-873`), which runs on the WM's `manage_finish`
(`river/WindowManager.zig:196-203`). A window in `.ready` with neither
WM-requested dimensions nor fullscreen returns early and gets **no configure**
(`Window.zig:808-810`), so its client never maps.

- `propose_dimensions(0, 0)` still counts as a requested size
  (`Window.zig:647-656`); the protocol says a zero width or height lets the
  window choose its own (`river-window-management-v1.xml:457-459`). Use it for
  a window orrery keeps hidden but must let map (SL-052's held windows).
- Consequence for ordering: anything orrery sends on its connection before
  that `manage_finish` reaches river before the client can map.
