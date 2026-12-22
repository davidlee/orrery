# IMP-217: Layout icon at the right edge of a title where a container's layout is in doubt

## User intent

2026-12-22: the user asked for an icon at the right-hand edge of a title bar
that identifies the container layout, where the layout might be in doubt.
Agreed shape (user: "yeah that"): (a) the bar of a container shows that
container's layout, plus (b) a window alone in its container shows that
container's layout on its own bar.

## Where the layout is in doubt

1. A container whose inside is hidden or summarised: a folded accordion strip,
   a tab, a title whose subject is a container (`firefox +2`).
2. A container with one child: every rule looks the same, so where the next
   window goes is unknown.
3. Rules that can look alike (share-h vs master-stack at two children, run-h
   that fits). Not covered by this item: the root has no bar (IDE-026 covers
   the root's rule in the shell bar).

## Sketch

- Style key `:layout-glyphs`: a plist of rule → string, nil by default (the
  feature is off). One source of glyphs; no rule trait. Shipped config sets
  Nerd Font glyphs.
- `bar-glyph` (chrome.lisp), pure: the glyph for a bar or tab subject — a
  container's own rule, or a lone window's parent rule; nil otherwise.
- `tab-face-steps` takes the glyph: a cell one font-size wide at the right,
  inside the inset; the label clips before it. Covers titles, folded strips
  and tabs alike.
- New picture step `:glyph`, painted centred on its ink in its box (cairo
  text extents binding).

## Acceptance

- With `:layout-glyphs` nil the pictures are unchanged.
- A container's title, strip or tab ends in its rule's glyph; a lone window's
  in its parent's; a window with siblings has none.
- The glyph is drawn inside its cell, centred, and nothing outside the bar.

## Implementation (2026-12-22)

- `:layout-glyphs` style key (`src/model/style.lisp`), nil by default;
  `ORRERY.WM:DEFAULT-STYLE` leaves it out. The user's config
  (`~/.config/orrery/init.lisp`; the repo's `config` is a gitignored symlink
  to it) sets Nerd Font Material glyphs: share-h view_parallel, share-v
  view_sequential, master-stack view_quilt, overlay layers, tabbed tab,
  accordion unfold_more_horizontal, run-h view_carousel. Nothing in the repo
  ships them; the feature commit's message says it does, wrongly.
- `named-layout` / `bar-glyph` (`src/model/chrome.lisp`): the parent of a
  window comes from `lineage` over `plan-holding-tree`, so floats work too.
- `tab-face-steps` takes the glyph: titles, folded strips and tabs share it.
  The glyph is dropped when the text area is narrower than one font size plus
  an inset.
- `:glyph` picture step, painted centred on its ink (`cairo_text_extents`,
  `cairo-ink-left-width`).
- Tests: `t/chrome.lisp` § Layout glyphs (4), `t/style.lisp`, `t/paint.lisp`
  (glyph centred, nothing outside). The perturbed style in
  `scripts/perturb-defaults.lisp` now sets glyphs.

## Not covered

- The root container has no bar: IDE-026.
- Ambiguous rules with several children and a visible layout (share-h vs
  master-stack at two children) get no glyph, as agreed.
