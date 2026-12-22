# IMP-219: Chrome at the output's scale: draw bars, rings and text at scale 2 and at fractional scales

## User intent

2026-12-22, while capturing IMP-218 (drawn icons): "backlog display scaling
too".

## Current state (checked 2026-12-22)

- Chrome surfaces are painted at their logical size with scale 1: no
  `wl_surface.set_buffer_scale`, no `wp_fractional_scale_v1`. orrery binds
  `wp_viewporter` (`src/packages.lisp`) for other uses.
- The user's output is 3840x2160 at scale 1, so nothing shows the gap today.
- At output scale 2 the compositor upscales every chrome buffer: text, bar
  borders and glyphs blur. At fractional scales (1.25, 1.5) also.
- Elsewhere, IMP-147/IMP-148 assume logical pixels and matched captures at
  scale 1 only.

## Sketch

- Learn each output's scale: integer from `wl_output.scale`; fractional from
  `wp_fractional_scale_v1.preferred_scale` per surface (120ths).
- Paint into a buffer of logical size × scale (rounded), `cairo_scale` by the
  scale, and present it at logical size: `set_buffer_scale` for an integer
  scale, `wp_viewporter.set_destination` for a fractional one.
- The model stays in logical pixels; only the painter and the buffer size
  change. Pictures need no new data.
- Sharp 1px lines at fractional scales: snap rects and strokes to device
  pixels in the painter, or accept a soft edge.
- A chrome item that straddles two outputs takes the larger scale or its
  primary output's.

## Questions

- Does river forward `preferred_scale` for orrery's chrome surfaces (shell
  surfaces of the WM client), or must orrery work it out from the output?
- Ring strips 1px wide at scale 1.5: one device pixel or two?

## Note from IMP-218 (2026-12-23)

IMP-218 rounds drawn icons' grid points to whole pixels in the model
(`icon-steps`, `src/model/icon.lisp`). At scale 2 that rounds to logical
pixels and halves the resolution; for curves no snapping is right. With
this item: the model emits exact geometry, and the painter snaps
axis-aligned edges in device space, a small pure function there.

## Related

- IMP-218: drawn icons scale with a cairo scale once the painter has one.
- IMP-212: Pango text; its layouts also take the device scale.
