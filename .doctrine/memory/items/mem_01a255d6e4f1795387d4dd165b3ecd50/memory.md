The model chooses a role in src/model/chrome.lisp. The WM creates and places
that role in src/wm/chrome.lisp.

- Ring strips have absolute screen positions and empty input regions. They
  frame shown items, including a folded strip with a hidden window. Bars
  cover unfocused tiled rings at a seam. The focused tiled ring sits above
  bars. Each float's rings sit immediately below that float in plan order.
  See DEC-242, RV-113 and ISS-032.
- Bars and interaction outlines use screen surfaces. A chrome item's press
  regions are its surface's input region: a folded strip has one, a shared tab
  bar one per tab that holds a window. River names the hit surface, the WM looks
  up that live item, and the seat's pointer position picks among several
  regions (PRESSED-REGION). Titles and outlines have empty input regions. See
  DEC-234 and CHR-036.
- Float shadows use window-below decorations. They move with the window.
  River clips decorations with a window clip. A content clip applies to the
  client's content while keeping its decorations visible. See DEC-226.
