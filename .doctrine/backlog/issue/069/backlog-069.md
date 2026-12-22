# ISS-069: New floats open flush when the context's gaps are toggled off

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

A window that opens from a focused lone float floats beside it, placed by
`opened-float-box` (IMP-204), STYLE's `:inner-gap` apart. The caller,
`open-float`, passes the context's style. `toggle-gaps` sets that context's
`:inner-gap` to 0, so in such a context new floats open flush against the float
they came from. Seen in `emacs-org`, `postal` and `emacs`, all toggled off.

## Ruling (user, 2026-12-22)

Floats open apart by the global style's `:inner-gap` (`*style*`), whatever the
context's toggle. The toggle governs tiles only. No new style key.

## Sketch

- `opened-float-box` takes the gap as its own argument; the context style still
  gives padding, bar height and titles.
- `open-float` passes `(style-inner-gap *style*)`.
- Test: a float opened under a gapless context style, given the style's gap,
  still opens that gap apart.

## Outcome

Fixed as sketched. IMP-204 asked for "the default gap"; reading it from the
context's style was the slip. `opened-float-box` takes GAP; `open-float` passes
`(style-inner-gap *style*)`. Test:
`a-window-opened-from-a-float-keeps-the-styles-gap-with-the-contexts-gaps-closed`
(t/float-boxes.lisp), red at x=300, green at 310. Unit suite and lint green.
Live after the next promote.
