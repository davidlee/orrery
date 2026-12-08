# IDE-025: Chipped bar corner: a 45-degree cut at top-left with a clean 1px border, past rect-and-text drawing

<!-- Backlog item body — context, detail, links. This prose is free-form and is
     never structurally parsed (the storage rule). -->

## What it is

An investigation, not a change: how hard is a **45° chip** cut out of a bar's
top-left corner, with its 1px border drawn correctly along the diagonal? The
point is to find out what a non-rectangular chrome item costs this model before
committing to one.

## What the code does today

Every chrome item's picture is a flat list of steps in item-local coordinates,
and there are exactly two kinds (`src/model/chrome.lisp:15-16`):

- `(:fill x y width height colour)` — a rect;
- `(:text string x y width height colour family size)`.

`src/wm/paint.lisp:50-53` paints those into ARGB32 memory with cairo:
`paint-fill` is `cairo-rectangle` + `cairo-fill`, `paint-text` is cairo's toy
font API, and `paint-step` **signals** for any other step. So nothing anywhere
draws a diagonal; every geometric decision above the painter (bar boxes, drops,
seams, ring strips, give-way) is rect arithmetic.

## The questions this must answer

1. **A third step kind.** `:path` (a device-space polygon) is easy to paint —
   `cairo-move-to`/`cairo-line-to`/`cairo-fill`. What it breaks is everything
   that reasons over steps as rects:
   - `chrome-fills-do-not-overlap` (`t/properties.lisp`, and SL-021 rewrites its
     oracle) — either the property generalises to polygons or the chip is
     expressed as rects;
   - `chrome-operations`' comparison of a desired picture against a live one, and
     the restart/`chrome-item` identity that follows from it;
   - `bar-box` / `bar-drop` / `giving-way-edge` (`chrome.lisp:157-213`) return
     and consume rects. A chipped bar's bounding rect still works for overlap,
     but a bar giving way *to* a chip would need the diagonal.
2. **1px border "drawn correctly".** This is the real question. A stroked path at
   fractional coordinates lands as two half-covered pixel columns (antialiased,
   grey). Options: snap the polygon's vertices to integer boundaries and fill
   (crisp, but the border becomes a hand-computed inset polygon at 45°, which is
   where off-by-one bugs live); set `cairo-set-antialias` to none; or keep the
   AA and accept a soft edge that matches the font's rendering and not the rects
   beside it. The border must also meet the bar's existing ring strips
   (`bar-ring-fills`, `chrome.lisp:363`) which are rects with their own corners.
3. **Is the visual gain worth it?** Bars are few, so the per-render cost is
   irrelevant. The cost is in the model's one invariant ("a picture is a list of
   rects and text"), which the overlap property, the diff and the give-way rule
   all lean on.
4. **The dishonest alternative.** A chamfer approximated by 3–4 rects (a
   staircase) is free under the current model and looks nearly right at 1px
   borders. Finding where that stops looking right is part of the answer.

## Outcome wanted

A estimate, not code: the size of the change, the invariant it costs, and a
recommendation — extend the picture vocabulary, snap rects into a staircase, or
drop the idea. If it recommends a change, it names which decisions it amends.

## Related

- SL-005 — chrome, rings, tab bars; the rect model this tests.
- SL-021 — `chrome-fills-do-not-overlap`, the property that assumes rects.
- DEC-040, DEC-041 — a chrome item is a complete value: anchor, size, picture.
- `src/wm/paint.lisp` — the cairo painter and its two step kinds.
