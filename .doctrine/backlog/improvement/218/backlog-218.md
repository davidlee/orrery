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
is upscaled and blurry. That gap is chrome-wide: IMP-219. Once the
painter is given the scale, shapes need only a cairo scale; at fractional
scales, snapping strokes to device pixels is the one subtle part.

## Agreed design (2026-12-23)

The user agreed this sketch; work runs in jj workspace `imp-218`.

```
icon value (pure data, model layer)
  (:grid 16 (:rect 1 4 14 11 :frame 1) (:rect 1 1 6 3))
        |  :layout-icons  rule -> string | icon
        v
tab-face-steps: same cell, same colour; emits
  (:icon <icon> x y w h colour)   ; or :glyph for a string
        |
        v
paint-icon: scale grid -> cell, fill each shape (even-odd), one colour
```

1. The step carries the icon's shapes, not a name: no registry, the painter
   stays lookup-free, a config icon is just a list, pictures compare with
   `equal`.
2. No `define-icon`: an icon is a value. Built-ins are one constant plist,
   rule to icon. `:layout-glyphs` is renamed `:layout-icons` and takes a
   string or an icon per rule; the user's config changes with it.
3. Fill-only primitives: `:rect`, `:frame` (outline of a width), `:polygon`.
   No strokes: filled edges on a grid-multiple cell land on whole pixels, so
   snapping is rounding the scaled corners. Adds cairo `line_to`,
   `close_path`, even-odd fill rule.
4. One colour per icon; filled vs outlined parts come from `:rect` vs
   `:frame`. Per-part colour by state waits for IMP-118.
5. Scope: data form, `:icon` step, painter, the 7 built-in layout icons.
   Button icons and the state mark land with IMP-118. Scale stays 1
   (IMP-219); snapping goes through one function so scale is a later
   argument.

## Outcome (2026-12-23)

Landed in jj workspace `imp-218` (`feat(IMP-218): drawn layout icons`).

- `src/model/icon.lisp`: `icon-p`, `shape-rings`, `icon-steps`,
  `*layout-icons*` (the 7 rules, grid 16). Exported from `orrery.model` and
  `*layout-icons*` from the facade, so a config can write
  `:layout-icons orrery:*layout-icons*` or mix entries.
- Refinement of decision 1: the step is `(:shape rings colour)`, rings
  already scaled to whole pixels, not `(:icon <icon> x y w h colour)`. The
  scaling and snapping are then pure and tested in the model (ADR-003); the
  painter only fills a path. One step per shape, so overlapping shapes both
  fill and even-odd cuts holes within a shape only.
- The icon sits in the largest square of the cell (`:icon-size` wide, bar
  high), centred.
- `src/wm/paint.lisp`: `paint-shape`; cairo `set_fill_rule`, `line_to`,
  `close_path`.
- Renamed `:layout-glyphs` -> `:layout-icons`, `:glyph-size` -> `:icon-size`
  (the cell sizes both forms); `bar-glyph` -> `bar-icon`.
- Rendered the 7 icons at 16, 21 and 32 px with the real painter: edges
  sharp at all three.

Evidence: `just test` 29382/29382; `just lint` 0 warnings. Not yet run:
`just integration`, `just perturb` (another session's river suite was
running). The default style still has no icons.

Resolved 2026-12-23: the user eyeballed it live ("a step up in legibility")
and promoted it to main and stable, `just promote` running the gate and
integration. The config was moved to `:layout-icons orrery:*layout-icons*`
and `:icon-size 16` at deploy.

Was pending: the user's config (`~/.config/orrery/init.lisp`) still says
`:layout-glyphs`/`:glyph-size`. It must change at promote, not before
(the live build rejects the new keys).

## Toward richer chrome (2026-12-23)

The user asked whether this is the base for richer chrome (rounded buttons
and so on). Yes, by its picture model: chrome is data, one painter interprets
it. Three changes, recorded on the items that force them:

1. `:shape` rings are straight-edged only. Rounded corners, pills and
   circles need a general path step: `(:path segments colour)`, segments
   `(:move x y)` `(:line x y)` `(:arc ...)` / `(:curve ...)`, filled (later
   stroked). Round-rect and the like are model helpers that emit paths; the
   painter gains one primitive. `:shape` is the straight-line case.
2. Snapping moves to the painter (IMP-219): the model rounds to logical
   pixels, which loses resolution at scale 2 and is wrong for curves.
3. Colour by role and state (IMP-118): shapes carry a role (`:fg`, `:accent`,
   `:bg`); the model resolves it from state; the painter still sees colours.

Out of chrome's reach (river, not this design): rounding the client's own
corners, and blurred shadows. Order: paths; snapping with IMP-219; roles
with IMP-118.

## Related

- IDE-040: a shared picture library, for a sister app as well.
- IMP-217: layout glyphs, the string form this replaces.
- IMP-118: buttons and state chrome; needs this.
- IMP-212: Pango for text fallback; drawn icons take icons out of its scope.
