# Contexts

A *context* is a place for one task's windows. It has its own layout and
remembers its own focus. One context is current, and only its windows are on
screen. With [several displays](outputs.md) it has a layout on each, and all of them
show it, but for one you put on hold. If you've used workspaces, you know the shape. The
differences are that contexts are named for what you're doing rather than numbered, that there
are as many as you need, and that a window can be in several at once.

Contexts sit in a sequence, which Super+Page Down and Super+Page Up step
along. The sequence always ends in one blank context, so there's always
somewhere new to go: step into it, open something, and another blank one
appears behind it. A context with attributes is never blank, however empty it
looks. orrery also remembers the order you used them in, which is what Super+grave (back to the last one) relies on.

The keys are listed under [Contexts](keys.md#contexts) in the key reference.

To see a context's name for a moment whenever you switch to it, by any route, set
this in your init file:

```lisp
(setf orrery:*show-context-name* t)
```

A context without a name shows its position. The name appears in noctalia's on-screen
display or, without noctalia, in orrery's own message near the top of the display that
has the keyboard.
With the same setting, putting a display on [hold](outputs.md#holding-a-display) shows
`NAME held`, and ending the hold shows `NAME released`, NAME being the context held. That
takes the place of the context's name when the display switches context at the same time.

## Attributes and the blank context

A context can carry attributes: keys with a string or a list of strings as the
value, like a window's. They make the context occupied, so a trailing context given
attributes stays, and orrery appends a fresh blank one after it. Deleting its last
key lets the ordinary rules apply again: a context left blank stays while a display
shows it or it is last, and is collected otherwise. Closing a context explicitly (`close-context`) works whatever its
attributes. The pinned context and the pads, which are outside the sequence, keep
theirs. They are saved and restored with the context, and reported in the
[event stream](control-socket.md#the-event-stream). One of them, `project`, says which
[project](projects.md#projects-and-contexts) the context belongs to.

## Orphans

Detaching a window (Super+d) takes it out of the current context. If no other
context holds it, it's now an *orphan*: still running, but shown nowhere.
Closing a context does the same to any window that was only there.

Get orphans back with `attach-orphans` (Super+Ctrl+o), which brings all of
them into the current context, or with `pick-orphan` (`o` in shape-mode),
which lets you choose one in noctalia's picker.

## Hiding and showing tiers

Above the tiles, the screen has up to three more *tiers*: the current
context's floating windows (`floats`), the pinned windows, which stay in view
in every context (`pinned`), and the current pad (`pad`), a named group of windows
laid over the rest. Each can be hidden
and shown again. A hidden window stays where it is and keeps its place and
size, and a restart remembers what you hid. Each context remembers for itself
whether its floats are shown. The tiles can't be hidden.

| function | does |
|---|---|
| `(orrery:show-tier tier)` | show a tier: `:floats`, `:pinned` or `:pad` |
| `(orrery:hide-tier tier)` | hide it |
| `(orrery:toggle-show-tier tier)` | hide it, or show it when it's hidden |
| `(orrery:pin)` | pin the selection, as one float, and show the pins |
| `(orrery:unpin)` | move the selection from the pins into the current context, still floating |

The pins and the pads hold only floating windows. Tiles that you send there, with
`pin` or with [`send-to-pad`](#from-lisp), float first, and several become one
floating container. A floating container goes whole, in the place and size it
has. One window of it can leave by itself, but no other part of it can.

To open a window inside a pad or among the pins, focus a floating container there, or
use a split (`split-right`, say) on a floating window first: the next new window joins
it. From a floating window with no split, new windows open in the current context.

Super+F1, Super+F2 and Super+F3 toggle the floats, the pins and the pad, and
Super+Ctrl+l pins. The others have no key to begin with:

```lisp
(orrery:bind "Super+Ctrl+Shift+p" 'orrery:unpin)
```

Hiding the tier that has the keyboard gives the keyboard to the window you
last used among the rest. Where you have used none of a context's windows, its
layout picks one, a tile before a float, and never a pin, a pad's window or a
minimised one. `orrery tiers`, on the [control socket](control-socket.md), says
which tiers are shown.

### Pins and pads on several displays

Each [display](outputs.md) has its own pins and its own current pad. Hiding the floats or the
pins hides them on every display. Hiding the pad hides the one on the display with the
keyboard, and a shown pad dims only its own display.

A pad that your config defines *travels*: show it on another display and its windows come
along. That suits one application's window. Give `:travels nil` to keep separate windows on each
display, where showing the pad starts the command for each. A pad made without a definition,
by `send-to-pad` say, doesn't travel either.

```lisp
(orrery:define-pad "term" :command "foot --app-id pad-term" :app-id "pad-term"
                          :travels nil)
(orrery:bind "Super+F4" '(orrery:toggle-show-pad "term"))
```

A window sent to a pad that travels goes to the display where the pad is, and to any other pad on
the display with the keyboard.

### Commands that show a tier

A command that puts a window in view shows its tier too. `pin` shows the pins.
`toggle-floating`, `move-window`, `unpin` and the commands that carry the
selection to another context show the floats of the context it floats in.
`carry-to-pad` shows the pad.
`focus-window` and `raise-or-run` show the tier they find the window in, except
a pad, which `raise-or-run` shows only when told to, and `focus-window` only when
given that pad as its context. `send-to-pad` shows
nothing, nor does moving the selection to a context you aren't in.

To do the same and leave the tier hidden, bind the first half of the command:

| function | is |
|---|---|
| `(orrery:pin-window [window])` | `pin` for one window, by default the focused one, without showing the pins |
| `(orrery:toggle-selection-floating)` | `toggle-floating`, without showing the floats |
| `(orrery:transfer-window window destination source)` | `move-window`, without showing the floats; it takes contexts themselves, not names or positions |

```lisp
(orrery:bind "Super+v" 'orrery:toggle-selection-floating)
```

## From Lisp

Most context commands take no arguments and are bound to keys. These take
arguments, for use at the REPL or in a [binding](keys.md#binding-keys):

| function | does |
|---|---|
| `(orrery:switch-context context)` | switch to it; a name that no context has yet creates one |
| `(orrery:rename-context name [context])` | name it, or pass `nil` to remove the name |
| `(orrery:close-context [context])` | remove it; windows only it held become orphans |
| `(orrery:attach-window [window context])` | put a window in a context as well |
| `(orrery:detach-window [window context])` | take it out of a context |
| `(orrery:move-window [window destination source])` | move it from one context to another |
| `(orrery:move-to-context context)` | move the selection there: the run, else the outlined container, else the focused window. You stay where you are. A name that no context has yet creates one |
| `(orrery:carry-to-context context)` | the same, and you follow it there. A pad and the pins are refused |
| `(orrery:embed-context context [output])` | show that context here as one tile, with the layout it has on [that display](outputs.md#moving-between-displays), or on the one it was last used on |
| `(orrery:send-to-pad name)` | send the selection to the pad of that name, as one float. The pad is made if there isn't one, and it is neither shown nor hidden |
| `(orrery:carry-to-pad name)` | the same, then show the pad; you follow, with the keyboard on the same window |
| `(orrery:focus-window window [context])` | focus it, switching to the most recently used context that holds it if it isn't in the current one. An orphan is refused. Given a context, focus it there: a sequence context becomes current, and the pins or a pad are shown. Refused if that context doesn't hold it. A shown pin or pad that holds the window too still covers it, and takes the keyboard |
| `(orrery:raise-or-run app-id command [pads])` | focus the next window with that app id, ignoring case, or run the shell command if there isn't one. Windows in a hidden pad are passed over, unless `pads` is `:show`: then the pad is shown for its window, and hidden again when you cycle on to a window outside it on the pad's display. It stays open when that window is on another display |

A context argument can be the context itself, its name as a string, or its
position in the sequence, counting from 1. Left out, it's the current context,
and a window left out is the focused one (for `detach-window`, every window
selected). An argument that names no context gives a warning and changes
nothing.

```lisp
(orrery:call-in-wm (lambda () (orrery:switch-context "web")))  ; by name; made if new
(orrery:call-in-wm (lambda () (orrery:switch-context 2)))      ; by position
(orrery:call-in-wm #'orrery:last-context)                      ; back again

(orrery:bind "Super+semicolon"
             '(orrery:raise-or-run "kitty" "kitty"))
(orrery:bind "Super+Shift+semicolon"                           ; hidden pads too
             '(orrery:raise-or-run "kitty" "kitty" :show))
```

A new name goes to the blank context at the end of the sequence, which you
then enter.

The commands that go or send to another display are in
[several displays](outputs.md#moving-between-displays).

Each context can have its own new-window policy,
`orrery:context-new-window-policy`. When that's `nil`, the context uses
`orrery:*new-window-policy*` (see [layout](layout.md#where-new-windows-go)).

### Jumping to a window behind a hold

A display [on hold](outputs.md#holding-a-display) keeps its context, so the windows other contexts have on
it are out of sight. `orrery:*jump-behind-hold*` says what `focus-window`, `raise-or-run` and
the pickers do when asked for one of them:

| value | does |
|---|---|
| `:release` | end the hold, and go to the window there. The default |
| `:bring` | keep the hold, and move the window to a display that shows its context or can switch to it. Refused when every display is on hold, none of them on that context |
| `:refuse` | change nothing, and say which display is on hold |

```lisp
(setf orrery:*jump-behind-hold* :bring)
```

A window that some display shows is focused there, whatever the value.

To switch contexts from a picker or a script, see the
[control socket](control-socket.md).
