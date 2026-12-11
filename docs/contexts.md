# Contexts

A *context* is a place for one task's windows. It has its own layout and
remembers its own focus. One context is current, and only its windows are on
screen. If you've used workspaces, you know the shape. The differences are
that contexts are named for what you're doing rather than numbered, that there
are as many as you need, and that a window can be in several at once.

Contexts sit in a sequence, which Super+Page Down and Super+Page Up step
along. The sequence always ends in one blank context, so there's always
somewhere new to go: step into it, open something, and another blank one
appears behind it. orrery also remembers the order you used them in, which is
what Super+grave (back to the last one) relies on.

The keys are listed under [Contexts](keys.md#contexts) in the key reference.

## Orphans

Detaching a window (Super+d) takes it out of the current context. If no other
context holds it, it's now an *orphan*: still running, but shown nowhere.
Closing a context does the same to any window that was only there.

Get orphans back with `attach-orphans` (Super+Ctrl+o), which brings all of
them into the current context, or with `pick-orphan` (`o` in shape-mode),
which lets you choose one in noctalia's picker.

## From Lisp

Most context commands take no arguments and are bound to keys. These take
arguments, for use at the REPL or in a lambda binding:

| function | does |
|---|---|
| `(orrery:switch-context context)` | switch to it; a name that no context has yet creates one |
| `(orrery:rename-context name [context])` | name it, or pass `nil` to remove the name |
| `(orrery:close-context [context])` | remove it; windows only it held become orphans |
| `(orrery:attach-window [window context])` | put a window in a context as well |
| `(orrery:detach-window [window context])` | take it out of a context |
| `(orrery:move-window [window destination source])` | move it from one context to another |
| `(orrery:focus-window window)` | focus it, switching to the most recently used context that holds it if it isn't in the current one. An orphan is refused |
| `(orrery:raise-or-run app-id command)` | focus the next window with that app id, wherever it is, or run the shell command if there isn't one |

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
             (lambda () (orrery:raise-or-run "kitty" "kitty")))
```

A new name goes to the blank context at the end of the sequence, which you
then enter.

Each context can have its own new-window policy,
`orrery:context-new-window-policy`. When that's `nil`, the context uses
`orrery:*new-window-policy*` (see [layout](layout.md#where-new-windows-go)).

To switch contexts from a picker or a script, see the
[control socket](control-socket.md).
