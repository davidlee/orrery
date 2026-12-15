# IMP-160: run-h column widths: per-column width, width presets, and resize on the run axis

RFC-006 priority 1. Today `run-h` has one `:width` for the whole root
(DEC-221, `run-width` in `src/model/builtin-rules.lisp`): every column is
that fraction, weights are ignored, and `run-move-edge` returns the container
unchanged, so no column can be resized. REQ-013 criterion 3 (width presets) is
open.

## Proposes

- each column carries its own width (a weight, or a fraction of the viewport);
  the root's `:width` stays the default;
- a preset list a column steps through;
- edge-move on the run axis resizes the column instead of returning the
  container.

## Open

- How a column's width is modelled: a `run-h` param on the child, a tree
  weight, or IMP-051's shared share/run/place algebra. The last touches every
  layout and is the one route by which this could outgrow a small slice.
- Whether a width is a raw weight or a share of the viewport, and how the
  preset list is defined (rule param, style, context) — IMP-018's open
  questions apply.
- What the preset list is.

## Prototype marks the gap

`strip` and `strip-width-cycle` in `~/.config/orrery/commands.lisp` (bound
`Super+Shift+s` / `Super+Shift+w`) step the **root's** single `:width`
through `*strip-widths*` (1/5, 1/4, 1/3, 1/2, 2/3): all columns resize
together. Promote the command and retire the config copy when per-column
widths land.
