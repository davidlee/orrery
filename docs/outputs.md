# Several displays

Plug in a second display and orrery lays windows out on it straight away. Each display
shows its own layout of the current [context](contexts.md), so a context holds one
arrangement for each.

One display has the keyboard. New windows open there, and so do orrery's messages, and
panels and launchers that don't choose a display themselves. Commands that change a layout
change that display's.

When you switch context, every display switches, except one that is
[on hold](#holding-a-display). The keyboard goes to the display where you last used the
context, or stays where it is if there is none. In a pinned window or a pad, on a display that
isn't on hold, it stays there.

A fullscreen window stays fullscreen on its display while you work on another.

## Moving between displays

| key | command | does |
|---|---|---|
| Super+u | `focus-output` | take the keyboard to another display, to the window you used last there |
| Super+Shift+u | `carry-to-output` | move the selection there, and follow it |
| Super+Ctrl+Shift+u | `move-to-output` | move the selection there, and stay where you are |
| Super+Ctrl+u | `toggle-hold` | [hold](#holding-a-display) this display on its context, or let it go |

The first three take the name of a display. The keys give them `next`:

| name | the display |
|---|---|
| `next`, `previous` | after or before this one, going round from left to right and then from top to bottom |
| `left`, `right`, `up`, `down` | next to this one on that side |
| a connector, such as `DP-2` | on that socket. `orrery outputs` lists them |

On the command line a name is plain text. In Lisp a connector is a string, and the others are
keywords:

```sh
orrery focus-output DP-2
```

```lisp
(orrery:bind "Super+bracketright" '(orrery:carry-to-output :right))
(orrery:bind "Super+F9" '(orrery:focus-output "DP-2"))
```

A name that no connected display has is refused. An empty display can have the keyboard
too: go there with `focus-output`, and the next window opens on it. Clicking on an empty
display does nothing.

What you send arrives in the context that the other display shows. A pinned window stays
pinned there. A window of a pad leaves the pad, and floats there.

### By direction

Super+arrow and Super+Shift+arrow cross the edge of a display:

- **Focus** goes to the next display on that side when this one has no more windows there; from
  a floating window, no more floating ones. It lands on the window nearest the edge you came
  over, level with the one you left.
- **A move** goes there when the selection has no place left on that side. It comes first in the
  other layout when you move right or down, and last when you move left or up, and you follow it.
  A floating window moves its box instead, and stays on its display: send it with
  `carry-to-output`.

The other commands that take a side, such as `join-left` and `split-left`, stay on one display.

With displays stacked beside a taller one, a direction doesn't always lead to the one level
with your window: it is the one nearest the middle of the edge, or of two equally near, the one
you used last. Use its connector's name, or `next`.

## Holding a display

`toggle-hold` keeps the context a display shows there while the others switch: your mail or a
film, say. Everything on it still works, and a new window that opens there joins the held
context. A second `toggle-hold` lets the display go, and it shows what the others show.

- Switching context from a held display moves the keyboard to one that isn't held. With every
  display held, a switch is refused.
- The screen doesn't mark a held display. `orrery outputs` says which are held, and with
  [`*show-context-name*`](contexts.md) set a message says so when a hold begins or ends.
- A hold lasts when the display is unplugged and when orrery restarts.
- Going to a window that a hold keeps out of sight ends the hold, unless you
  [choose otherwise](contexts.md#jumping-to-a-window-behind-a-hold).

## Windows on two displays

A window is drawn once. When two displays could show it, because both hold it in the contexts
they show, it is on the one you used last, and moves over when you go to the other. If you
minimise it on the one you used last, the other doesn't show it either until you go there.

A window in two contexts can come to be on both: sent to another display from one context, it
stays in the first display's layout of the other, and joins the second's when you carry it to
that context there.

A pinned window shows only on the display where you pinned it. A pad comes to the display where
you ask for it, or has separate windows on each: see
[pins and pads](contexts.md#pins-and-pads-on-several-displays).

## Unplugging a display

The windows of a display that goes move to the connected one you used last, each in the context it
was in. In each context the tiles arrive as one group at the end of the layout. Where that display
has no tiles, the whole layout arrives as it was, such as a strip with its columns, and the display
has its own layout rule again once those tiles have left, unless you changed the rule or its params
meanwhile. Floating windows keep their place and size relative to the screen.

When the display comes back, so does its layout, and the windows go home to their places in it:

- A window goes home even if you moved it within the other display's layout, floated it or tiled it.
  To make it belong to the other display, send it there with `carry-to-output` while both are
  connected, or send it to another context and back.
- It stays away if you sent it to another display or context, or detached it.
- One that you minimised meanwhile comes home minimised, and one that you opened comes home open.
  Fullscreen and maximised go the same way.
- A window you opened meanwhile stays where it is. If you opened it in an [embed](keys.md) that
  showed the missing display's layout, it is no longer in the embed, but in the other display's
  layout of that context.
- The keyboard goes back too, if it was there and you haven't focused another window since.

With no display connected nothing moves. When one returns, its own layout is in its place, and the
windows of any other still away join it as above.

orrery recognises a display by the description it gives of itself, such as its maker and model, on
whichever socket it is. One with no description is recognised by its socket, and so are two with
the same description: if both change sockets, their layouts can change places.

orrery remembers every display with a description that it has met, also one that had no windows when
it went. So two displays keep their own layouts in whatever order they go and come back, as when
they sleep or you dock a laptop. One with no description is forgotten once it is away and nothing is
on it, and starts empty when it returns.

A display that orrery has not met starts empty beside another. But if you first plug it in when none
is connected, as when you swap your only one, it takes over the layout, pads and hold of the display
you used last. The old display then has no layout of its own to come back to.

All this holds across a [restart](session.md#what-survives-a-restart) of orrery too, including for a
display that you plug in or unplug while it restarts.

## What orrery leaves to others

- **Resolution, position and scale.** orrery reads where the displays are and sets nothing. Use
  [`wlr-randr` or `kanshi`](session.md#keyboard-and-monitors). To orrery, a display that such a
  tool disables is unplugged. One whose power is off, as after Super+Ctrl+p, is still there.
- **Dragging a window to another display.** A drop there does nothing. Use the commands above.

## For scripts and bars

The [control socket](control-socket.md#the-cli) has the `outputs` query, an
[event](control-socket.md#the-events) of the same name, and `tree` and `plan` for
[a display you name](control-socket.md#tree-fields).

Before you go back to an orrery from before it had several displays, read
[what happens to the saved state](session.md#going-back-to-an-older-orrery).
