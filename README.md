# ORRERY

A contextual, task-oriented, hierarchical tiling window manager written in Common Lisp, for the
[river](https://codeberg.org/river/river) compositor. You can modify Orrery live in a REPL;
you can terminate it to force a cold restart, which rehydrate states and continue with everything
just as it was, with the most recent code running.

Orrery is lovingly vibe-engineered with [Doctrine](https://github.com/davidlee/doctrine).
All agents were hand-reared, and the code has been at least smelled by a human.

## Requirements

River (0.5+) handles compositing and input. SBCL builds the lisp image which
decides policy through the `river-window-management-v1` protocol. NixOS is assumed
but not necessary.

## Status

The basics are quite solid, and it's designed for flexibility, extensibility and live prototyping - it's well modelled, with a lot of room to grow.

Currently my daily driver, with a long list of planned improvements. YMMV.

Currently supported:

- interactive REPL
- cli & JSON IPC
- style & keybinding config; dynamic extension
- i3 / sway style tiling
- toggle windows between float / tile
- layout rules (nesting):
  - vertical & horizontal split
  - tabbed
  - monocle
  - master-stack (with 1 stack, or centered)
  - accordion
  - scrolling (very alpha)
- navigation (keeb / mouse):
  - focus
  - movement
  - group, split, wrap neighbour
  - selection (parent/child traversal; a run of siblings, extended and grouped)
  - resize
- zoom (toggle maximise; fullscreen)
- MRU fast application / context switching
- 'raise or run'
- fuzzy find & attach windows to multiple contexts
- detach windows
- reattach all "orphans"
- command picker
- session restore

integrations:

- bar support (noctalia tested; others might work)
- noctalia for:
  - notifications
  - themes
  - wallpaper
  - idle lock / greeter
  - media keys / OSD
- external launchers (vicinae)
- screensharing, etc works for me (tm)
- emacs (via SLYNK/SLIME)
- terminal (cli, JSON API)

## Methods

Work and decisions are tracked with doctrine:

```sh
doctrine backlog list     # what's left
doctrine adr list         # architectural decisions
doctrine knowledge list   # decisions, evidence, open questions
```

## Development

Tools come from `flake.nix`: SBCL with its Lisp libraries, river and foot.

```sh
just test         # unit tests, no compositor
just integration  # headless river + real foot windows
just lint         # full recompile; any warning in orrery's files fails
just nested       # a nested river on the desktop; prints its WAYLAND_DISPLAY
```

### Live session (SLY)

Run `just nested`, then in a SLY REPL started from this directory:

```lisp
(asdf:load-system "orrery")
(orrery:start :display "wayland-1")   ; the name `just nested` printed
(orrery:spawn "foot")
(orrery:spawn "foot")

;; Default keys (Super+...):
;; "The selection" below is the run, else the outlined container, else the
;; focused window. A run moves and resizes as one item.
;;   arrow            focus the window on that side (focus-left ...)
;;   Shift+arrow      move the selection towards that side (move-left ...);
;;                    with no place on that side across the root's axis, it
;;                    goes beside the whole arrangement on that side: a
;;                    new root holds the old root and the selection. A run
;;                    that leaves its container stays together, in a
;;                    container of the same rule
;;   s, then arrow    split-mode: the next new window goes on that side of the
;;                    focused one (split-left ...); one key, then it exits
;;   g, then arrow    group-mode: group the selection with its neighbour on
;;                    that side (group-left ...); a neighbour that is folded,
;;                    tabbed or in an overlay brings its whole container;
;;                    one key, then it exits
;;   slash            start-span: selection-mode, until space. The run
;;                    is at first the selected item alone; in the mode
;;                      arrow        with or without Super, moves its far end
;;                                   one sibling on (Right, Down) or back
;;                                   (Left, Up): span-forward, span-backward
;;                      h v m o t a  groups the run into a new container, one
;;                                   letter per rule (share-h, share-v,
;;                                   master-stack, overlay, tabbed,
;;                                   accordion), selects it and leaves; with
;;                                   one container selected, sets its rule
;;                      Super+i      raises the selection to the container
;;                                   holding the run; Super+Shift+i lowers it,
;;                                   shrinking a run to its anchor
;;                      space        leaves keeping the run; Escape or Ctrl+g
;;                                   leaves shrinking it to its anchor
;;   r                resize-mode, until space: arrow (no Super) grows the
;;                    selection's edge (grow-left ...), Shift+arrow
;;                    shrinks it (shrink-left ...), each by
;;                    orrery:*resize-step* of the container whose edge moves;
;;                    Super+arrow and Super+Shift+arrow still focus and move
;;   o                shape-mode, until space: arrow, with or without Super,
;;                    rotates the children of the selection's container, the
;;                    one holding the run if there is one
;;                    (rotate-next: Right, Down; rotate-previous: Left, Up);
;;                    in the mode, without Super
;;                      m            mirror: the children in reverse order,
;;                                   or, for a master-stack, its columns
;;                                   swapped with the master kept
;;                      . / ,        the master of the nearest master-stack
;;                                   one column-step right / left
;;                                   (adjust-left-max)
;;                      e            equalise: every child's weight 1
;;                      u            unwrap: the selected containers' children
;;                                   take their place
;;                      o            pick-orphan: leave the mode, choose a
;;                                   window in no context in noctalia's
;;                                   picker and attach it to this one
;;                    and with Super, as at root
;;                      i / Shift+i  select-parent / select-child
;;                      . / ,        focus-next-sibling / focus-previous-sibling
;;                    other keys do nothing
;;   b                toggle-bar: hide or show noctalia's bar; hidden, it
;;                    gives up its reserved space
;;   Next / Prior     (Page Down / Page Up) next-context / previous-context:
;;                    switch to the next / previous context in the sequence
;;   Shift+Next / Shift+Prior  carry-to-next-context / carry-to-previous-context:
;;                    move the selection to the next / previous context and
;;                    follow it there
;;   Ctrl+Shift+Next / Ctrl+Shift+Prior  move-to-next-context /
;;                    move-to-previous-context: move the selection to the
;;                    next / previous context; the user stays where they are
;;   Ctrl+Next / Ctrl+Prior  swap-context-next / swap-context-previous:
;;                    move this context one place later / earlier in the
;;                    sequence; the trailing blank context stays last
;;   Alt+Next / Alt+Prior  attach-to-next-context /
;;                    attach-to-previous-context: attach every window selected
;;                    to the next / previous context as well
;;   Ctrl+r           prompt-rename-context: type a new name for this context
;;                    in noctalia's launcher
;;   grave            last-context: back to the last context the user was in
;;   d                detach-window: every window selected leaves this context
;;                    (and is in no context, unless another one holds it)
;;   Ctrl+o           attach-orphans: attach every window in no context to
;;                    this one
;;   Ctrl+Shift+q     close-context: remove this context; the windows only it
;;                    held stay open, in no context
;;   w                cycle-rule: the rule of the selection's container, through
;;                    orrery:*rules*
;;   Shift+w          cycle-root-rule: the same, for the root container
;;   v                toggle-floating: float every window selected, lifted in
;;                    place from its tile, or tile it again
;;   Shift+v, Alt+v   focus-other-layer: focus the most recent window of the
;;                    other layer (tiles or floats)
;;   f                toggle-fullscreen
;;   m                toggle-maximized
;;   x                pick-command: choose a command in noctalia's picker
;;   i                select-parent: select the container of the selection
;;                    (or of the focused window); its outline shows it
;;   Shift+i          select-child: select one level back down, towards
;;                    the focused window
;;   Return           spawn-terminal (foot)
;;   Tab              switch-window: hold Super, Tab steps back through the
;;                    focus history, Shift+Tab forward, release commits (a tap
;;                    toggles to the previous window)
;;   Shift+Tab        swap-last: swap the focused window with the previous one
;;   MouseLeft        drag-under-pointer: drag a floating window, or a tiled
;;                    one onto the window to swap with
;;   MouseRight       drag-resize: resize the window under the pointer
;;   Escape           passthrough: every key reaches the window until
;;                    Super+Escape
;;   End / Home       focus-next / focus-previous: the next / previous window
;;                    in its layer's order, wrapping (reaches a hidden tab)
;;   Shift+End / Shift+Home  swap-next / swap-previous: exchange the selection
;;                    with its next / previous sibling; at the end of its
;;                    container, it goes to the other end
;;   . / ,            (Super+period / Super+comma) focus-next-sibling /
;;                    focus-previous-sibling: step from the selected item to
;;                    its next / previous sibling, wrapping; a container
;;                    sibling is selected (outlined), with the focus on its
;;                    most recent window
;;   (focus-last and exit-session stay commands, unbound: exit-session ends the
;;    whole Wayland session, so bind it behind a confirming chord if at all)
;;   Shift+q          close-window: every window selected; nothing with the
;;                    root selected
;;   z                promote: the selection to first place
;;   Shift+z          demote: the selection to last place
;;   Alt+l            lock-session
;;   Ctrl+p           toggle-display-power
;; and without Super, the media and brightness keys, Print (screenshot-area)
;; and Ctrl+Print (screenshot).
;; "arrow" is Left, Right, Up or Down. Commands run on the WM thread: bind
;; them to a key, or from the REPL call
;; (orrery:call-in-wm #'orrery:close-window).
;;
;; Each directional family has a function taking a side (:left, :right, :top,
;; :bottom), for the REPL or a lambda binding:
;;   (orrery:focus side)        focus the window on that side
;;   (orrery:move side)         move the selection towards that side
;;   (orrery:split side)        hint where the next new window goes; the next
;;     adopted window takes it, and it applies only if the hinted window still
;;     has the primary seat's focus then
;;   (orrery:group side [rule]) group the selection with the neighbour on that side; rule
;;     defaults to share-h for :left/:right, share-v for :top/:bottom
;; and for selection-mode's rule keys:
;;   (orrery:group-span rule)   group the selection's run under that rule, or set one container's
(orrery:call-in-wm (lambda () (orrery:group :right 'orrery:overlay)))
;; orrery:*entry-policy* sets where a move lands a window in a container it
;; enters across the axis: :after-recent (default) or :last.
;; Bind your own at the REPL; a target is a function name or a function.
(orrery:bind "Super+y" (lambda () (orrery:spawn "foot")))
(orrery:unbind "Super+y")
(orrery:bind "Super+t" 'orrery:spawn-terminal)
;; Several keys, one target, at the REPL too: a key or a list of them.
(orrery:bind '("Super+q" "Super+Shift+q") 'orrery:close-window)
(orrery:unbind '("Super+Home" "Super+End"))
;; A mode's keys: :keymap names one of split-mode, group-mode, resize-mode,
;; shape-mode or selection-mode. Super may still be held from the prefix: bind both forms.
(orrery:bind "x" 'orrery:mirror :keymap 'orrery:shape-mode)
;; A mode of your own; a target may have several keys.
(orrery:defkeymap (my-mode :exit :sticky)
  ("space" orrery:leave-keymap)
  ("Right" "Super+Right" orrery:focus-next)
  ("Left" "Super+Left" orrery:focus-previous))
(orrery:bind "Super+a" 'my-mode)

;; A rule is a function named by a symbol:
;; (children params rect active) -> one placement per child, in order.
;; Here the children share the height by weight, as share-v does.
;; Any later DEFUN of the symbol applies on refresh.
(defun my-rule (children params rect active)
  (declare (ignore params active))
  (let ((weights (mapcar #'orrery:child-weight children)))
    (loop for (y . height) in (orrery:split-weighted (orrery:rect-y rect)
                                                     (orrery:rect-height rect)
                                                     weights)
          collect (orrery:placement
                   (orrery:rect (orrery:rect-x rect) y
                                (orrery:rect-width rect) height)))))
;; Set the rule of the focused window's container (the root if none is focused).
(orrery:call-in-wm (lambda () (orrery:set-rule 'my-rule)))
(orrery:refresh)

(orrery:call-in-wm (lambda () (orrery:wm-windows orrery:*wm*)))  ; inspect state
;; call-in-wm signals orrery:not-running when orrery is not running, and
;; orrery:no-answer when the WM thread does not take the call in time.
(handler-case (orrery:call-in-wm (lambda () (orrery:wm-windows orrery:*wm*)))
  ((or orrery:not-running orrery:no-answer) (condition)
    (format t "~A~%" condition)))
(orrery:stop)
```

Reload code with `(asdf:load-system "orrery")`; never reload a protocol
system, whose bindings the running WM holds proxies for. A reload
re-evaluates `defkeymap`, so `orrery:*root-keymap*` returns to the
default keys and keys bound at the REPL are dropped.

Once, after the layer split: start a fresh Lisp image. An image that loaded
the old single `orrery` package holds symbols such as `orrery::start` that
conflict with the layer packages' symbols of the same names.

Once, after SL-004: start a fresh Lisp image again. SL-004 changes the layouts
of the structs `rule-traits` and `cell`, which a running image cannot be
reloaded across.

Once, after SL-005: start a fresh Lisp image again. SL-005 changes the layouts
of the structs `rule-traits`, `window` and the cell's plan, which a running
image cannot be reloaded across.

Once, after SL-008: start a fresh Lisp image again. SL-008 changes the layouts
of the structs `seat` and `style`, which a running image cannot be reloaded
across.

### As the session window manager

Start river with orrery as its init command, using an SBCL that has orrery's
Lisp libraries (the flake's):

```sh
river -c 'while true; do /path/to/orrery/scripts/session; sleep 1; done'
```

The loop matters. If orrery exits, river keeps running with no window
manager, so no key works. The loop starts a new orrery, which takes over the
open windows and restores their arrangement (contexts, trees and focus) from
the state file, rather than losing it. So `(orrery:stop)` from the REPL
restarts orrery in a fresh image, which is what a struct layout change needs.

To attach Emacs, set `ORRERY_SLYNK_PORT` in river's environment, say to
4008. orrery then starts slynk on localhost at that port before anything
else, so you can attach even when what follows hangs. It loads slynk from
SLY's own copy, `$XDG_DATA_HOME/sly/slynk/slynk.asd`, so the versions match:
link that path to SLY's package directory. Then run `M-x sly-connect` to
`localhost`, port 4008. If slynk fails to start, orrery reports it in river's
log and runs on without it.

After it starts, orrery loads `~/.config/orrery/init.lisp` (under
`$XDG_CONFIG_HOME`), if it exists. Set the style and keymaps there. orrery
is already loaded: don't load it again there, since reloading it in a
running session can stall river. If the init file fails, orrery reports the
error in river's log and runs on without the rest of it.

Until the init file has returned, orrery holds the restore: no window is
adopted. If a saved state applies, it replaces any WM state changed before the
release, whether by the init file or by a control-socket command. Those
commands are acknowledged and then discarded. The release comes just after the
init file returns, so the init file must return: one that waits forever means
no window is ever adopted. Changes made after the release stand.

orrery saves the arrangement to
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`. If orrery cannot read that
file, or the restore fails, it starts fresh and, at its next save, renames the
file to `.bad` beside it. If a restore succeeds but misbehaves, start fresh by
hand: delete the state file and restart orrery. A bare `(orrery:start)` from
the REPL neither restores nor saves.

The WM thread never waits in the debugger: river would stall until it
returned, and so would the Emacs you would debug from. An error in a bound
command or in work sent with `call-in-wm` reaches only that command or its
caller: the first is written to river's log as a warning, the second is
signalled again at the REPL. Anything else that would reach the debugger on
the WM thread, such as a stack overflow in a command, is recorded, written to
river's log, and its event skipped. An error outside any event, such as
river disappearing, ends orrery instead, and the loop starts a fresh one.
Read the skipped errors from the REPL:

```lisp
(orrery:recent-errors)   ; oldest first
(orrery:skipped-error-backtrace (car (last (orrery:recent-errors))))
```

Errors in other threads, such as the REPL's, open the debugger as usual,
SLY's once Emacs is connected. slynk installs its debugger for every thread
when Emacs connects; the WM thread keeps its own.

### Configuration

The style is one immutable value, `orrery:*style*`: gaps, padding, rings
around windows, tab bar height and colours, and the font. It starts as a
default style, a matter of taste that may change; read it with the `style-*`
readers. Change it with `set-style`, which takes the slots to replace as
keywords and leaves the rest as they are:

```lisp
(orrery:set-style :inner-gap 12 :padding '(6 6 6 6))
(orrery:set-style
 :rings (list (orrery:make-ring :width 1 :focused "#928374" :unfocused "#3c3836")
              (orrery:make-ring :width 2 :focused #xd79921ff :unfocused "#28282880")))
```

`set-style` checks its values at the REPL before it posts anything, so a bad
value is an error there and changes nothing. While orrery runs, the change
shows at once. Before `start` it is only stored, so an init file can call it.
A plain `(setf orrery:*style* ...)` takes effect at the next manage sequence;
the value must be a style made by `make-style` or `set-style`.

| slot | meaning |
|---|---|
| `:inner-gap` | pixels between neighbouring border boxes |
| `:nested-gap` | the same, between the children of a nested container; `nil` (the default) for `:inner-gap` |
| `:padding` | `(top right bottom left)`, in pixels; a side may be negative |
| `:rings` | a list of `make-ring` values, innermost first |
| `:inner-border` | a ring, or a `make-ring` plist, drawn inside the box a window shares with its bar; `nil` for none |
| `:outer-border` | the same, drawn just outside that box, inside the rings |
| `:container-border` | the width of a line inside the edge of each nested container, in the inner border's colours; `t` for 1, `nil` for none |
| `:bar-height` | pixels; the height of a tab bar |
| `:bar-border` | the colour of a bar's outline; transparent for the inner border's unfocused colour |
| `:tab-focused` | `(fill text)` colours of the active tab in the container holding the focus |
| `:tab-active` | the same, for the active tab in any other container |
| `:tab-inactive` | the same, for every other tab |
| `:selection-width` | pixels; the width of the selection outline, 0 for none |
| `:selection-colour` | the selection outline's colour |
| `:font-family`, `:font-size` | the label font, as fontconfig knows it, and its size in pixels |

A **border box** is a window's tile less its share of the inner gap: the
outside of its outermost reserved ring. Neighbouring border boxes are exactly
`:inner-gap` apart, except that there is no gap between a bar and what lies below
it, or between an accordion's strips and its open child. With no gap, neighbours share one
border. Padding insets the whole area, and adds to the gap share at the edge; a negative padding cancels it.

`(orrery:make-ring :width w :focused c :unfocused c :reserved-p flag)` is one
band of a window's border, drawn in the window's four ring strips (one per
edge). The colour is the
focused one while the window has focus. A reserved ring (the default) takes
`:width` pixels from the window, so the client is sized smaller. An unreserved
ring is drawn outside the border box, over the gap, and takes nothing. In
`:rings`, every reserved ring must come before every unreserved one, or
`set-style` signals an error.

A colour is given in one of three forms:

| form | example | alpha |
|---|---|---|
| integer `#xRRGGBBAA` | `#xd79921ff` | as given |
| string `"#rrggbb"` | `"#d79921"` | `ff` (opaque) |
| string `"#rrggbbaa"` | `"#d7992180"` | as given |

Alpha 0 is transparent. Hex digits may be in either case. Any other value is
an error.

A focus ring is a ring that is not reserved, with a transparent unfocused
colour:

```lisp
(orrery:set-style
 :rings (append (orrery:style-rings orrery:*style*)
                (list (orrery:make-ring :width 3 :reserved-p nil
                                        :focused "#fb4934" :unfocused "#00000000"))))
```

A style and a ring copy the lists and strings they are given, and never
change; readers return the stored values, which you must not modify.

orrery asks every client to draw no decorations (`use_ssd`, server-side
decoration). A client that supports only client-side decorations keeps its
title bar, with rings around it.

If drawing a chrome item (a ring strip or a tab bar) fails, orrery logs a
warning naming the item and carries on. The item stays absent until the next
manage sequence creates it again; a fault that persists warns every time.

### Tabbed

`tabbed` places its children as `overlay` does, one shown at a time, and
reserves a tab bar at the top of the container's rect. The bar is
`:bar-height` pixels high: the container's `:bar-height` param, or the style's
bar height when the param is unset. Each tab is labelled with the window's
title, else its app id, else nothing. All children have one size, so switching
tabs resizes nothing. `*rules*` now includes `tabbed`, so `cycle-rule` reaches
it. To set it by hand:

```lisp
(orrery:call-in-wm (lambda () (orrery:set-rule 'orrery:tabbed)))
```

### Contexts

A *context* is a named place for one task's windows: its own layout tree, its
own focus per seat. Exactly one is current, and only its windows are shown.
The WM's contexts are ordered twice: by use, most recent first, and by
position in the sequence, along which the adjacent commands step. The
sequence always ends in a blank context to step into; while that blank one is
current there is nowhere further to step.

```lisp
;; a string no context has names the trailing context, then enters it
(orrery:call-in-wm (lambda () (orrery:switch-context "web")))
(orrery:call-in-wm #'orrery:last-context)                 ; back again
(orrery:call-in-wm (lambda () (orrery:switch-context 2))) ; by position
```

A context argument is a context, its name (a string) or a positive integer,
its 1-based position in the sequence; one that names no context warns and
changes nothing. The functions with arguments, for the REPL or a lambda
binding:

| function | does |
|---|---|
| `(orrery:switch-context designator)` | switch to it; a name no context has creates a context |
| `(orrery:rename-context name [context])` | name it, or remove the name with nil; default the current one |
| `(orrery:close-context [context])` | remove it; the windows only it held stay open, in no context |
| `(orrery:attach-window [window context])` | put a window in a context as well; defaults the focused window and the current context |
| `(orrery:detach-window [window context])` | take it out of a context; defaults every window selected and the current context |
| `(orrery:move-window [window destination source])` | move it from one context to another; the window defaults to the focused one and the two contexts to the current one |
| `(orrery:focus-window window)` | focus it: in the current context if it is there, else in the most recently used context that holds it, which becomes current; a window in no context is refused |
| `(orrery:raise-or-run app-id command)` | focus the window with that app id after the focused one, in a stable order and wrapping, as `focus-window` does; start the shell command when no context holds one. Bind it with a lambda: `(bind "Super+semicolon" (lambda () (orrery:raise-or-run "kitty" "kitty")))` |

The commands of no arguments, most bound above: `previous-context`,
`next-context`, `move-to-previous-context`, `move-to-next-context`,
`carry-to-previous-context`, `carry-to-next-context`,
`attach-to-previous-context`, `attach-to-next-context`, `last-context`,
`attach-orphans`, and `detach-window` and `close-context` on the selection
and the current context. `swap-context-previous` and
`swap-context-next` reorder the sequence, moving the current context one
place; `prompt-rename-context` renames it from noctalia's launcher.

An *orphan* is a window in no context. It stays open but is not shown;
`attach-orphans` brings them all back into the current context, and
`pick-orphan` (`o` in shape-mode) brings back one, chosen in noctalia's picker
over the `orphans` query (below). A context's
new-window policy is `orrery:context-new-window-policy`, which falls back to
`orrery:*new-window-policy*` when it is nil.

### Control socket and the orrery CLI

orrery listens on a local socket. Any program that can connect to it can run
orrery's commands and read its queries: one request per connection, one reply,
then the connection closes.

**Path.** The socket is `ORRERY_SOCKET` when that is set, else
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`. Its mode is 0600, and its
directory must be yours and mode 0700. The path must be absolute, hold only
letters, digits and `/ . _ - + @`, and be at most 107 characters. If orrery
cannot start the socket, it says why in river's log and runs without one; the
commands and queries still work from the REPL.

**The wire.** One JSON object on one line, each way.

| request key | type | meaning |
|---|---|---|
| `cmd` | string | the name of a command or query, e.g. `"switch-context"` |
| `args` | array of strings or integers | positional arguments, default none |
| `lines` | boolean | for a query: reply with picker lines, one per item |

The reply is `ok`, an array of items for a query, plus `warnings` when a
command warned after doing its work; or `err` with a `message` for a person.

```
{"cmd":"switch-context","args":["@k3x9abc"]}   a request
{"ok":null}                                       a command that ran
{"ok":null,"warnings":["the window is now in no context."]}
{"ok":["web\t1\t@k3x9abc"]}                       a query, "lines":true
{"err":"refused","message":"\"zz\" names no context of this WM."}
```

`err` is one of these; the message promises nothing.

| name | meaning |
|---|---|
| `too-long` | the line exceeds the limit |
| `malformed` | not JSON, or not a request |
| `unknown-command` | no entry has that name |
| `bad-arguments` | wrong count, or an argument its type cannot parse |
| `refused` | a designator named nothing, or the command refused |
| `failed` | the command signalled an error, or left by a non-local exit |
| `no-answer` | the WM thread did not start the call within 5 s |
| `not-running` | no WM is running |
| `internal` | a fault in the server itself |

The `commands` query lists what the socket offers: `orrery commands`.

**The client.** `bin/orrery` is that client: `sh` over `jq` and `socat`. It
knows no command, query or type; it sends what you type.

```sh
orrery NAME [ARG…]         query: one line per item; command: prints nothing
orrery --json NAME [ARG…]  the value of "ok", as JSON
orrery NAME [ARG…] -       the final "-" is replaced by one line from stdin
```

| exit | when |
|---|---|
| 0 | `ok`; each warning on stderr, one per line |
| 1 | `err`: its name and message on stderr, e.g. `refused: "zz" names no context of this WM.` |
| 1 | `-` given and stdin is at end of input: a cancelled picker sends nothing |
| 2 | no socket, or no reply within the wait |

`ORRERY_TIMEOUT` is that wait: 10 s by default, one to four digits with an
optional point and up to three more (`10`, `2.5`), greater than zero and at
most 3600. Anything else exits 2 before connecting.

The installed form is `orrery-cli` (flake package `nix build .#orrery-cli`, or
put `orrery-cli` from this flake in your profile). It is the same script with
`jq`, `socat` and `coreutils` wrapped in, since a picker the compositor starts
does not have the dev shell's `PATH`. Picker pipelines, the last three for
windows:

```sh
orrery contexts | noctalia dmenu | orrery switch-context -
orrery windows  | noctalia dmenu | orrery attach-window -
orrery windows  | noctalia dmenu | orrery focus-window -
orrery orphans  | noctalia dmenu | orrery attach-window -
```

`orphans` serves the same items and lines as `windows`, for orphans only.

A picker line is tab-separated with its designator last (`title`, `app-id`,
`@id`; `name`, `position`, `@id`), and a context or window argument reads only
the text after the last tab, so the whole chosen line can be passed back.
noctalia shows the first field as the title and, outside its compact mode, the
rest beneath it. A picker that shows whole lines can pick its own display
columns.

Those pickers run in the session, so tell them the socket path from
`~/.config/river/init`, before orrery starts:

```sh
export ORRERY_SOCKET="$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock"
systemctl --user import-environment ORRERY_SOCKET
```

**Adding a command.** `defcommand` and `defquery` are exported from `orrery`,
as is `refuse`. Each publishes the definition in the command table, so the
socket can reach it from then on; a plain `defun` over a command's name changes
what key bindings call, not what the socket calls.

Two of orrery's own, from `src/commands/commands.lisp` and
`src/commands/queries.lisp` (package `orrery.commands`):

```lisp
(defcommand move-window (&optional (window window (focused-window))
                                   (destination context (current-context))
                                   (source context (current-context)))
  "Move WINDOW from the context SOURCE to the context DESTINATION: by default
the focused window, moved within the current context."
  …)

(defquery contexts ()
  "Every context of the WM, in sequence order, with its 1-based position, its
name (null when it has none), whether it is current, and the ids of the windows
in its cell."
  (:fields (id :id) (position :integer) (name :string) (current :boolean)
           (windows :ids))
  (:line name position id)              ; a picker line, designator last
  (loop for context in (context-sequence *wm*)
        for position from 1
        collect (context-item context position)))
```

A parameter is `(name type)`; after `&optional` it is `(name type default)`,
and no other lambda-list keyword is accepted. The types are `context`, `window`
and `string`; `define-parameter-type` adds more, with `:parse` in the socket
thread and `:resolve` in the WM thread.

The author contract is check, then change: a command does every check that
could make it refuse before it changes any state, and calls `refuse` only
before its first change, so a refused request has changed nothing. A `warn`
after a change becomes a warning on an `ok` reply.

## Design

Source is split into six layers (ADR-003), one package each. A package uses
only itself and the layers below it; `just lint` fails on an upward
reference. The `orrery` package is a facade over them: the REPL API, with no
code of its own.

```
 orrery            facade: the REPL API
   │
 orrery.commands   L5  commands and the default keymap
 orrery.session    L4  WM thread, runtime API, keymap editing
 orrery.river      L3  protocol events → WM state
 orrery.wm         L2  WM state, seats, manage and render steps
 orrery.model      L1  pure data: geometry, rules, layout tree, keys, keymaps, styles, chrome
 orrery.foreign    L0  libxkbcommon, cairo, shared memory
```

```
 REPL thread (SLY)                     WM thread ("orrery")
 ─────────────────                     ─────────────────────────────────
 (defun my-rule ...)                   loop: wl_display_dispatch
 (orrery:refresh) / call-in-wm           manage_start → run mailbox,
   ├─ mailbox ← closure                    reap closed, adopt new,
   └─ manage_dirty + flush ──river──►      lay out, focus → manage_finish
                                         render_start → node positions
                                           → render_finish
 key press ──river──► pressed on a binding object → manage sequence
                        → the key's command runs on the WM thread
```

- river only accepts window-management changes inside a *manage sequence*:
  between its `manage_start` event and orrery's `manage_finish` request.
  So nothing outside the WM thread touches WM state. Other threads post a
  closure to the mailbox and send `manage_dirty`. libwayland lets any thread
  send requests. river answers with `manage_start`, which wakes the WM thread.
- `call-in-wm` waits for its closure and returns the closure's values. An
  error in the closure is signalled again in the caller, so REPL mistakes
  stay in the REPL.
- Keys are parsed in the caller, so a bad key is an error at the REPL.
  Each manage step reconciles every seat's binding objects with its keymap.
  A press runs the command on the WM thread, acting on that seat.
- A failing event handler offers a `skip-event` restart, and
  `manage_finish`/`render_finish` are always sent. A bug pauses the WM in
  the debugger instead of killing it or stalling river.
- Each cell (ADR-005) holds a layout tree. A container has a rule (a symbol),
  a plist of params, and weighted children, each a window or a container. A
  rule is a pure function `(children params rect active) → placements`, one
  per child, in exact rationals; the plan step evaluates the tree into
  integer rects. Rules are unit-tested without a compositor. Built-in rules:
  `share-h`, `share-v` (children by weight), `master-stack` (param `:ratio`,
  default 1/2), `overlay` (all children full size, only the active one
  shown) and `tabbed` (as `overlay`, under a tab bar that is the container's
  reserve: space the rule takes from the container's rect before it places the
  children). Because the tree names a rule by symbol, redefining the function
  and calling `(refresh)` re-lays out live.
- The tree, its rects and the plan are values. `container` copies the lists
  it is given; `container-children`, `container-params` and `cell-plan`
  return the stored lists, shared with the cell: read them, never modify
  them. Change the tree only through `edit-tree`.
- `*rules*` lists the rules `cycle-rule` steps through (the first is a new
  cell's root rule). A rule is the symbol; the layout is what its function
  supplies. `*new-window-policy*` is `:after-focused`
  (default), `:first` or `:last`; a hint from a `split-*` command overrides
  it for the next new window while the hinted window has the primary seat's
  focus; `*resize-step*` (default 1/20) is the share of the container whose
  edge moves (the focused window's, or the ancestor the edge climbs to) that
  a grow or shrink command moves an edge by.
  `set-rule` and `edit-tree` change the tree from the REPL; run them with
  `call-in-wm`. Called on another thread while the WM runs, `presented-cell`
  and `current-seat` signal an error that names `call-in-wm`.

| File | Role |
|---|---|
| `src/packages.lisp` | one package per layer, plus the `orrery` facade |
| `src/foreign/xkb.lisp` | libxkbcommon keysym lookups |
| `src/foreign/cairo.lisp` | cairo bindings, for painting chrome |
| `src/foreign/shm.lisp` | shared-memory pool bindings, for chrome buffers |
| `src/model/lists.lisp` | list helpers: `neighbour`, `swap-members`, `same-members-p`, `params-with` |
| `src/model/geometry.lisp` | `rect` (exact rationals), `has-area-p`, `split-weighted`, `align`, `sendable-rect-p` |
| `src/model/rule.lisp` | `placement`, `rule-traits` (axis, transparency, edge-move and direction handlers), `rule-axis`, `axis-step` |
| `src/model/tree.lisp` | `container`, `child`, tree queries and edits, `tree-group`, `side-rule`, `policy-position`, `normalise` |
| `src/model/selection.lisp` | the seat selection: a level above the focus and a run of siblings from its anchor, kept with the tree and focus history it was made in; `raise-selection`, `lower-selection`, `shrunk-selection`, `extended-selection`, `selected-items`, `selected-unit`, `edit-run`, `group-selection`, `edit-through-selection`, `selection-in-tree`, `outlined-container` |
| `src/model/builtin-rules.lisp` | built-in rules `share-h`, `share-v`, `master-stack`, `overlay`, `tabbed` (with `tab-reserve`), and their traits |
| `src/model/style.lisp` | `ring`, `style`, `make-ring`, `make-style`, `style-with`, colours |
| `src/model/chrome.lisp` | desired chrome (ring strips, tab bars, the selection outline) from a plan and a style; reconciling it with the live chrome |
| `src/model/resize.lisp` | edge moves: `tree-move-edge`, climbing to the nearest ancestor with that edge, and the `:move-edge` handlers |
| `src/model/plan.lisp` | evaluates a tree into a plan; arrange and render operations |
| `src/model/direction.lisp` | the default and master-stack direction handlers, `entry-predecessor`, `tree-move`, `move-selection` |
| `src/model/mailbox.lisp` | the only state shared between threads |
| `src/model/keys.lisp` | `parse-key` and the key type |
| `src/model/keymap.lisp` | immutable keymaps |
| `src/model/focus-history.lisp` | per-seat most-recently-used focus lists |
| `src/model/reconcile.lisp` | `binding-operations`: what to create and destroy |
| `src/wm/cell.lisp` | the cell (layout tree and plan), the insertion hint, `replan`, `edit-tree`, `*rules*`, `*style*`, `*new-window-policy*` |
| `src/wm/paint.lisp` | paints a chrome item's picture with cairo; no Wayland |
| `src/wm/chrome.lisp` | applies chrome operations; owns the buffers and the live chrome |
| `src/wm/context.lisp` | the contexts, `current-context`, `presented-cell` and `showing-cell`, and the moves between contexts |
| `src/wm/wm.lisp` | WM state, `*wm*`, `fresh-plan`; the manage and render steps |
| `src/wm/seat.lisp` | seats, focus, `*root-keymap*` |
| `src/wm/bindings.lisp` | reconciles binding objects; runs presses |
| `src/river/river.lisp` | thin adapters from protocol events to `wm/` |
| `src/session/session.lisp` | connect, the WM thread, `start`/`stop`/`refresh`/`call-in-wm`/`spawn` |
| `src/session/keymaps.lisp` | `bind`, `unbind`, `defkeymap` |
| `src/commands/commands.lisp` | `spawn-terminal`, `close-window`, `focus`/`move`/`split`/`group` and their `-left`/`-right`/`-up`/`-down` commands, `focus-last`/`-next`/`-previous`, `focus-other-layer`, `swap-*`, `promote`, `demote`, `rotate-*`, `mirror`, `equalise`, `focus-next-sibling`/`-previous-sibling`, `cycle-rule`, `cycle-root-rule`, `select-parent`, `select-child`, `set-rule`, `set-style`, `move-edge`, `grow-*`/`shrink-*`, the context commands (`switch-context`, `last-context`, `attach-orphans`, ...), `*entry-policy*`, the default keymap and its modes |
| `vendor/` | cl-wayland-client and its build helper, patched (see `vendor/README.md`) |

<!-- BEGIN:readme-index -->
### Product Specifications

- [PRD-001 — orrery: a live-editable tiling window manager for river](.doctrine/spec/product/001/spec-001.md) — `draft`
- [PRD-002 — orrery glossary: defined terms](.doctrine/spec/product/002/spec-002.md) — `draft`
- [PRD-003 — Extending and integrating orrery](.doctrine/spec/product/003/spec-003.md) — `draft`

### Technical Specifications

- [SPEC-001 — orrery WM process](.doctrine/spec/tech/001/spec-001.md) — `draft`
- [SPEC-002 — Arrangement engine](.doctrine/spec/tech/002/spec-002.md) — `draft`

### Request for Comments

- [RFC-001 — Entities, occurrences and projections: orrery as the spatial side of work](.doctrine/rfc/001/rfc-001.md) — `open`
- [RFC-002 — Navigation and manipulation ergonomics: the selection as a subject, the four axes, and what lands when](.doctrine/rfc/002/rfc-002.md) — `open`
- [RFC-003 — decouple context from presentation](.doctrine/rfc/003/rfc-003.md) — `open`
- [RFC-004 — Learning from XMonad: what is settled, what is missing, and what to interrogate](.doctrine/rfc/004/rfc-004.md) — `open`

### Architecture Decision Records

- [ADR-001 — Common Lisp (SBCL) as a river window-management client](.doctrine/adr/001/adr-001.md) — `accepted`
- [ADR-002 — WM thread owns all state; other threads reach it via mailbox and manage_dirty](.doctrine/adr/002/adr-002.md) — `accepted`
- [ADR-003 — Layered source: pure decisions below, thin protocol appliers above](.doctrine/adr/003/adr-003.md) — `accepted`
- [ADR-004 — Layout state is a stored tree of containers with rules; geometry is derived into a published plan](.doctrine/adr/004/adr-004.md) — `accepted`
- [ADR-005 — Contexts × outputs: one layout tree per cell, windows attached to many cells](.doctrine/adr/005/adr-005.md) — `accepted`
