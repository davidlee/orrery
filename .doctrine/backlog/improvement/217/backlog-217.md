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

## Revision: always the innermost rule (2026-12-22)

After promoting, the user saw no icon: the live tree (share-h root, windows
with siblings, an accordion of two) had no bar the "in doubt" rule covered.
User: "monocle layouts should always have an icon. So should single-child
tabs. I'd say just always show whatever the 'innermost' container rule is."

Now every bar and tab ends in the glyph of its innermost container: a
container subject's own rule, else the rule of the window's direct parent.
`named-layout` became `innermost-container`; the lone-window condition is
gone. A rule missing from `:layout-glyphs` shows none, which is how to quiet
one. The "Where the layout is in doubt" section above is superseded.

## Revision: icon colour from the fill (2026-12-22)

User: "show it in a different colour than the title. more subtle like -
ideally calculate a 20% darker & more saturated colour from the titlebar
colour". `shaded` (`src/model/style.lisp`, pure, HSL): lightness × 4/5,
saturation × 6/5 capped at 1, alpha kept. The glyph takes the bar's fill
shaded, or the text colour when the fill is clear.

Open: on the user's dark fills the shade is near-invisible (#282828 →
#202020, #303540 → #252A34); on the focused orange it reads (#d58600 →
#aa6b00). If that is too subtle, a fix is a shade toward the text colour
for dark fills, or making the factors style settings.

## Revision: subtle but visible (2026-12-22)

After promoting, the user found the icons invisible on dark bars (as the
note above predicted) and asked for "subtle but visible". `shaded` now moves
HSL lightness a fixed STEP (0.2) away from the fill: darker where that leaves
at least 0.2, else lighter; saturation × 6/5 as before. On the user's
palette: focused #d58600 → #6f4600, active #303540 → #59647d, inactive
#282828 → #5b5b5b, minimised #4a2f2a → #915449, pinned focused #af3a03 →
#ff6319 (the brightest; it lightens because its lightness is 0.35).

## Revision: distinct share-h and scrolling glyphs (2026-12-22)

User: "can't tell scrolling from share-h" (view_parallel and view_carousel
are both vertical bars side by side). User config now: share-h
view_split_vertical (U+F0BCC), share-v view_split_horizontal (U+F0BCB), run-h
arrow_left_right_bold (U+F0E74).

User, after: the root "wasn't actually a scrolling layout. See that's why i
need the icons" — the original icons did their job. Restored share-h
view_parallel and run-h view_carousel; share-v back to view_sequential too: the
original set stands.

User found the carousel too small to make out; run-h now view_array
(U+F056B), on trial.

## Revision: glyph size (2026-12-22)

User: "can we bump the size on all of them a wee bit". New style key
`:glyph-size`, nil for the font size: the glyph's font size and its cell's
width. The user's config gets `:glyph-size 21` (font 18, bar 22) after
promote, not before (a new key breaks the live config until then).

## Outcome (2026-12-22)

Promoted at rqrslwxr; the user's config sets `:glyph-size 21`. Resolved
done. Shipped behaviour: every bar and tab ends in its innermost container's
glyph, in the fill shaded 0.2 lightness away and 20% more saturated, at
`:glyph-size`. Glyphs live in the user's config only (no repo default);
run-h's view_array is on trial.
