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

## What you can set

| slot | meaning |
|---|---|
| `:inner-gap` | pixels between neighbouring windows |
| `:nested-gap` | the same, between the children of a nested container; `nil` (the default) uses `:inner-gap` |
| `:padding` | `(top right bottom left)` around the whole screen area, in pixels; a side may be negative |
| `:rings` | a list of `make-ring` values, innermost first |
| `:inner-border` | a ring, or a `make-ring` plist, drawn inside the box a window shares with its bar; `nil` for none |
| `:outer-border` | the same, drawn just outside that box, inside the rings |
| `:container-border` | the width of a line inside the edge of each nested container, in the inner border's colours; `t` for 1, `nil` for none |
| `:embed-border` | the frame around an embed, given as `:inner-border` is; its bar, which names the home, takes the same colour. `nil` (the default) draws the line of any nested container |
| `:bar-height` | the height of a tab bar, and the thickness of a minimised window's bar, in pixels; with 0 a minimised window has no bar |
| `:bar-border` | the colour of a bar's outline; transparent means the inner border's unfocused colour |
| `:tab-focused` | `(fill text)` colours of the active tab in the container that has focus |
| `:tab-active` | the same, for the active tab in any other container |
| `:tab-inactive` | the same, for every other tab |
| `:bar-inactive` | the same, for a title or a folded strip without the focus |
| `:bar-minimised` | `(fill text)` colours of the bar or tab of a [minimised](layout.md#minimised-windows) window or container; `nil` (the default) uses `:bar-inactive` for a bar and `:tab-inactive` for a tab |
| `:selection-width` | the width of the selection outline, in pixels; 0 for none |
| `:selection-colour` | the selection outline's colour |
| `:split-width` | the width of the strip that marks a [pending split](layout.md), in pixels; 0 for none |
| `:split-colour` | that strip's colour |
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

## Details

- Styles and rings never change once made, and they copy the lists and
  strings you hand them. Don't modify what the readers return.
- You can `(setf orrery:*style* ...)` directly with a value from `make-style`.
  It takes effect the next time orrery lays out, not immediately.
- orrery asks every client to leave decorations to the server. A client that
  only knows how to draw its own keeps its title bar, with rings around it.
- If painting a ring or a tab bar fails, orrery logs a warning naming it and
  carries on without that piece until the next layout pass.
