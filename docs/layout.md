# Layout rules

Windows live in a tree. The leaves are windows; everything else is a
*container*, and each container has a *rule* that says how its children share
its space. Nest containers with different rules and you get whatever layout
you like: a master-stack whose stack is tabbed, two columns where one is an
accordion, and so on.

## The built-in rules

| rule | arranges its children |
|---|---|
| `share-h`, `share-v` | side by side, or one above the other, sized by weight |
| `master-stack` | a master area and a stack beside it; the `:ratio` param (default 1/2) sets the split |
| `overlay` | all at full size, with only the active one shown: monocle |
| `tabbed` | as `overlay`, under a tab bar |
| `accordion` | one child open, the others folded to strips |
| `run-h` | in a strip of fixed-width columns that scrolls to follow the focus. Root only, and very alpha |

Super+w cycles the selection's container through `orrery:*rules*`, and
Super+Shift+w does the same for the root. `*rules*` is an ordinary list:
reorder it, drop what you don't use, add your own. Its first entry is the rule
a new context starts with. `run-h` isn't in it by default.

To set a rule directly:

```lisp
(orrery:call-in-wm (lambda () (orrery:set-rule 'orrery:tabbed)))
```

That sets the rule of the focused window's container, or of the root when
nothing is focused.

### Tabs

A tabbed container's bar is `:bar-height` pixels high. That's the container's
own `:bar-height` param if it has one, and the [style](configuration.md)'s
otherwise. A tab shows the window's title, or its app id if it has no title.
Every child gets the same size, so switching tabs never resizes anything.

## Where new windows go

`orrery:*new-window-policy*` places a new window `:after-focused` (the
default), `:first` or `:last` in its container. A context can override it
(see [contexts](contexts.md)).

For a one-off, use split-mode (Super+s, then an arrow): the next new window
opens on that side of the focused one. The hint is dropped if focus has moved
elsewhere by the time the window appears.

## Writing a rule

A rule is a function, and the tree refers to it by name. So you can write one
at the REPL, and redefine it while windows are using it.

It takes the container's children, its params, the rectangle to fill and the
active child, and returns one placement per child, in order. This one stacks
its children vertically by weight, as `share-v` does:

```lisp
(defun my-rule (children params rect active)
  (declare (ignore params active))
  (let ((weights (mapcar #'orrery:child-weight children)))
    (loop for (y . height) in (orrery:split-weighted (orrery:rect-y rect)
                                                     (orrery:rect-height rect)
                                                     weights)
          collect (orrery:placement
                   (orrery:rect (orrery:rect-x rect) y
                                (orrery:rect-width rect) height)))))

(orrery:call-in-wm (lambda () (orrery:set-rule 'my-rule)))
```

Edit the `defun`, evaluate it, then call `(orrery:refresh)` to lay out again
with the new definition.

A rule is a pure function, with no compositor involved, which makes it easy to
test. It can work in exact fractions; orrery rounds to pixels afterwards.

## Changing the tree from Lisp

Change the tree only through `orrery:edit-tree` and the commands, and run them
with `call-in-wm`. `container-children`, `container-params` and `cell-plan`
return the lists orrery itself is using: read them, but don't modify them.

`presented-cell` and `current-seat` only make sense on the WM thread. Called
from another thread while orrery is running, they signal an error telling you
to use `call-in-wm`.
