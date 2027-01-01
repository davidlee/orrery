# Pointer

What the mouse does: clicks and drags on windows, and on their bars. "Bar" here means
a title, a tab, or the strip a folded window or container shrinks to. The wheel is
under [keys](keys.md#wheel).

## Drags

| drag | on a tile | on a floating window | on a floating container |
|---|---|---|---|
| Super+MouseLeft, anywhere on a window, or on a folded strip in a float | places the window | moves the float | moves the whole float |
| MouseLeft, on a title or tab | places the window | moves the float | places that window alone: drag it out, or elsewhere inside |
| MouseLeft, on the strip of a folded container | places the container | moves the float | places that container alone. On the bar of a minimised float: moves the float |
| Super+MouseRight | resizes | resizes the box | resizes the edge under the pointer: a split inside, or the box. On the strip of a folded container: the box |

A float minimised to its bar can be moved but not resized: Super+MouseRight on the bar
does nothing. Super does nothing on a strip among the tiles.

To **move** is to follow the pointer as a free box. To **place** is to put something in
the layout: nothing changes until you let go, and an outline shows where it will land.

One rule covers the bars. A bar drags what it names, and the drag starts out as
the kind of place that thing already has: a whole float is moved, and anything in a
layout is placed. A tab that holds a container drags the container.

### While dragging

| | does |
|---|---|
| hold Shift | the other thing: place a float, or float what would be placed. Let go to go back |
| hold Alt | swap with what is under the pointer, instead. Let go to stop swapping |
| press Super+MouseRight | switch between placing and floating; press again to switch back. Super has to be held, even in a drag that began without it |

So to put a floating window among the tiles, drag it with Shift held. To float a tile,
do the same. Super+Shift+MouseLeft and Super+Alt+MouseLeft start a drag with the key
already held. With both held, Alt wins. Super+MouseRight does as Shift does, without
holding a key; Shift then reverses it.

In a drag from a bar without Super, press Shift or Alt after the drag starts: one held
since before isn't seen.

Alt swaps places, whatever the two things are. A float swapped with a tile takes the
tile's slot, and the tile floats in the float's box.

### Where a drop lands

| let go over | the result |
|---|---|
| a window | beside it, on the side whose edge is nearest |
| a window, within 24 pixels of an edge it shares with its container | beside the whole container |
| a title | the two become tabs |
| a tab | a new tab, before or after that one, by which half you are on |
| a floating window | as above: the two share the float's box |

The outline's colour says which kind of drop it is:

| outline | drop |
|---|---|
| pale yellow | none: this is what you are dragging |
| green | placed |
| blue | swapped |
| pink | floated |

**No green, blue or pink outline means no drop**, and letting go changes nothing. (A float
that is only being moved has no outline for its landing either: it is already there.)
You can't drop on a gap, on the thing you are dragging, on a folded strip or minimised
bar, on a pad or a pinned window, or on [another display](outputs.md). A tile can still be floated
over a folded strip.

### Drags and embeds

A window that an [embed](keys.md) shows can be placed, swapped and resized among the
others in that embed. The change is made in the context it comes from, so every context
that embeds it shows it. Drag the embed by its name to move it whole. To put a tile beside
an embed, let go within 24 pixels of the embed's edge.

Dragged out of the embed, or floated, a window becomes a tile or a float of the context you
are in, and stays in its own context too. The embed shows it again once you detach it
here. Within 24 pixels of the embed's edge, on another of its windows, is out: beside the
embed.

Dragged into an embed, a tile joins the context it comes from and leaves the one you are in.
On the embed's name, it makes tabs with the whole embed instead.

Dragged from one embed to another, a window moves: it leaves the context of the first, and
so every other context that embeds it, and joins that of the second.

A drag can't swap across an embed's edge or take a container out of an embed: no outline
shows. Nor can a window go into an embed whose own context floats it.

### When a drag doesn't start

- A drag from a bar starts once the pointer has gone more than 8 pixels. Until then
  it is a click.
- A bar can be dragged by the left mouse button only. Touch and pen just click it.
- While a [strip slides](layout.md#scrolling-strips), its tiles can't be dragged.
- While a window is maximised or fullscreen, nothing on its display can be.

## Clicks on bars

| on | click | double-click |
|---|---|---|
| the title of a window | focuses it | minimises it |
| a tab | shows and focuses its window | the same |
| the bar or tab of a minimised window, or of a shaded float | opens and focuses it | the same |
| the bar or tab of a minimised container | opens it, and focuses the window in it you used last, of those not minimised | the same |

After a click has opened something, clicks on bars do nothing for
`orrery:*double-click-interval*` milliseconds (300), as another bar may have come under
the pointer. That is also the longest time between the two clicks of a double-click.

## Resizing

Super+MouseRight divides the window into a 3×3 grid. A corner cell moves that
corner's two edges, a side cell moves one edge, and the centre moves the nearest. On the
strip of a folded container in a float, the grid is over the whole float, and only the
float's own edges move.

## Keys for the same things

| drag | keys |
|---|---|
| place | Super+Shift+arrow |
| swap | Super+Shift+End / Home, Super+Shift+Tab |
| switch between tiled and floating | Super+l |
| resize | Super+r, then an arrow |
