# IMP-158: Title bars for floating windows

The user, 2026-12-15: floats should have title bars; that they do not is a
missing feature, not a choice.

DEC-237 left floats out when SL-024 built ordinary titles ("Floats receive no
ordinary title"), with a global, default-off setting. A float therefore has no
caption, nothing to click or drag by, and nothing to double-click (IMP-151).

## Where the absence is built in

Found by reading, 2026-12-15; not a complete list.

- `src/model/plan.lisp`: the `:title-bars` style gives a title to visible *tiled*
  windows only.
- `maximised-title-p` (`src/model/chrome.lisp`): "a float draws no bar".
- `press-region-holds-p` (`src/wm/seat.lisp`): a press holds only while its
  subject is in the cell's *tree*, so a click on a float's title would do nothing
  until it also accepts a float.

## Questions

- Does the same setting cover tiles and floats, or does each have its own?
  SL-026 (per-context opt-in for title bars) is in design and bears on this.
- Is the bar cut from the float's box, or added above it? This decides whether
  the stored box and the minimum size (`float-min-tile`) include it.
- Stacking: the bar belongs with its own float, above lower floats and below
  higher ones, as its rings are (ISS-032).
- A pinned window draws what a float draws (DEC-260), so it gains one too.
- Should an unmodified drag on the bar move the float?

DEC-237 needs an amending note when this lands.
