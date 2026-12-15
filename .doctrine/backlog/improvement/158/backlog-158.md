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

## The sketch checked against the code (2026-12-15)

The claim that rings, shadow, hit area and caption follow a bar's bounds holds in
part.

| what | follows a bar's bounds? | evidence |
|---|---|---|
| rings | yes | `plan-item-frames` gives `ring-strips` the bar's bounds |
| pointer hit area | yes | `plan-hit-rects` reads the same frames |
| caption and press region | yes | both come from `bar-items`, one per placed bar |
| shadow | **no** | `window-shadow-strips` starts from the placement (`border-box`) |

Probed: a titled tile with its bar at y 10 to 30 has a right-hand shadow from y 30
plus the throw, so nothing beside the bar. A float built as sketched would show the
same gap. Titled tiles have it today.

Missing from the sketch's list of changes:

- `layer-plan` (`src/model/display.lisp`) drops every bar from a floating tier, so
  the bar would never be drawn. It must split bars by layer, as it splits windows.
- `following-bar-p` compares all bars, so a float's bar that happens to line up with
  a tile's would leave out a border line. Only bars of one layer may follow.
- `resized-tile` stops a dragged top edge at `float-room`; that room must leave
  space for the bar, or a resize ends where the clamp then moves it.
- `maximised-title` and `maximised-title-p` assume a tile.

The clamp needs one change: `clamped-tile` takes the style, and showing, moving,
nudging and resizing a float all go through it or `floating-tile`.

The drag: river (dba7e0e) starts a pointer op from an unbound press on a shell
surface, and the last button's release schedules `op_release`
(`Cursor.processButton`, `opStartPointer`). Read, not run. `drag-start-site` finds
the float by its frame, bar included, so a touch on the bar with the mouse elsewhere
can be refused by requiring that the site's window is the pressed region's.

## Rulings (user, 2026-12-15)

- **Off screen:** floats can go off screen, title included; Super+drag reaches
  them. So the sketch's clamp is dropped, and neither the position clamp nor a
  top-edge resize makes room for the bar. A title moves no float.
- **Maximised:** a maximised float's title is carved from the maximised area, as a
  tile's is.
- **Screen edges:** commands that will move a float to the top edge inset it by the
  bar's height. They do not exist yet: IMP-152.

A window's shadow is now thrown by its bar and client together, for titled tiles as
well as floats.

## Built (2026-12-15)

Two commits: the bar, then the drag. A press on a float's title focuses it and
starts the `:move` drag; a click without motion changes nothing. A maximised
float's title only focuses, since no drag starts under a zoom.

Known limits: any unbound button drags. A touch on the bar while the mouse happens
to rest on that same float starts a grab with no button held, which lasts until the
next mouse click. Not tried in the user's live session.
