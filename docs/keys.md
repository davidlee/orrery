# Keys and bindings

These are the keys orrery ships with, and how to change them. They're my
defaults, not a recommendation: the keymap lives at the bottom of
`src/commands/keymaps.lisp` (in `/usr/share/orrery/src/` when orrery is installed), and
[rebinding](#binding-keys) is one line.

A few words used throughout:

- **arrow** means Left, Right, Up or Down.
- **The selection** is whatever a command will act on. Usually that's the
  focused window. If you've selected a container (it gets an outline), it's
  that container. If you've selected a *run*, several neighbouring siblings at
  once, it's the run, which moves and resizes as one thing.
- A **mode** is a temporary keymap that takes over from the root one until you
  leave it.

Everything in the root tables is pressed with Super held. The command names
are the same ones the [control socket](control-socket.md) uses.

## Root keys

### Focus and selection

| Super+ | command | does |
|---|---|---|
| arrow | `focus-left` … | focus the window on that side; with none there, go to the next display on that side |
| End / Home | `focus-next` / `focus-previous` | the next / previous window in its layer's order, wrapping; reaches a hidden tab |
| `.` / `,` | `focus-next-sibling` / `focus-previous-sibling` | step from the selected item to its next / previous sibling, wrapping; a container sibling is selected (outlined), with the focus on its most recent window |
| i | `select-parent` | select the container of the selection (or of the focused window); its outline shows it |
| Shift+i | `select-child` | select one level back down, towards the focused window |
| Tab | `switch-window` | hold Super: Tab steps back through the focus history, Shift+Tab forward, release commits. A tap toggles to the previous window |
| Shift+l, Alt+l | `focus-other-layer` | focus the most recent window of the other layer (tiles or floats) |

### Moving and arranging

| Super+ | command | does |
|---|---|---|
| Shift+arrow | `move-left` … | move the selection towards that side, past whatever is next to it. At the edge it goes beside the whole layout, which can take a master-stack apart; a [scrolling strip](layout.md#scrolling-strips) keeps it. With no place left on that side, it goes to the next display there. A float moves its box, and stays on its display |
| Shift+Alt+arrow, Ctrl+arrow | `join-left` … | put the selection together with what is next to it on that side: into a container, or stacked with a window. With nothing there it does what a move does |
| Shift+End / Shift+Home | `swap-next` / `swap-previous` | exchange the selection with its next / previous sibling; at the end of its container, it goes to the other end |
| Shift+Tab | `swap-last` | swap the focused window with the previous one |
| z / Shift+z | `promote` / `demote` | the selection to first / last place |
| w | `cycle-rule` | the rule of the selection's container, through `orrery:*rules*` |
| Shift+w | `cycle-root-rule` | the same, for the root container |
| t | `toggle-share` | turn the selection's container between side by side and stacked; from any other rule, side by side |
| Shift+s | `strip` | make the root a [scrolling strip](layout.md#scrolling-strips), whatever is selected |
| Shift+r | `cycle-column-width` | step a column of a [scrolling strip](layout.md#scrolling-strips) through preset widths |
| Shift+g | `toggle-gaps` | close this context's gaps, or open them again: see [style](configuration.md#gaps-and-title-bars-in-one-context) |
| Ctrl+b | `toggle-title-bars` | give this context's windows title bars, or take them away |
| l | `toggle-floating` | float what is selected, or tile it again. One window floats where its tile was, or where it last floated; a container or a run floats as one, its windows sharing a box |
| f | `toggle-fullscreen` | |
| m | `toggle-maximized` | |
| MouseLeft | `drag-under-pointer` | move a float, or place a tile where you drop it: see [pointer](pointer.md) |
| Shift+MouseLeft | `drag-under-pointer` | place a float where you drop it, or float a tile |
| Alt+MouseLeft | `drag-under-pointer` | swap with what you drop it on |
| MouseRight | `drag-resize` | resize the window under the pointer; during a drag, switch between placing and floating |

### Pins and tiers

See [hiding and showing tiers](contexts.md#hiding-and-showing-tiers).

| Super+ | command | does |
|---|---|---|
| Ctrl+l | `pin` | pin the selection, as one float, so that it stays in view in every context |
| F1 / F2 / F3 | `toggle-show-tier` with `:floats` / `:pinned` / `:pad` | hide that tier, or show it when it's hidden |

### Wheel

A touchpad's scroll counts as a wheel. This needs a river that offers
`river-axis-bindings-v1`, such as the fork that `flake.nix` builds and the Nix package
runs. On any other river these do nothing, and orrery [warns in the log](session.md#the-log)
at each start.

| Super+ | command | does |
|---|---|---|
| WheelUp / WheelDown | `previous-context` / `next-context` | switch context |
| Ctrl+WheelUp / Ctrl+WheelDown | `carry-to-previous-context` / `carry-to-next-context` | move the selection there and follow it |
| WheelLeft / WheelRight, or Shift+WheelUp / Shift+WheelDown | `focus-left` / `focus-right` | focus the window on that side |
| the same with Ctrl | `move-left` / `move-right` | move the selection towards that side |

After a step, scrolling is ignored for `orrery:*scroll-cooldown*` milliseconds
(150). A touchpad steps once per `orrery:*scroll-threshold*` of distance (30;
raise it if it steps too readily). River binds both directions at once, so if you
bind only `Super+WheelUp`, `Super+WheelDown` does nothing, but the window under
the pointer doesn't see it either.

A move takes the selection past its neighbour, a window or a whole container, and
out of its container at the end; it never goes into one. Push it past the edge of
the whole arrangement and it lands beside everything, as a new column or row. A run
stays together when it leaves its container.

A join goes into the container next to it. When it enters a row or a column from the
side, `orrery:*entry-policy*` decides where it lands: at the end (`:last`, the
default) or next to the most recently focused window there (`:after-recent`). In a
master-stack it becomes the master. Next to a window, a join stacks the two: one
above the other for left and right, side by side for up and down, with the joining
window second. In a [scrolling strip](layout.md#scrolling-strips) the two make a
column, by the strip's column rule. A join passes a minimised window, an embed, and,
along a tab bar, another tab that holds a single window.

### Minimising

See [layout](layout.md#minimised-windows) for what
a minimised window looks like, and for what the pointer does.

| Super+ | command | does |
|---|---|---|
| Shift+m | `minimise` | shrink what is selected to its bar: the focused window, the container, or each item of a run. The root can't be minimised |
| Alt+n | `minimise-tier` with `:others` | shrink every other window of the layer the keyboard is in: the tiles, the floats, the pins or the shown pad |
| Alt+Shift+n | `minimise-tier` with `:all` | the same, the focused window too |
| Alt+m | `restore-last` | open the minimised window you used last, of this context, the pins and the shown pad, and focus it; pressed again, the next one. Hidden pins stay hidden |
| Alt+Shift+m | `detach-minimised` | take every minimised window out of this context, as `detach-window` does; the pins and pads keep theirs, and no window closes |

`focus-window` opens the window it focuses. Moving the focus by direction, by order or
with the switcher passes minimised windows over.

A focus command run while the switcher or a `reach-left` … step is previewing a window,
from the [control socket](control-socket.md) say, drops the preview, then moves from the
window that had the focus before. It drops it even when there is nowhere to move to.

### Modes

| Super+ | mode | until |
|---|---|---|
| s | [split-mode](#split-mode-and-group-mode) | one key |
| g | [group-mode](#split-mode-and-group-mode) | one key |
| slash | [selection-mode](#selection-mode) (`start-span`) | space |
| r | [resize-mode](#resize-mode) | space |
| p | [shape-mode](#shape-mode) | space |
| o | [layout-rule-mode](#layout-rule-mode) | one key |
| a | [project-mode](#project-mode) | one key |
| Shift+comma | [shell-mode](#shell-mode) | one key |
| Shift+Escape | passthrough: every key reaches the window | Super+Shift+Escape |
| Shift+slash | root-keys-mode: shows every key bound at root, with noctalia's [key help](../contrib/noctalia/README.md#key-help) | any key, which does nothing else |

With that plugin, a mode shows its own keys while it's up, and passthrough shows a
[notice](../contrib/noctalia/README.md#key-help) for five seconds. Without it,
`orrery keymap` and `orrery keymap resize-mode` [list the same](control-socket.md#listing-keys).

Space, Escape and Ctrl+g leave any mode but passthrough (selection-mode's Escape and
Ctrl+g also shrink the run). In a mode entered by holding Super, such as the window
switcher, press them with Super still held. They are `orrery:*cancel-keys*`.

In selection-mode, resize-mode and shape-mode every root key the mode doesn't bind
works as it does at root, so you can change context or focus, or turn the volume
down, and carry on. A root key that enters another mode leaves this one.

### Contexts

Next and Prior are Page Down and Page Up. See [contexts](contexts.md).

| Super+ | command | does |
|---|---|---|
| Next / Prior | `next-context` / `previous-context` | switch to the next / previous context in the sequence |
| 1 to 9 | `switch-context` with the number | switch to the context at that place in the sequence |
| Shift+1 to Shift+9 | `move-to-context` with the number | move the selection to the context at that place in the sequence; you stay where you are |
| Shift+Next / Shift+Prior | `carry-to-next-context` / `carry-to-previous-context` | move the selection there and follow it |
| Ctrl+Shift+Next / Ctrl+Shift+Prior | `move-to-next-context` / `move-to-previous-context` | move the selection there; you stay where you are |
| Alt+Next / Alt+Prior | `attach-to-next-context` / `attach-to-previous-context` | attach every window selected to that context as well |
| Ctrl+Next / Ctrl+Prior | `swap-context-next` / `swap-context-previous` | move this context one place later / earlier in the sequence; the trailing blank context stays last |
| grave | `last-context` | back to the last context you were in |
| Ctrl+r | `prompt-rename-context` | type a new name for this context in noctalia's launcher |
| d | `detach-window` | every window selected leaves this context (and is in no context, unless another one holds it) |
| c | `copy-windows` | copy every window selected, to paste into another context |
| Shift+c | `cut-windows` | the same, and take them out of this context, as `detach-window` does. To put them beside another window: focus it, split-mode (Super+s) and an arrow, then paste |
| Alt+v | `pick-embed-panel` | choose a named context in [orrery's noctalia picker](../contrib/noctalia/README.md) and show it here as one tile, an embed. Its windows stay in their own context, and an edit made in either shows in both. Closing that context removes it |
| (none) | `embed-context` | the same, for the context you name, of its cell on the output you name, if any |
| (none) | `paste-embed` | the same, for the copied context: select its root (`select-parent`) and copy first |
| v | `paste-windows` | attach the copied windows to this context as well, or, with the focus in an embed, to the context it shows, and focus the first; with the focus on a floating window they float beside it; with the keyboard on a pad or a pin they join its floating container or split window, else go to this context; with nothing copied, choose a window in [orrery's noctalia picker](../contrib/noctalia/README.md) (`pick-window-panel`) |
| Ctrl+o | `attach-orphans` | attach every window in no context to this one |
| Ctrl+Shift+q | `close-context` | remove this context; the windows only it held stay open, in no context |

### Outputs

An output is a display. `next` goes round the connected ones, left to right and then top
to bottom.

| Super+ | command | does |
|---|---|---|
| u | `focus-output` with `:next` | take the keyboard to the next display; with one display, nothing |
| Shift+u | `carry-to-output` with `:next` | move the selection there and follow it |
| Ctrl+Shift+u | `move-to-output` with `:next` | move the selection there; you stay where you are |
| Ctrl+u | `toggle-hold` | keep this context on this display while the others switch; again, to let the display follow |

The first three take any output: `:next`, `:previous`, `:left`, `:right`, `:up`, `:down` or a
connector name such as `"DP-2"`, and on the [control socket](control-socket.md) the same
as text.

A display on hold is passed by when you switch context, and the keyboard goes to one that
isn't; with every display on hold, a switch is refused. Let go, a display shows what the
others show. A jump to a window that a hold keeps out of sight also ends the hold, unless
you [choose otherwise](contexts.md#jumping-to-a-window-behind-a-hold).

### Session

| Super+ | command | does |
|---|---|---|
| Return | `spawn-terminal` | a terminal, foot unless you [choose another](projects.md#applications), in the directory of the context's [project](projects.md) if it has one |
| q | `close-window` | every window selected; nothing with the root selected |
| x | `pick-command` | choose a command in noctalia's picker |
| j | `pick-context-panel` | choose a context in [orrery's noctalia picker](../contrib/noctalia/README.md) and switch to it |
| Shift+j | `pick-send-panel` | choose a context or a pad in the same picker and send the selection there; Shift+Enter carries it and you follow |
| Shift+t | `pick-tree-panel` | show this context's tree in the same picker: choose a window to focus it, or press Delete to detach it |
| Alt+space | `toggle-launcher` | show or hide noctalia's launcher |
| b | `toggle-bar` | hide or show noctalia's bar; hidden, it gives up its reserved space |
| Ctrl+Shift+l | `lock-session` | [lock the screen](#locking), with noctalia or swaylock |
| Ctrl+p | `toggle-display-power` | turn every screen off, or on again, with wlopm. No other key or the pointer turns them on |
| Ctrl+Shift+F12 | `quit` | restart orrery: the windows stay and a new one restores them |

Without Super: the media and brightness keys, by noctalia; Print (`screenshot-area`), with
grim and slurp, and Ctrl+Print (`screenshot`), with grim; and Ctrl+Alt+Delete
(`open-session-panel`), noctalia's session panel.

`focus-last` and `exit-session` have no key. `quit` ends orrery alone, and the
[session](session.md#restarting-and-logging-out) starts it again with the saved state; if
your bindings go wrong, run `orrery quit` from a terminal. `exit-session` ends the whole
Wayland session, so if you bind it, put it somewhere you won't hit by accident.

#### Missing programs

A key of orrery's whose program isn't on orrery's `PATH` runs nothing, and says so on
screen for four seconds:

```
screenshot-area needs slurp, which is not on PATH
```

Install the program and press the key again; orrery needn't restart. While noctalia runs,
the message is one of its notifications.

#### Locking

`lock-session` needs noctalia or swaylock on orrery's `PATH`. It asks noctalia first. If
river hasn't said within two seconds that the screen is locked, or noctalia fails, it
starts swaylock, with your own swaylock configuration. A second press while it tries does
nothing.

| message | means |
|---|---|
| Screen still unlocked. Start Noctalia or install swaylock. | noctalia is missing, or didn't lock, and there is no swaylock |
| Lock unconfirmed | swaylock was started too, and river still hasn't said within two more seconds that the screen is locked. Take it as unlocked |

## Modes

### split-mode and group-mode

Both take one arrow and then exit. Space backs out.

| key | command | does |
|---|---|---|
| arrow, in split-mode | `split-left` … | the next new window goes on that side of the focused one; a floating window, in a pad or pinned too, shares its box with it. A strip marks that side until then; the same split again cancels it |
| arrow, in group-mode | `group-left` … | group the selection with its neighbour on that side; a neighbour that is folded, tabbed or in an overlay brings its whole container |

### selection-mode

Starts a run from the selected item; grow it, then group it or act on it.

| key | does |
|---|---|
| arrow, with or without Super | moves the run's far end one sibling on (Right, Down) or back (Left, Up): `span-forward`, `span-backward` |
| h v m o t a | groups the run into a new container, one letter per rule (`share-h`, `share-v`, `master-stack`, `overlay`, `tabbed`, `accordion`), selects it and leaves; with one container selected, sets its rule |
| Super+i, at root too | raises the selection to the container holding the run |
| Super+Shift+i, at root too | lowers it, shrinking a run to its anchor |
| Super+l, at root too | floats the run as one and leaves: `toggle-floating` |
| space | leaves, keeping the run |
| Escape, Ctrl+g | leaves, shrinking the run to its anchor |

### layout-rule-mode

One key sets the rule of the selection's container, or groups a selected run under
that rule, with `apply-rule`. `s` alone ignores the selection and acts on the root.
Space backs out.

| key | rule |
|---|---|
| h v m o t a | as in [selection-mode](#selection-mode) |
| s | `run-h`, a [scrolling strip](layout.md#scrolling-strips), on the root, with `strip` |

### project-mode

One key acts on the current context's [project](projects.md), then the mode exits.
Space backs out. Every key works with Super still held too.

| key | command | does |
|---|---|---|
| s | `setup-project-context` | choose a project and switch to the context named after it, made if there is none |
| p | `visit-project` | choose a project, then one of its contexts or a name for a new one |
| f | `find-project-file` | find a file of the project, and choose what to do with it |
| e | `open-project-editor` | the editor, in the project's directory |
| t | `spawn-terminal` | a terminal there, as Super+Return at root |
| Shift+f | `open-project-files` | the file manager there |
| a | `associate-project` | choose a project for this context |
| c | `clear-project` | take the project from this context |
| i | `inspect-project` | say which project this context has |
| Shift+p | `edit-projects` | open the project declarations in the editor |
| r | `reload-project-registry` | load the declarations again |

### shell-mode

One key drives noctalia or the session, then the mode exits. Space backs out. A key
works with Super still held too, but `m` and `p` then need Ctrl as well.

| key | command | does |
|---|---|---|
| o | `toggle-control-center` | show or hide the control centre |
| u | `toggle-notifications` | show or hide the notifications |
| Shift+u | `toggle-dnd` | turn do-not-disturb on or off |
| c | `toggle-clipboard` | show or hide the clipboard history |
| comma | `toggle-settings` | show or hide noctalia's settings |
| y | `toggle-wallpaper` | show or hide the wallpaper panel |
| b | `toggle-bar` | as at root |
| m | `reset-mic-volume` | set the microphone volume to 100% |
| l | `lock-session` | as Super+Ctrl+Shift+l at root |
| p | `toggle-display-power` | as at root |

### resize-mode

| key | command | does |
|---|---|---|
| arrow | `grow-left` … | grows the selection's edge on that side |
| Shift+arrow | `shrink-left` … | shrinks it |

Space leaves. Each step is `orrery:*resize-step*` (default 1/20) of the
container whose edge moves, or of the screen area for a column of a
[scrolling strip](layout.md#scrolling-strips). Root keys still work, so you can
focus and move with Super+arrow and Super+Shift+arrow and resize several things in
one visit.

### shape-mode

Rearranges the children of the selection's container. Space leaves.

| key | command | does |
|---|---|---|
| arrow, with or without Super | `rotate-next` (Right, Down), `rotate-previous` (Left, Up) | rotates the container's children |
| m | `mirror` | the children in reverse order, or, for a master-stack, its columns swapped with the master kept |
| `.` / `,` | `adjust-left-max` | widens / narrows the nearest master-stack's master by one column-step |
| e | `equalise` | every child's weight 1 |
| u | `unwrap` | dissolves the selected containers; their children take their place |
| o | `pick-orphan` | leave the mode, choose a window in no context in noctalia's picker and attach it to this one |

Other root keys work as at root, such as Super+i to select the parent. The rest do
nothing.

## Binding keys

Bind keys at the REPL to try them, and in your
[init file](session.md#the-init-file) to keep them. You can give several keys at
once. A binding's target is one of:

- the name of a command or a mode;
- a call, which is a command's name and its arguments;
- a function.

```lisp
(orrery:bind "Super+F8" 'orrery:spawn-terminal)
(orrery:bind "Super+y" '(orrery:spawn "foot"))
(orrery:unbind "Super+y")
(orrery:bind '("Super+q" "Super+Shift+q") 'orrery:close-window)
(orrery:unbind '("Super+Home" "Super+End"))
```

`orrery:define-shell-commands` names shell lines as commands, each
`(name command-line docstring)`:

```lisp
(orrery:define-shell-commands
  (start-firefox "firefox" "Start a browser, firefox."))
(orrery:bind "Super+Shift+Return" 'start-firefox)
```

Such a line runs as it stands, on your `PATH`, with no check for
[missing programs](#missing-programs). If its program is missing, you see nothing.

A call's arguments are taken as written, not evaluated. To compute one, bind a
`lambda`.

orrery warns when you bind a name that isn't defined, or a command with the wrong
number of arguments. It binds the key anyway, so an init file can bind a command
it defines later.

Some commands have no key by default, such as `unpin`.

To bind inside a mode, pass `:keymap` with the mode's name (`split-mode`,
`group-mode`, `resize-mode`, `shape-mode`, `selection-mode`, `layout-rule-mode`,
`project-mode` or `shell-mode`). You'll often
still be holding Super from the key that entered the mode, so bind the
`Super+` form too if you want both to work.

```lisp
(orrery:bind "x" 'orrery:mirror :keymap 'orrery:shape-mode)
```

You can define modes of your own:

```lisp
(orrery:defkeymap (my-mode :exit :sticky)
  ("Right" "Super+Right" orrery:focus-next)
  ("Left" "Super+Left" orrery:focus-previous)
  ("1" (orrery:switch-context 1)))
(orrery:bind "Super+n" 'my-mode)
```

With `:through t`, a key the mode doesn't bind does whatever it does at root now:

```lisp
(orrery:defkeymap (my-mode :exit :sticky :through t)
  ...)
```

A string between the rows is a heading for the rows after it, and `bind` takes one
as `:heading`. A key you rebind keeps its heading unless you give another:

```lisp
(orrery:defkeymap (my-mode :exit :sticky)
  "Focus"
  ("Right" orrery:focus-next)
  "Context"
  ("1" (orrery:switch-context 1)))
(orrery:bind "Super+F8" 'orrery:spawn-terminal :heading "Shell")
```

Headings change nothing about what a key does. `orrery keymap` lists the binds
under them: see [the CLI](control-socket.md#listing-keys).

`:documentation` describes the mode, in a line that the key help shows above its
keys:

```lisp
(orrery:defkeymap (my-mode :exit :sticky :documentation "Step through windows.")
  ...)
```

To bind several keys in a keymap that exists, give `bind-keys` the same rows.
It keeps everything else the keymap binds:

```lisp
(orrery:bind-keys orrery:*root-keymap*
  "Shell"
  ("Super+F8" orrery:spawn-terminal)
  "Context"
  ("Super+F7" (orrery:switch-context 7)))
```

Rows under a heading the keymap already has join it. A row you delete from a
`bind-keys` form stays bound when you load the form again, until you `unbind`
its key or restart orrery.

Targets in `defkeymap` and `bind-keys` need no quote. A `(lambda () ...)` or `#'name` is
evaluated; so is any other form that starts with a macro or special operator.

A key that doesn't parse is an error at the REPL, where you typed it, and
changes nothing. Note that reloading orrery re-evaluates its `defkeymap`
forms, which resets `orrery:*root-keymap*` to the defaults and drops anything
you bound by hand. Bindings in the init file are the ones that last.

## Commands from Lisp

Commands have to run on the window manager's own thread. A key binding does
that for you; from the REPL, wrap the call in `call-in-wm`:

```lisp
(orrery:call-in-wm #'orrery:close-window)
```

The directional commands (`focus-left`, `move-up` and so on) are thin
wrappers over one function per family that takes a side: `:left`, `:right`,
`:top` or `:bottom`. Use these in bindings and at the REPL:

| function | does |
|---|---|
| `(orrery:focus side)` | focus the window on that side |
| `(orrery:move side)` | move the selection towards that side |
| `(orrery:join side)` | put the selection together with what is next to it on that side |
| `(orrery:split side)` | hint where the next new window goes. The next adopted window takes the hint, and it applies only if the hinted window still has the primary seat's focus then |
| `(orrery:group side [rule])` | group the selection with the neighbour on that side; `rule` defaults to `share-h` for `:left`/`:right`, `share-v` for `:top`/`:bottom` |
| `(orrery:group-span rule)` | group the selection's run under that rule, or set one container's rule (selection-mode's rule keys) |
| `(orrery:apply-rule rule)` | the same for a run; for anything less, set the rule of the container the selection stands for (layout-rule-mode's keys) |

```lisp
(orrery:call-in-wm (lambda () (orrery:group :right 'orrery:overlay)))
```
