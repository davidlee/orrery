# IMP-218: Drawn icons: icons as data in a grid, an :icon picture step, painted as shapes

## User intent

2026-12-22, after IMP-217 (layout glyphs from a Nerd Font): "we ultimately
want to draw our own icons for more control, as well as custom buttons
(close, minimise, maximise, float)". Agreed: drawn icons are the base the
IMP-118 buttons build on.

## Why not font glyphs

- A glyph the font lacks draws as a box or nothing (IMP-037, IMP-212).
- Glyphs differ in ink size: the user found nf-md-view_carousel too small
  beside the others at the same font size.
- One colour per glyph; a drawn icon can colour its parts (the active pane
  filled, the rest outlined) and by state.
- A config can define its own icons (PRD-003, prototype in config).

## Sketch

```
(define-icon tabbed (:grid 16)
  (:rect 1 4 14 11) (:rect 1 1 6 3 :fill t))     ; data, model layer, pure
        |
picture step (:icon tabbed x y w h colour)        ; beside :fill :text :glyph
        |
painter: scale grid -> cell, snap to device pixels, stroke/fill with cairo
```

- Primitives: rect, line, polyline/polygon; stroke or fill. Grid units, so a
  cell that is a multiple of the grid snaps cleanly.
- `:layout-glyphs` (IMP-217) maps a rule to an icon name instead of, or as
  well as, a string; `tab-face-steps` and `shaded` carry over unchanged.
- A small built-in set: the 7 layout rules, close, minimise, maximise,
  float, and IMP-118's state mark.
- Whether the step carries the icon's name (the painter looks it up) or its
  shapes (the model resolves it) is a design question: names keep pictures
  small and comparable in tests; shapes keep the painter registry-free.

## Display scaling

Chrome is drawn at scale 1 today: no `set_buffer_scale`, no fractional-scale
protocol (checked 2026-12-22). At output scale 2 all chrome, text included,
is upscaled and blurry. That gap is chrome-wide, not this item's. Once the
painter is given the scale, shapes need only a cairo scale; at fractional
scales, snapping strokes to device pixels is the one subtle part.

## Related

- IMP-217: layout glyphs, the string form this replaces.
- IMP-118: buttons and state chrome; needs this.
- IMP-212: Pango for text fallback; drawn icons take icons out of its scope.
