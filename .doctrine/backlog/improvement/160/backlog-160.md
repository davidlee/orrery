# IMP-160: run-h column widths: per-column width, width presets, and resize on the run axis

RFC-006 priority 1. Today `run-h` has one `:width` for the whole root
(DEC-221, `run-width` in `src/model/builtin-rules.lisp`): every column is
that fraction, weights are ignored, and `run-move-edge` returns the container
unchanged. REQ-013 criterion 3 (width presets) is open.

## Model (agreed 2026-12-15)

One stored tree spans every rule (ADR-004, ADR-005), so a column's width
survives a rule change only as independent state:

- `child.width`: nil, or a positive rational fraction of the viewport.
  `run-h` reads it; nil means the root's `:width` (default 1/2), which is now
  only the default for columns carrying no width.
- `child.weight` keeps its meaning for `share-h`, `share-v`, `master-stack`.
  `run-h` ignores weight; the share rules ignore width. Cycling the root rule
  preserves both numbers: no conversion, no loss.
- A new child enters with width nil, so a fresh column takes root `:width`.
  Once resized or set from a preset it carries its own value; changing root
  `:width` leaves it alone.
- The test tree literal (`t/tree-literal.lisp`) gains the width form; the
  restart state's child form carries width and `+restart-state-format+` bumps
  4 → 5 (an old state file is dropped, as at every shape change).

Rejected:

- multiplier (`width = weight × root :width`): structurally cheap, but weights
  would mean relative shares in one rule and relative-to-unit widths in
  another; an edit under one rule changes the other's geometry.
- absolute fraction stored in `weight`, converted on rule switch: lossy without
  stashing old widths (which returns to independent state), rule-aware insertion
  would couple tree edits to rules, and cycling the root rule would lose widths.
- IMP-051's geometry algebra: touches every layout, not needed here.

Umbriel reference (`~/.local/src/umbriel`): absolute per-column fraction in
`ScrollingLayout`; each layout owns its size model; layout switch stashes and
restores scrolling extents on the leading view, with no conversion; end edge
self-resizes, start edge trades with the previous column.

## Resize on the run axis

`run-move-edge`:

- `:right` (trailing edge): self-resize that column alone by `delta` (a
  fraction of the viewport; floor `*minimum-share*` 1/20). Neighbours are
  unchanged; the strip extent changes. This gives the `+/-` column adjustment
  without touching a neighbour.
- `:left` (leading edge): with a previous sibling, trade width between the pair
  keeping their sum fixed, each floored at `*minimum-share*`. First column:
  no-op (strip origin).
- `:top` / `:bottom` return nil, so a `share-v` inside a column still trades
  its own vertical edges.

Both primitives exist as pure edits; which one mouse drag binds to each divider
is a later wiring question. Umbriel exposes both on one divider: grabbing the
left column's end edge self-resizes it; grabbing the right column's start edge
trades.

## Presets

- The root's run-h entry carries `:widths`, the preset list; default
  `(1/5 1/4 1/3 1/2 2/3)` (the config prototype's list), per-strip and
  overridable with `tree-set-param` — DEC-221's home.
- A pure next-width edit: resolve the focused column's width (root default when
  nil), step to the next entry in `:widths` (the first when the current width
  is not listed), and set that column's width.
- One command cycling the focused column through the root's `:widths`.
- IMP-018 remains for share-weight presets; this does not supply share
  rescaling. Retire `strip-width-cycle` from the config; keep `strip` (it sets
  the rule and default width).

## Phases

1. tree model: `child.width`, `child-with`, `tree-equal-p`,
   `tree-set-child-width`, fresh/equalise/group/spread behaviour, tree literal,
   restart-state encode/decode and format bump, tests.
2. placement and camera: `run-h` prefix sums of resolved widths, `run-extent`
   over children, `show-camera` passes children; tests.
3. resize: `run-move-edge` self-resize and trade; tests.
4. presets: `:widths` default, pure next-width edit, command, config
   retirement; tests.

## Open

- Preset default list: proposal is the five-fraction prototype list above;
  umbriel ships three `(1/3 1/2 2/3)`. Confirm at slice scoping.

## Prototype marks the gap

`strip` and `strip-width-cycle` in `~/.config/orrery/commands.lisp` (bound
`Super+Shift+s` / `Super+Shift+w`) step the **root's** single `:width`
through `*strip-widths*` (1/5, 1/4, 1/3, 1/2, 2/3): all columns resize
together. Promote the command and retire the config copy when per-column
widths land.

## Outcome (2026-12-16)

Delivered by SL-034; RV-207 has the evidence, and REQ-013 is `active`. What differs from the text above:

- The default presets are `*column-width-presets*`, which a root's `:widths` overrides (DEC-310).
- A column is shown at most 2 viewports wide (DEC-308).
- The config was not changed, so `strip-width-cycle` stays until the user replaces it (DEC-314).
- Resize by pointer is IMP-168.
