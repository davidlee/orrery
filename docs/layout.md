# Layout rules

Windows live in a tree. The leaves are windows; everything else is a
*container*, and each container has a *rule* that says how its children share
its space. Nest containers with different rules and you get whatever layout
you like: a master-stack whose stack is tabbed, two columns where one is an
accordion, and so on.

Each [context](contexts.md) has a tree of its own, and with [several displays](outputs.md)
one for each display. Commands change the one on the display with the keyboard.

## The built-in rules

| rule | arranges its children |
|---|---|
| `share-h`, `share-v` | side by side, or one above the other, sized by weight |
| `master-stack` | a master area and a stack beside it, or, with more than two windows in the stack, on both sides of it; the `:ratio` [param](#params-and-their-defaults) sets the split |
| `grid` | in equal cells, row by row, as near square as the count allows; a short last row stretches to the full width. The `:columns` [param](#params-and-their-defaults) fixes the number of columns |
| `overlay` | all at full size, with only the active one shown: monocle |
| `tabbed` | as `overlay`, under a tab bar |
| `accordion` | one child open, the others folded to strips |
| `run-h` | in a strip of columns, each with a width of its own, that [scrolls](#scrolling-strips) to follow the focus. Root only, and very alpha |

Super+w cycles the selection's container through `orrery:*rules*`, and
Super+Shift+w does the same for the root. `*rules*` is an ordinary list:
reorder it, drop what you don't use, add your own. It says only what the two
keys step through. `run-h` and `grid` aren't in it by default, and no key is bound to
`grid`.

A new context starts with `orrery:*default-rule*`, `master-stack` unless you set
another, whether or not `*rules*` lists it; the order of `*rules*` doesn't
choose it:

```lisp
(setf orrery:*default-rule* 'orrery:run-h)
```

A default set in your init file reaches the first context and the pinned one too,
unless the file changed that context's root itself. Contexts that come back after a
[restart](session.md#what-survives-a-restart) keep the rules they had. A later
change affects only the contexts made after it.

A container restored after a [restart](session.md#what-survives-a-restart) whose
saved rule no longer exists takes the default rule too. Below a context's root,
floating containers included, a root-only default isn't allowed, so such a
container takes the share along its axis instead: `share-h` for `run-h`.

To set a rule directly:

```lisp
(orrery:call-in-wm (lambda () (orrery:set-rule 'orrery:tabbed)))
```

That sets the rule of the focused window's container, or of the root when
nothing is focused.

**Preset shares.** `cycle-share` steps the selection's share of its `share-h` or
`share-v` container to the next value in `orrery:*share-presets*`, and from the
last back to the first. A share that isn't in the list goes to the first. Only
the selection's weight changes, so its siblings keep their proportions to each
other. Minimised siblings don't count: a share is of the space the open children
divide. A selected run counts as one item. In other rules, and for an item with
no open sibling, the command does nothing. No key is bound to it by default.

The list is `(1/3 1/2 2/3)` unless you set another; `nil` turns the command off:

```lisp
(setf orrery:*share-presets* '(1/4 1/2 3/4))
```

The numbers must all differ, and each is a fraction above 0 and below 1: write
`1/2`, not `0.5`. If the list breaks these rules, the command changes nothing
and says so.

### Tabs

A tabbed container's bar is `:bar-height` pixels high. That's the container's
own `:bar-height` param if it has one, and the [style](configuration.md)'s
otherwise. A tab shows the window's title, or its app id if it has no title.
Every child gets the same size, so switching tabs never resizes anything.

### Minimised windows

A minimised window, or container, keeps its place in the tree and shrinks to a bar.
What it leaves free goes to its siblings. Its client isn't closed or resized, and it
never has the focus. What you get depends on the rule of the container it is in:

| rule | a minimised child is |
|---|---|
| `share-h` | a narrow column, with its bar on end: the title reads from bottom to top |
| `share-v` | a row as high as a bar |
| `master-stack` | a row as high as a bar in a side column. The master is the first child that isn't minimised. A side column with only bars isn't laid out: they join the other one, or stand under the master |
| `grid` | a narrow column in its row, with its bar on end. A row with only bars is as high as a bar, with the bars side by side. No window changes row |
| `overlay` | hidden, with no bar |
| `tabbed` | still a tab |
| `accordion` | one of the folded strips, never the open child |
| `run-h` | a narrow column, with its bar on end |
| a rule of your own | a bar at the top of the slot the rule gave it |

A floating window is *shaded*: only its title bar stays, where it was.

A bar is as thick as `:bar-height`, the container's own param or the
[style](configuration.md)'s. However many there are, they leave some room for each
open child. With every child minimised the bars lie at the start of the space and
the rest is empty.

Four commands minimise and restore: see [keys](keys.md#minimising).
With the pointer, double-click a title to minimise, and click a minimised bar to open
it: see [pointer](pointer.md#clicks-on-bars).

A client can ask to be minimised, with its own button for one. orrery minimises it in
the context or pad that shows it, and ignores the request when none does. Moved to
another context, a window is open there.

### Accordions

When another child of an accordion opens, the open one folds up to its strip while the
new one unfolds. The windows are not resized on the way: each shows as much of itself as
there is room for. Two params of the accordion say how, `:duration` (0 turns the fold off)
and `:easing`, each with a [default](#params-and-their-defaults) you can change. They take
the values that [a strip's](#scrolling-strips) do, and any other value makes the accordion
jump, with a warning.

An accordion also jumps when one of its children is a container, when a child is added or
removed, and when the accordion itself is moved or resized.

### Scrolling strips

Under `run-h` each child of the root is a column, whether it holds one window
or a whole container. Columns are as high as the screen area and stand side by
side, as far past its right edge as they need to. The strip scrolls to keep the
focused window in view.

A column can have a width of its own, a fraction of the screen area's width. A
column without one follows the root's `:width` [param](#params-and-their-defaults). So
changing `:width` changes only the columns you haven't sized. This gives every
such column a third of the screen:

```lisp
(orrery:call-in-wm
 (lambda ()
   (orrery:set-rule 'orrery:run-h :root)
   (orrery:edit-tree (orrery:presented-cell)
                     (lambda (tree)
                       (orrery:tree-set-param tree :root :width 1/3)))))
```

No column is shown wider than twice the screen area. Widths are separate from the
weights the share rules use: switch the root to another rule and back, and the
columns have their widths again. They also survive a
[restart](session.md#what-survives-a-restart). No command gives a sized column
back to `:width`. Floating its only window and tiling it again does, as a window
that enters the strip has no width.

**The column rule.** A window put above or below a column of the strip, or joined
with a window there, makes a new column of the two. Its rule is the column rule:
`share-v`, unless you choose another. It is a [default](#params-and-their-defaults)
of `run-h`, so set it for every strip in your init file:

```lisp
(setf (orrery:rule-default 'orrery:run-h :column-rule) 'orrery:tabbed)
```

One strip can have its own, the root's `:column-rule` param, which wins over the
default and survives a restart. `tree-clear-param` removes it, so that the strip
follows the default again. A `nil` stored there is not a way back: it gives
`share-v`.

```lisp
(orrery:call-in-wm
 (lambda ()
   (orrery:edit-tree (orrery:presented-cell)
                     (lambda (tree)
                       (orrery:tree-set-param tree :root
                                              :column-rule 'orrery:tabbed)))))
```

A change affects only the columns made after it. The column rule decides for
whatever arrives on a split up or down (a new window, a paste, windows sent from
another context), for a drop on the top or bottom edge of a column, for a
window that leaves an embed up or down, and for a window
[joined](keys.md#moving-and-arranging) with the one beside it. It does not apply
inside a column, to the `group` commands, or to a drop on a title or tab bar, which
still makes a `tabbed`. A strip can't stand inside a strip, so `run-h` here means
`share-v`.

**Sliding.** When the strip scrolls, it slides to its new place. Two params of
the root say how, each with a [default](#params-and-their-defaults) you can change:

| param | values |
|---|---|
| `:duration` | milliseconds, 0 or more; 0 turns the slide off |
| `:easing` | `:cubic-out`, which slows down towards the end; `:cubic-in-out` or `:expo-in-out`, which also start slowly; or `:linear` |

```lisp
(orrery:call-in-wm
 (lambda ()
   (orrery:edit-tree (orrery:presented-cell)
                     (lambda (tree)
                       (orrery:tree-set-param tree :root :duration 120)))))
```

A change applies from the next scroll, to that context's strip alone, and survives
a restart. With any other value the strip jumps, and orrery warns at each such
scroll. Moving the focus during a slide starts the next one from where the strip is.

You can drag a float while the strip slides. A tile can't be dragged until the
strip is at rest: the press focuses the tile and no more. The strip also jumps, and
doesn't slide, when a drag of a tile scrolls it, when you switch to another context,
and while a window is fullscreen or a tile is maximised.

**Resizing.** The grow and shrink commands (Super+r, then an arrow) move an edge
of the selected column by `orrery:*resize-step*` of the screen area's width, not
of the strip's length. A press never makes a column narrower than 1/20 of the
screen area, or wider than twice it:

- the right edge changes this column alone, and the columns after it move along;
- the left edge trades width with the column before it, so the two together stay
  as wide as they were. The first column's left edge doesn't move;
- the top and bottom edges don't move. Inside a column, the edges between its
  windows move as they do anywhere else.

With a run of columns selected, the right edge is the last column's and the left
edge is the first column's. A pointer drag (Super+MouseRight, then drag) moves
the same edges: a column's right third changes that column alone, its left third
trades width with the column before it, and the first column's left third does
nothing. Where a column holds a split, a corner drag moves the split's divider
and the column together.

**Presets.** `cycle-column-width` steps the focused window's column to the next
width in a list, and from the last back to the first. A column whose width isn't
in the list goes to the first. Its key is Super+Shift+r.

The list is `orrery:*column-width-presets*`, `(1/5 1/4 1/3 1/2 2/3)` unless you
set another in your init file:

```lisp
(setf orrery:*column-width-presets* '(1/3 1/2 2/3))
```

To give one context's strip a list of its own, set the root's `:widths` param
while the root's rule is `run-h`:

```lisp
(orrery:call-in-wm
 (lambda ()
   (orrery:edit-tree (orrery:presented-cell)
                     (lambda (tree)
                       (orrery:tree-set-param tree :root :widths '(1/4 1/2))))))
```

Set either to `nil` to turn presets off: `*column-width-presets*` for every strip
without `:widths`, or `:widths` for that strip alone.

The numbers in a list must all differ. Each is a fraction or an integer, above 0
and at most 2: write `1/2`, not `0.5`. If a list breaks these rules, the command
refuses, says so, and changes nothing.

### Params and their defaults

A rule's params, such as `:ratio` and `:width`, say how it lays out. A container
stores the ones set on it, and takes the rule's *default* for any other:

| rule | defaults, as shipped |
|---|---|
| `master-stack` | `:ratio` 1/2; `:left-max` `:auto`, how many children sit left of the master: a number, `:all`, or `:auto`, one once there are more than two beside the master, so that it is centred, and none before |
| `run-h` | `:width` 1/2, `:margin` 32, `:duration` 180, `:easing` `:cubic-out`, `:column-rule` `share-v` |
| `accordion` | `:duration` 220, `:easing` `:expo-in-out` |

Change a default in your init file, and every container that doesn't store the
param follows it:

```lisp
(setf (orrery:rule-default 'orrery:run-h :width) 1/3)
```

`(orrery:rule-defaults 'orrery:run-h)` returns a rule's defaults: read the list,
don't modify it. Setting it with `setf` replaces all of them, so give every one.
A setting a rule takes from the [style](configuration.md), such as the bar
height, wins over a default.

A changed default shows at the next manage sequence, one pass of the window
manager over its state: at the REPL, `(orrery:refresh)` asks for one. A context
that isn't shown follows when it is next shown.

A param stored on a container wins over the default, even when the two are equal,
so it stays when the default changes. `tree-set-param` stores one, and so do the
commands that move the master's divider (`:ratio`) or move windows between its
columns (`:left-max`). When such a move brings back the number of windows on the left
that the default gives, the stored `:left-max` goes, and the container follows the
default again. `tree-clear-param` removes a param, so that the default applies
again:

```lisp
(orrery:call-in-wm
 (lambda ()
   (orrery:edit-tree (orrery:presented-cell)
                     (lambda (tree)
                       (orrery:tree-clear-param tree :root :width)))))
```

For a param that comes from the style, such as `:bar-height` or `:centre`,
clearing it makes the container follow the style again.

## Where new windows go

`orrery:*new-window-policy*` places a new window `:after-focused` (the
default), `:first` or `:last` in its container. A context can override it
(see [contexts](contexts.md)).

With the focus on a floating window, a new window floats too: the same size,
beside it where there is room clear of other floats, else a title bar's height
down and right of it. In a floating container it joins the container.

With the keyboard on a pad or a pin, a new window goes to the current context, by
the window last focused there. It joins the pad or the pins only when the focus is in
a floating container there, or on a floating window that a split was used on. Pasted
windows (`paste-windows`) go where new ones would, each at the size it last
floated at.

A dialog, a new window whose client names a parent for it, floats centred on that
parent, and stays above it whichever has the focus. It is as large as its application
makes it, within the screen: orrery asks for the size first, so the dialog appears a
moment after it opens. It opens on its parent's display, and the dialog of a window in a pad
or of a pinned window opens there too. When the parent isn't on screen, the dialog
opens in the middle of the current context, on the display with the keyboard.
`orrery:*new-window-floats-p*`, a function of the new window, decides which windows
do this. To float an app's windows as well:

```lisp
(setf orrery:*new-window-floats-p*
      (lambda (window)
        (or (orrery:dialog-p window)
            (orrery:window-of-app-p window "org.pulseaudio.pavucontrol"))))
```

`(constantly nil)` turns it off. A dialog leaves a pending split in place.

For a one-off, use split-mode (Super+s, then an arrow): the next new window
opens on that side of the focused one. A strip along that side shows while the
split is pending ([`:split-width` and `:split-colour`](configuration.md)). It
goes when the focus moves elsewhere and comes back with it; a window that opens
in the meantime uses up the split. The same split again cancels it, and another
arrow changes the side.

The functions behind the keys, `split-left` and the rest, cancel in the same way.
In code of your own, `(orrery:split :left)` always sets the split.

### Windows you spawn

`(orrery:spawn command)` runs a command as a client of the session and returns
the launched process. A string is a shell command. A list or vector of strings is
a program and its arguments, passed on word for word, with no shell:

```lisp
(orrery:spawn '("foot" "--title" "my notes") :directory "/home/me/notes")
```

`:directory`, an absolute path as a string, is the command's working directory;
a program given by a relative path is taken from it. Before it launches anything,
`spawn` signals an error for a directory it can't enter and, for a list or
vector, for a program that isn't found or isn't executable. It doesn't check a
shell command.

With any of these keywords, it also claims the window the command opens:

| keyword | does |
|---|---|
| `:attributes` | an alist of key to a string or list of strings, written to the window before it is placed. The keys and limits are those of [window attributes](control-socket.md#attributes) |
| `:match` | a function of a window that recognises it, in place of the check that its process descends from the launched one |
| `:app-id` | a string or list of strings: only new windows with these app ids wait for the claim (see below) |
| `:lifetime` | how long the claim lasts, in seconds; 10 by default |

```lisp
(orrery:spawn "foot" :attributes '(("project" . "acme")) :app-id "foot")
```

The window goes to the context that is current when you spawn, and takes the
focus only if that context is still current. orrery recognises it by `:match`,
or by its process. Failing that, it goes by the activation token the command is
given in `XDG_ACTIVATION_TOKEN`, if the client sends it back.

The token needs a river that offers `river-activation-v1`, such as the fork that
`flake.nix` builds and the Nix package runs. On any other river a spawn gives no token and no window waits,
so only `:match` or the process can recognise the window.

While a claim is pending, a new window that no claim has recognised may stay
hidden for up to `orrery:*activation-wait*` seconds (0.5 by default), waiting to
send its token. `:app-id` narrows which windows wait, not which the claim
accepts.

This is best effort. A window that isn't recognised in time arrives as usual,
untagged. If `spawn` is called inside a command that then fails, the claim is
dropped but the process runs on, so its window arrives untagged too. Recognition
by process can tag the wrong window if a process id is reused while the claim
lasts.

With one of those keywords, `spawn` runs on the window manager's thread and
signals an error if orrery isn't running.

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

A rule needs to know nothing of [minimised children](#minimised-windows). It is
called with all of them, places them like the others, and orrery then puts a bar at
the top of the slot of each that is minimised, even one the rule had hidden. The rest
of the slot stays empty.

To use that space, declare the `:collapses` trait and place those children yourself:

```lisp
(setf (orrery:rule-traits 'my-rule)
      (orrery:make-rule-traits :axis :vertical :collapses t))
```

| with `:collapses` | |
|---|---|
| telling them apart | `(orrery.model:minimised-p child)` |
| the active child | never a minimised one, and `nil` when every child is minimised |
| what to answer | still one placement per child, in order. For a minimised one, its bar's rectangle and the request that folds it: `(orrery:placement rect t (orrery.model:folded-request))`, or `(orrery.model:folded-request :vertical)` for a bar on end. Or `(orrery:placement rect nil)`, for no bar |
| how thick a bar is | `:bar-height` in `params`, if the traits also have `:style-params 'orrery.model:bar-params`. Add `:bar-room`, the space a tile loses to its borders and gaps |

Answer every minimised child in one of these ways. orrery changes nothing in the
answer of a rule with the trait, so a plain placement would show the window.

Edit the `defun`, evaluate it, then call `(orrery:refresh)` to lay out again
with the new definition.

A rule is a pure function, with no compositor involved, which makes it easy to
test. It can work in exact fractions; orrery rounds to pixels afterwards.

A rule of your own may call a built-in one. It then needs that rule's traits, and
its [defaults](#params-and-their-defaults), which belong to a rule by name:

```lisp
(defun thirds (children params rect active)
  (orrery:run-h children params rect active))

(setf (orrery:rule-traits 'thirds) (orrery:rule-traits 'orrery:run-h)
      (orrery:rule-defaults 'thirds) (orrery:rule-defaults 'orrery:run-h)
      (orrery:rule-default 'thirds :width) 1/3)
```

This copies the defaults of that moment. Without the second line of the `setf`,
`thirds` fails where it or the camera needs a param that its container doesn't
store: orrery reports the failure and hides that context's tiled windows until the
rule works again.

A rule whose traits name `orrery.model:tab-reserve` as their `:reserve` also needs
a `:bar-height`, as `:style-params 'orrery.model:bar-params` gives it.

## Changing the tree from Lisp

Change the tree only through `orrery:edit-tree` and the commands, and run them
with `call-in-wm`. `container-children`, `container-params` and `cell-plan`
return the lists orrery itself is using: read them, but don't modify them.

`presented-cell` and `current-seat` only make sense on the WM thread. Called
from another thread while orrery is running, they signal an error telling you
to use `call-in-wm`.
