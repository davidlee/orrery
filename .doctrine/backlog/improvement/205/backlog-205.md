# IMP-205: Show the pending split: a decoration on the side the next window will take

Asked by the user, 2026-12-20, after `IMP-204`: draw a hint decoration while a split is
active, that is, after `split-*` and before the next window takes the hint.

## Terrain

- **The hint** is one slot per cell, `(hint target side)`: `set-hint` (`split`,
  `src/commands/commands.lisp`), `take-hint` (`entry-position`), `clear-hint`. In an embed it is
  on the home's cell (`holding-cell`). `cell-hint` was read only by tests before this.
- **Stored is not active.** A focus change does not clear the hint; whether it applies is
  decided at the insert (`entry-site`, `policy-position`). So the decoration should follow what
  the next window would do, from the same decision, and not the slot alone.
- **Drawing** has a pattern to reuse: `rect-outline`, `selection-outline` and `drop-outlines`
  (`src/model/chrome.lisp`), gathered as the interaction outlines by `chrome-parts`, raised
  above every tier by `outline-operations`, which lists the kinds `:selection` and `:drop`. The
  WM side is `tier-chrome` (`src/wm/wm.lisp`). `drop-key` and `*drop-hint-colours*` serve drags.

## Settled in the sketch (the user, 2026-12-20)

- **What is drawn:** a strip on the hinted side of the target, just inside its edge and the
  whole length of it. Not the rect the next window would take: that lies across windows that
  have not moved yet, and may be off-screen.
- **When:** exactly while the next new window would take the hint, so it goes when the focus
  leaves the target and returns with it. One exception: with the keyboard in a pad or on a pin
  it is hidden, though a window opening beneath would still take the hint.
- **Lifetime:** one shot, as before (`DEC-025`, the insertion hint). The same split again
  cancels it. That is in the key commands (`split-left` and the rest); the function `split`
  always sets.
- **Colour and width:** its own style settings, `:split-width` and `:split-colour`. The hue
  is a drag's "lands beside" green. First tried at 12 px and 50% opacity; after seeing it on
  screen the user settled on 20 px and `#8ec07cdd`, now the defaults (2026-12-21).

No prototype: the config has no hook for drawing chrome, and the width and colour can be tuned
live in the style.

## Built (2026-12-20)

- `pending-split` (`src/wm/context.lisp`) says which hint is active. It asks `cell-entry-site`,
  which `entry-position` now asks too, so the strip and the placement share one decision.
- `split-strip` (`src/model/chrome.lisp`) draws it; `tier-chrome` gives it to the tier that
  holds the target; it is raised with the interaction outlines, above the selection's.
- `toggle-split` (`src/commands/commands.lisp`) sets or cancels.
- Tests: `t/pending-split.lisp`. They cover a tile, a lone float, a floating container, an
  embed and a pin. The user has seen it on screen and
  is happy with it (2026-12-21).
- The struct `style` has two new slots, so a running image needs a restart.

## Related

- `DEC-025`, and `DEC-190`, which widened it to the tile focused before a float. Since
  `IMP-204` a new window or paste from a lone float without a hint floats, so a hint on that
  tile then lapses; it still applies to what enters the tiles without following the focus, as
  `attach-window` does.
- `IMP-048` would move the hint onto the selection mechanism. Not needed first.
- `IMP-185` has the look of the drag hints.
