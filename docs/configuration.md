# Style

How orrery looks is one value, `orrery:*style*`: gaps, padding, the rings
drawn around windows, tab bars, colours and the font. Change it with
`set-style`, naming only the parts you want different:

```lisp
(orrery:set-style :inner-gap 12 :padding '(6 6 6 6))
(orrery:set-style
 :rings (list (orrery:make-ring :width 1 :focused "#928374" :unfocused "#3c3836")
              (orrery:make-ring :width 2 :focused #xd79921ff :unfocused "#28282880")))
```

On a running orrery the change shows immediately, so the REPL is a good place
to fiddle. Put the result in your [init file](session.md#the-init-file) to
keep it. `set-style` checks what you give it first: a bad value is an error
and changes nothing.

The default style is my taste and may change. Read the current one with the
`style-*` readers, such as `(orrery:style-rings orrery:*style*)`.

## Gaps and title bars in one context

Each context can differ from this style in two ways:

| function | does |
|---|---|
| `(orrery:toggle-gaps)` | close the current context's gaps, or open them again as wide as the style has them; the padding stays |
| `(orrery:toggle-title-bars)` | give the current context's windows title bars, or take them away |

Super+Shift+g and Super+Ctrl+b run them. A context keeps its choice when you
change the style, reload your init file or restart orrery. Contexts you haven't
toggled follow the style.

## Attributes of a context

A context can carry attributes: keys with a string, or a list of strings, as the
value. orrery keeps them, saves them with the context and reports them. It gives
them no meaning, except that `project` holds the ID of the context's
[project](projects.md#projects-and-contexts), so your config can use the others as it
likes. The
[limits](control-socket.md#attributes) are those of the socket. In Lisp a record
is an alist of key to a string or a list of strings, sorted by key; a patch has
the same shape, and a `nil` value deletes its key.

| function | does |
|---|---|
| `(orrery:set-context-attributes context patch)` | merge `patch` into the record of `context`: a context, its name or its position in the sequence. Returns `t` when it succeeds, also when nothing changes, and `nil` with a warning when refused: a patch outside the limits, a merged record over them, or a context that names nothing |
| `(orrery:context-attributes context)` | a copy of the record: an alist, `nil` for none. Changing it changes nothing in orrery |
| `(orrery:contexts)` | a list of plists, one per context of the sequence, with `:id :position :recency :name :current :windows :embeds` and `:attributes`, a copy as above |
| `(orrery:checked-merge-attributes record patch)` | what `patch` merged into `record` would be, without writing anything |

These run on the WM thread, and from anywhere else they signal an error that
names `call-in-wm`. Wrap them in it, as in your init file:

```lisp
(orrery:call-in-wm
 (lambda ()
   (orrery:set-context-attributes (orrery:current-context)
                                  '(("project" . "orrery") ("tools" "emacs" "ghostty")))
   (orrery:context-attributes (orrery:current-context))))
;; => (("project" . "orrery") ("tools" "emacs" "ghostty"))

(orrery:call-in-wm                      ; delete the key
 (lambda ()
   (orrery:set-context-attributes (orrery:current-context) '(("project" . nil)))))
```

`checked-merge-attributes` is pure and needs no WM. It returns `(values merged
nil)` when the merge is allowed and `(values nil problem)`, `problem` being a
string, when it is not. A deletion that empties the record gives `nil` for
`merged`, so `nil` and `nil` is success: test the second value. Use it to check a
whole batch before writing any of it:

```lisp
(multiple-value-bind (merged problem)
    (orrery:checked-merge-attributes record '(("project" . "orrery")))
  (declare (ignore merged))
  (when problem (error "~A" problem)))
```

`orrery:trailing-context` and `orrery:sequence-context-p` are exported too:
`(orrery:trailing-context orrery:*wm*)` is the blank context at the end of the
sequence, and `(orrery:sequence-context-p orrery:*wm* context)` tells a context
of the sequence from the pinned context and the pads. They take the WM and run on
the WM thread only, so use them inside `call-in-wm`.

A window's attributes are written differently. `set-window-attributes`, called
from Lisp, takes the payload the socket's parser makes, not an alist: pass it
the result of `orrery.model:parse-attributes` on the JSON text (`nil` when the
text is no valid payload). Taking an alist, as `set-context-attributes` does, is
the follow-up IMP-221.

## Other settings

These aren't part of the style. Set each with `setf` in your init file:

| setting | what it says |
|---|---|
| `orrery:*terminal*`, `orrery:*editor*`, `orrery:*file-manager*` | the [applications](projects.md#applications) orrery's commands open |
| `orrery:*project-registry-file*`, `orrery:*project-json-export-file*`, `orrery:*project-toml-export-file*` | where [projects](projects.md#loading-and-reloading) are declared, and where orrery writes them for other programs |
| `orrery:*file-actions*` | what you can do with a [file you find](projects.md#file-actions) |
| `orrery:*project-file-source*` | the [program that lists](projects.md#the-program-that-lists-the-files) a project's files |
| `orrery:*jump-behind-hold*` | what going to a window does when a display [on hold](contexts.md#jumping-to-a-window-behind-a-hold) keeps it out of sight |

Whether a pad follows you to another display is part of
[its definition](contexts.md#pins-and-pads-on-several-displays).

## What you can set

| slot | meaning |
|---|---|
| `:inner-gap` | pixels between neighbouring windows |
| `:nested-gap` | the same, between the children of a nested container; `nil` (the default) uses `:inner-gap` |
| `:padding` | `(top right bottom left)` around the whole area of each display, in pixels; a side may be negative |
| `:rings` | a list of `make-ring` values, innermost first |
| `:inner-border` | a ring, or a `make-ring` plist, drawn inside the box a window shares with its bar; `nil` for none |
| `:outer-border` | the same, drawn just outside that box, inside the rings |
| `:container-border` | the width of a line inside the edge of each nested container, in the inner border's colours; `t` for 1, `nil` for none |
| `:embed-border` | the frame around an embed, given as `:inner-border` is; its bar, which names the home, takes the same colour. `nil` (the default) draws the line of any nested container |
| `:bar-height` | the height of a tab bar, and the thickness of a minimised window's bar, in pixels; with 0 a minimised window has no bar |
| `:bar-border` | the colour of a bar's outline; transparent means the inner border's unfocused colour |
| `:title-bars` | `t` gives every visible tiled window a title bar; `nil` (the default) gives none. A context can [differ](#gaps-and-title-bars-in-one-context) |
| `:dialog-title-bars` | `t` gives a floating dialog, a window whose client names a parent for it, a title bar too while `:title-bars` is on; `nil` (the default) leaves it without one. Tiled, or in a floating container, a dialog has a title as any window does |
| `:title-badge` | a string put before the label of every bar and tab; `nil` for none |
| `:tab-focused` | `(fill text)` colours of the active tab in the container that has focus |
| `:tab-active` | the same, for the active tab in any other container |
| `:tab-inactive` | the same, for every other tab |
| `:bar-focused` | the same, for the title of the window or container that has the focus |
| `:bar-active` | the same, for the title of the active child of any other container |
| `:bar-inactive` | the same, for a title or a folded strip without the focus |
| `:bar-minimised` | `(fill text)` colours of the bar or tab of a [minimised](layout.md#minimised-windows) window or container; `nil` (the default) uses `:bar-inactive` for a bar and `:tab-inactive` for a tab |
| `:layout-icons` | a plist of a layout rule and the icon that bars and tabs show at their right end for a container of that rule. `orrery:*layout-icons*` is a ready-made set; an icon may also be a string, such as a font glyph. The default is no icons |
| `:icon-size` | the size of those icons, in pixels; `nil` (the default) uses `:font-size` |
| `:selection-width` | the width of the selection outline, in pixels; 0 for none |
| `:selection-colour` | the selection outline's colour |
| `:split-width` | the width of the strip that marks a [pending split](layout.md), in pixels; 0 for none |
| `:split-colour` | that strip's colour |
| `:float-offset` | `(x y)`: how far a window moves from its tile's place when it first floats, in pixels; either may be negative |
| `:float-margin` | how many pixels of a float always stay on the screen area, on each axis |
| `:float-shadow` | `((3 6) colour)`: the shadow under a float, one layer per number, each reaching that many pixels past it. A see-through colour darkens where layers overlap. `nil` for none |
| `:pad-dim` | the colour laid over everything beneath a [pad](contexts.md#hiding-and-showing-tiers) on its display while it is shown; transparent for none |
| `:strip-centre` | when a [scrolling strip](layout.md#scrolling-strips) centres the focused column: `:never` (the default), `:always`, or `:on-overflow`, only when that column and the one the focus came from don't fit together. A strip's own `:centre` wins |
| `:strip-centre-fitting` | `t` centres a strip that fits on the screen; `nil` (the default) shows it from its left edge. A strip's own `:centre-fitting` wins |
| `:pinned` | a plist of changes to this style for the pinned context alone. It may hold any setting but `:pinned`, `:classified`, `:inner-gap`, `:nested-gap` and `:title-bars` |
| `:classified` | colour changes for windows by their [classification](#classifying-windows); the default, an empty list, changes nothing |
| `:font-family`, `:font-size` | the label font, as fontconfig knows it, and its size in pixels |

## Colours

| form | example | alpha |
|---|---|---|
| integer `#xRRGGBBAA` | `#xd79921ff` | as given |
| string `"#rrggbb"` | `"#d79921"` | opaque |
| string `"#rrggbbaa"` | `"#d7992180"` | as given |

Alpha 0 is transparent, and hex digits can be either case.

## Rings

A ring is one band of border around a window:

```lisp
(orrery:make-ring :width w :focused colour :unfocused colour :reserved-p flag)
```

It's drawn in the focused colour while the window has focus. The interesting
part is `:reserved-p`:

- A **reserved** ring (the default) takes its width out of the window's space,
  so the window is that much smaller.
- An **unreserved** ring is painted over the gap outside the window and costs
  no space.

List reserved rings before unreserved ones in `:rings`; `set-style` refuses
any other order.

A focus ring, one that shows only on the focused window, is an unreserved ring
whose unfocused colour is transparent:

```lisp
(orrery:set-style
 :rings (append (orrery:style-rings orrery:*style*)
                (list (orrery:make-ring :width 3 :reserved-p nil
                                        :focused "#fb4934" :unfocused "#00000000"))))
```

## How gaps are measured

Gaps are measured between *border boxes*. A window's border box is the outside
of its outermost reserved ring. Neighbouring border boxes sit exactly
`:inner-gap` apart, and with a gap of 0 neighbours share one border.

There are two places with no gap at all: between a tab bar and the window
under it, and between an accordion's folded strips and its open child.

Padding insets the whole area. At the screen edge it adds to the window's
half-share of the gap, and a negative padding cancels that out.

## Classifying windows

A **classifier** is a function you define that says what state a window is in.
A **classification** is a classifier's name with the string it answered for one
window, such as `state` with `"blocked"`. The style's `:classified` setting
colours windows by their classifications. orrery ships no classifier.

This is provisional: its form may change until extension points gain a
stability mark and an origin (backlog item IMP-104).

### Defining a classifier

```lisp
(orrery:defclassifier state (window)
  "The state a program reports in WINDOW's attribute agent/state."
  (let ((value (orrery:window-attribute window "agent/state")))
    (values (if (consp value) (first value) value)
            (and value "agent/state"))))
```

`window-attribute` gives the value of one of a window's
[attributes](control-socket.md#attributes): `nil`, a string or a list of
strings. A classifier must answer one string, so the example takes the first of
a list. Choose one string yourself in any classifier of an attribute. Otherwise
a client that writes a list gets your classifier disabled.

- It takes exactly one parameter, the window, and needs a docstring.
- Its name, in lower case, is the classification's name. It must be a legal
  [attribute key](control-socket.md#attributes).
- It answers the value: a string of 1 to 256 characters, or `nil` for no
  classification. It may answer a second value of the same kind, the source,
  which says what decided.
- orrery calls it on every window in every manage sequence (one pass of the
  window manager over its state), on the WM thread, with no timeout. It must be
  quick, change nothing in orrery and do no I/O.
- One defined at the REPL is first called in the next manage sequence, which any
  window event, command or query starts.
- It is also defined as a function of that name. Lisp code that needs the
  answer calls it.

A classifier that signals an error, answers anything else or enters the
debugger, `(break)` included, is disabled for every window until you define it
again. Nothing it said in that pass counts. The other classifiers carry on.
There is no way to remove a classifier: redefine it to answer `nil`.

`orrery:*classifier-budget*` is the time, in milliseconds, that one classifier
may take over all windows in one pass. The default is 1. The third pass in a row
over it is logged, once per definition, and nothing is stopped. `nil`, or
anything that is not a real number, means no limit.

The [`classifiers` query](control-socket.md#classifiers) shows which classifiers
are enabled and what they cost.

### Colouring by classification

`:classified` is an ordered list of entries. Each is
`((name value) . changes)`: a classification, then the colours a matching window
takes.

```lisp
(orrery:set-style
 :classified
 '(((state "working") :bar-inactive ("#3c3836" "#b8bb26"))
   ((state "blocked") :rises t
                      :bar-inactive ("#cc241d" "#fbf1c7")
                      :tab-inactive ("#cc241d" "#fbf1c7"))))
```

A blocked window's inactive title bar or tab turns red, and so does that of every
container that holds it.

As with any setting, `set-style` replaces the whole list. An entry may hold
these keys:

| key | value |
|---|---|
| `:bar-focused`, `:bar-active`, `:bar-inactive`, `:bar-minimised` | `(fill text)`, not `nil` |
| `:tab-focused`, `:tab-active`, `:tab-inactive` | the same |
| `:inner-border`, `:outer-border` | `(:focused colour :unfocused colour)`, either side may be left out |
| `:rings` | a list of such colours, one per ring, innermost first; `nil` leaves a ring as it is |
| `:float-shadow` | a colour |
| `:rises` | `t` or `nil` |

An entry changes colours only. Widths, shadow offsets and whether a ring is
reserved come from the style. A colour for a border, ring or shadow the style
lacks has no effect.

`set-style` refuses sizes and every other key, a key given twice, a `nil` pair,
and a name or value that is not legal. It accepts an entry for a classifier that
isn't defined: such an entry matches nothing.

With `:rises t`, an entry also applies to every container that holds a matching
window, at any depth. Containers take only its bar and tab pairs.

Colours are applied in this order, the later winning colour by colour:

1. the style;
2. in the pinned context, the style's `:pinned` changes: a plist of settings for
   that context alone;
3. the context's own [gaps and title bars](#gaps-and-title-bars-in-one-context);
4. the matching entries, in list order.

So the pinned context cannot hide a classification, and `:classified` is refused
inside `:pinned`. An embed's frame colour gives way to a classified pair. In a
style without a `:bar-minimised` pair, an entry's `:bar-inactive` also colours a
minimised window's bar, and its `:tab-inactive` a minimised window's tab.

`defclassifier` and `:classified` change no size and move no window.

## Details

- Styles and rings never change once made, and they copy the lists and
  strings you hand them. Don't modify what the readers return.
- You can `(setf orrery:*style* ...)` directly with a value from `make-style`.
  It takes effect the next time orrery lays out, not immediately.
- orrery asks every client to leave decorations to the server. A client that
  only knows how to draw its own keeps its title bar, with rings around it.
- If painting a ring or a tab bar fails, orrery logs a warning naming it and
  carries on without that piece until the next layout pass.
