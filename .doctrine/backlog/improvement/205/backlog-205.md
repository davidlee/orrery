# IMP-205: Show the pending split: a decoration on the side the next window will take

Asked by the user, 2026-12-20, after `IMP-204`: draw a hint decoration while a split is
active, that is, after `split-*` and before the next window takes the hint. Nothing is
designed or agreed yet; the rest of this is read in the code.

## Terrain

- **The hint** is one slot per cell, `(hint target side)`: `set-hint` (`split`,
  `src/commands/commands.lisp`), `take-hint` (`entry-position`), `clear-hint`. In an embed it is
  on the home's cell (`holding-cell`). `cell-hint` is read only by tests today.
- **Stored is not active.** A focus change does not clear the hint; whether it applies is
  decided at the insert (`entry-site`, `policy-position`). So the decoration should follow what
  the next window would do, from the same decision, and not the slot alone.
- **Drawing** has a pattern to reuse: `rect-outline`, `selection-outline` and `drop-outlines`
  (`src/model/chrome.lisp`), gathered as the interaction outlines by `chrome-parts`, raised
  above every tier by `outline-operations`, which lists the kinds `:selection` and `:drop`. The
  WM side is `tier-chrome` (`src/wm/wm.lisp`). `drop-key` and `*drop-hint-colours*` serve drags.

## To settle

- **What is drawn:** a strip on the hinted side of the target, or the rect the next window
  would take (as a drag's drop hint shows, `hint-box` in `src/model/drop.lisp`)?
- **When:** only while the next window would take the hint, so it goes when the focus leaves
  the target and returns with it?
- **The hint's lifetime.** `DEC-025` (the insertion hint: one shot, used only if its target
  still has the focus) says to reconsider it once hints are drawn. It also has no cancel
  command, which a visible hint may call for.
- **Colour and width:** their own style settings, or a drop hint's?

## Related

- `DEC-025`, and `DEC-190`, which widened it to the tile focused before a float. Since
  `IMP-204` a new window or paste from a lone float without a hint floats, so a hint on that
  tile then lapses; it still applies to what enters the tiles without following the focus, as
  `attach-window` does.
- `IMP-048` would move the hint onto the selection mechanism. Not needed first.
- `IMP-185` has the look of the drag hints.
