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

## Decided (user, 2026-12-15)

- **Size:** the bar is added above the float's box, not cut from it. The stored
  box and the client keep their size when titles are switched on or off.
- **Setting:** one setting covers tiles and floats, until a need for two shows.
- **Dragging:** a plain drag on the bar moves the float. CHR-036 left drags that
  start on chrome out of its scope, so this item adds that.

## Constraints

- Stacking: the bar belongs with its own float, above lower floats and below
  higher ones, as its rings are (ISS-032).
- A pinned window draws what a float draws (DEC-260), so it gains one too.

DEC-237 needs an amending note when this lands.

## Sketch (2026-12-15)

Shown to the user, who then asked for it to be handed over and picked up. Two
consequences of "added above" were put to them and not answered separately, so
they are the author's choices, to confirm with the user: the clamp that shows a
float at the very top lower, and the maximised float's carved title.

The sketch comes from reading the code, not from a prototype. Two commits, each
useful alone.

**1. The bar.** `show-floating` publishes a `:title` bar per float when
`:title-bars` is on. Its reserve sits directly above the client, replacing the
top inner border, and its bounds are bar and client together. Rings, shadow,
pointer hit area and caption already read a bar's bounds, so they should follow.
What must change:

- `floating-raise-operations` raises a float's bar with its rings; the tiles'
  `:bar` raise leaves float bars out.
- Tiled rings, shadows and seams are cut by tiled bars only: a float's bar lies
  above them.
- A zoom hides bars by layer, as it hides windows, where today it hides all.
- `press-region-holds-p` accepts a subject that floats in the region's cell.
- The clamp keeps the whole bar below the area's top edge, so a float can always
  be grabbed. A float at the very top shows lower by the bar's height. The stored
  box is not rewritten by showing it.
- A maximised float has no room above it, so its title is carved from the
  maximised tile, as a tile's is.

**2. The drag.** A press on a float's bar focuses it and starts the existing
`:move` drag. `start-drag` today demands a button binding; the part after that
guard is shared. A click with no motion moves nothing.

Limits: any unbound mouse button drags. A touch on the bar arrives as the same
event but holds no pointer button, so a grab it started would last until the next
mouse click. Starting only when the pointer is inside the bar avoids most of
these, not all.

Dragging a *tile's* title (a swap, as Super+drag does) is out of scope.
