<!-- doctrine:section sec-01 -->
## Overview

This slice makes orrery draw. Windows get gaps and borders, clients are
told to stop drawing title bars, and a new `tabbed` rule shows a tab bar.

**Current behaviour.** orrery draws nothing. Windows tile edge to edge
and the focused one looks like the rest. Clients draw their own title
bars, because orrery never sends `use_ssd`. An `overlay` container shows
one window and gives no sign that it holds others. The plan lists
windows only; the rects the evaluator computes for containers are
dropped.

**Target behaviour.**

- **Gaps.** Neighbouring windows are an *inner gap* apart, and a
  *padding* per side separates them from the edge of the area (DEC-037).
- **Borders.** Every tiled window with area has a stack of *rings*,
  each with a width and a colour for the focused and the unfocused
  state. orrery draws them (DEC-038).
- **No client title bars.** `use_ssd` is sent once when a window is
  adopted (DEC-046).
- **Tabs.** `tabbed` lays its children out as `overlay` does, below a
  reserved strip that holds one tab per child. `overlay` stays bare
  (DEC-039, DEC-040).
- **Style.** One value, `*style*`, holds every size, colour and font.
  `set-style` changes it and the change shows at once (DEC-047).

```
        today                              this slice
┌──────────┬──────────┐          ┌─────────┐ ┌─────────────────────┐
│ own title│ own title│          │         │ │ tab a │▓tab b▓│tab c│
│          │          │          │ (dim    │ ├─────────────────────┤
│          │          │    →     │  rings) │ ┃                     ┃
│          │          │          │         │ ┃  b (focused rings)  ┃
└──────────┴──────────┘          └─────────┘ ┗━━━━━━━━━━━━━━━━━━━━━┛
```

**How it is built.** The layout decides all chrome geometry; nothing is
measured when drawing. Chrome is then decided as data, compared with
what is on screen, and only the difference is sent.

```mermaid
flowchart LR
  subgraph L1[L1 pure model]
    style[style]
    evaluate[evaluate]
    plan[plan:<br/>windows, frames, style]
    desired[desired-chrome]
    ops[chrome-operations]
  end
  subgraph L2[L2 WM]
    live[live chrome table]
    painter[painter:<br/>picture to pixels]
    applier[chrome applier:<br/>surfaces and buffers]
  end
  river[(river)]
  style --> evaluate --> plan
  plan --> desired --> ops
  live --> ops
  ops --> applier
  applier --> painter
  applier --> live
  applier --> river
```

The diagram shows what each part reads. The edges that are not obvious:

- **style → evaluate → plan.** The evaluator is the only reader of
  `*style*`, once per arrange. It insets tiles, reserves tab strips, and
  publishes the style it used in the plan (DEC-036, DEC-041).
- **plan → desired-chrome.** `desired-chrome` reads the stored plan and
  nothing else about layout. It returns *chrome items*: each has a key,
  a position, a size and a *picture*, a list of fill and text steps
  (DEC-041).
- **live → chrome-operations.** `chrome-operations` compares the items
  on screen with the desired ones and returns destroy, create and
  update operations (DEC-043, DEC-051).
- **applier → live.** The applier is the only writer of the live table.
  It records an item only after its surface has the item's content.

**Boundary.** River owns surfaces, composition and frame timing. It
moves and hides a window's decorations with the window. orrery owns the
tree, the plan, the style and the pixels of its chrome surfaces. Every
decision is a pure function in `orrery.model` (L1, ADR-003).
`orrery.foreign` (L0) gains thin cairo and shared-memory bindings.
`orrery.wm` (L2) gains the painter, the chrome applier and its state,
which belongs to the WM thread (ADR-002). All chrome requests are sent
in the render sequence and take effect with the window positions at
`render_finish` (REQ-022).

**Not in this slice** (see the slice scope): container selection
(IDE-004), the swap cursor (IDE-002), drawing the insertion hint
(DEC-025), overlays such as a switcher, pointer input on chrome, title
bars drawn by orrery, tab stepping commands (IMP-032), window rules
(IMP-033), smart gaps (IDE-005), rounded corners, Pango text, floating
windows, fullscreen, several outputs.

<!-- doctrine:section sec-02 -->
## Defined terms

Geometry, from the outside in:

| term | meaning |
|---|---|
| area | The rect windows are laid out in: the output, as today. |
| padding | Space inside the area's edge, one integer per side. It may be negative. |
| padded area | The area inset by the padding. The root container is laid out in it. |
| tile | The rect a rule gives a child, rounded edge by edge. Tiles partition the padded area. |
| inner gap | The distance between neighbouring border boxes, an integer `i`. Each tile gives up `⌊i/2⌋` on its left and top and `⌈i/2⌉` on its right and bottom. |
| border box | A window's tile inset by its share of the inner gap. The outside of the window's outermost reserved ring. |
| ring | One band of a window's border: a width, an active colour (the window is focused) and an inactive colour. |
| reserved ring | A ring that takes space from the window. An unreserved ring is drawn outside the border box, over the gap. |
| window rect | The border box inset by the reserved ring widths. The size orrery proposes to the client; the rect of the window's plan entry. |

```
tile ┌───────────────────────────────┐
     │ gap share (⌊i/2⌋ left and top) │
     │  ┏━━━━━━━━━━━━━━━━━━━━━━━━━┓  │ ← border box
     │  ┃ reserved rings          ┃  │
     │  ┃  ┌───────────────────┐  ┃  │
     │  ┃  │ window rect       │  ┃  │
     │  ┃  └───────────────────┘  ┃  │
     │  ┗━━━━━━━━━━━━━━━━━━━━━━━━━┛  │
     │         (⌈i/2⌉ right and bottom)
     └───────────────────────────────┘
```

Containers and tabs:

| term | meaning |
|---|---|
| frame | A container's entry in the plan: its rect, its reserved strip, whether it is visible, and its active child. |
| reserved strip | Space a rule takes from its container's rect before the children are laid out. Only `tabbed` reserves one. |
| tab bar | The chrome drawn for a visible `tabbed` frame. It is the reserved strip, moved in by the gap share so that it lines up with the border boxes below it. |
| tab | One cell of a tab bar; one per child. |

Chrome:

| term | meaning |
|---|---|
| chrome item | One surface's worth of chrome as a value: a key, an anchor, a width, a height and a picture. |
| picture | What an item shows: a list of `(:fill …)` and `(:text …)` steps. |
| anchor | Where an item sits: at an offset from a window, or at a screen position. |
| ring strip | One of the four chrome items that draw a window's rings: top, bottom, left, right. |
| live chrome | The items that are on screen now, held by the applier. |
| desired chrome | The items the stored plan asks for. |

Two words are close and mean different things. A **reserved strip** is
space in the layout. A **ring strip** is a chrome item along one edge of
a window.

<!-- doctrine:section sec-03 -->
## Style

L1, `src/model/style.lisp` (new). Decisions: DEC-037, DEC-038, DEC-040,
DEC-047.

A style is one immutable value. It is the evaluator's fourth input and
the only source of chrome sizes, colours and fonts.

```lisp
(defstruct ring
  (width 0)            ; pixels, a non-negative integer
  (active 0)           ; colour when the window is focused
  (inactive 0)         ; colour otherwise
  (reserved-p t))      ; takes space from the window

(defstruct style
  (inner-gap 0)        ; pixels between neighbouring border boxes
  (padding '(0 0 0 0)) ; top right bottom left; each may be negative
  (rings '())          ; a window's rings, innermost first
  (bar-height 0)       ; height of a tabbed container's reserved strip
  (tab-focused nil)    ; (fill text): the active tab of the frame holding the focus
  (tab-active nil)     ; (fill text): the active tab of any other frame
  (tab-inactive nil)   ; (fill text): every other tab
  (font-family nil)    ; a string, as fontconfig knows it
  (font-size 0))       ; pixels
```

Every slot is read-only. `(make-style)` is the **zero style**: no gap,
no padding, no rings, no bar. A plan evaluated with it has the window
entries today's evaluator gives. That is the regression guard for every
existing layout test (DEC-037).

**Value formats** (agent's proposal; no decision fixes them):

- **A colour** is an integer `#xRRGGBBAA`, for example `#xd79921ff`. It
  compares with `eql`, reads as a literal at the REPL and needs no
  parser. Alpha 0 is transparent.
- **A font** is a family string and a size in pixels. Weight and slant
  are not configurable; labels use the regular face.
- **Padding** is a list of four integers in the order top, right,
  bottom, left.

**Derived values.** Layout reads only these two; colours, fonts and
unreserved rings never affect a rect (DEC-037).

```lisp
(gap-shares style) → (values before after)   ; ⌊i/2⌋ and ⌈i/2⌉
(reserved-width style) → integer             ; the sum of the reserved rings' widths
```

**The default style** is the initial value of `*style*`
(§ Configuration). It is a matter of taste and may change at any time,
so no test reads it or its values (DEC-048); tests build their own
styles. Proposed: an inner gap of 8, a padding of 4 on every side
(so the edge distance equals the gap), an inner ring 1 wide and an
outer ring 2 wide, both reserved, a bar height of 22 and the placeholder
font `Hasklug Nerd Font Propo` at 13 pixels.

**A focus ring** needs no mechanism of its own: it is a ring with
`reserved-p` false and a transparent inactive colour (DEC-038). The
default style has none.

<!-- doctrine:section sec-04 -->
## Layout with a style

L1, `src/model/plan.lisp`, `src/model/geometry.lisp`,
`src/model/rule.lisp`, `src/model/builtin-rules.lisp`. Decisions:
DEC-036, DEC-037, DEC-039.

The evaluator gains a style argument and does three new things with it:
it insets the area, it insets each window's tile, and it applies a
rule's reserve. Rules themselves do not change and never see the style.

```lisp
(evaluate tree area history style) → plan      ; the plan struct of § The plan
```

```mermaid
flowchart TD
  area[area] -->|inset by padding| padded[padded area]
  padded --> container{container}
  container -->|rule declares reserve| reserve["(reserve params rect style)"]
  reserve -->|strip| frame[frame]
  reserve -->|content| rule[rule places children]
  container -->|no reserve: whole rect| rule
  rule -->|child is a container| container
  rule -->|child is a window| leaf[leaf step]
  leaf -->|round, then inset| entry[window entry]
```

### Padding

`evaluate` insets the area by the style's padding and lays the root out
in the result. Padding adds to the gap share: a window at the edge of
the area has its border box `padding + ⌊i/2⌋` from the left or top edge
and `padding + ⌈i/2⌉` from the right or bottom. A negative padding
cancels the share: with `i` = 10 and a padding of −5, edge windows are
flush with the area.

### The leaf step

Today the leaf step rounds a window's tile. It now also insets it:

1. Round the tile edge by edge, as today (`round-rect`).
2. Inset the rounded tile by the gap share plus the reserved ring width
   `R`: `⌊i/2⌋ + R` on the left and top, `⌈i/2⌉ + R` on the right and
   bottom.
3. The result is the window rect. The entry is visible when the
   inherited visibility is true and the rect has area.

The insets are whole pixels applied after rounding, so neighbouring
border boxes are exactly `i` apart, also for an odd `i` (DEC-037).

```lisp
;; geometry.lisp
(inset-rect rect top right bottom left) → rect
;; RECT smaller by each amount on its side; a negative amount grows it.
;; A size that would be negative becomes zero.

;; plan.lisp
(leaf-placement rect visible-p style) → placement
(border-box window-rect style) → rect   ; the window rect grown by the reserved ring width
```

An inset larger than the tile gives a rect with no area. Such a window
is hidden, as any zero-area leaf is (DEC-027), and has no rings. A
hidden tab is inset like the visible one, so every tab of a container
has one size and a tab switch proposes no new size.

**Worked case.** Area 1000 × 600 at the origin, no padding, `i` = 10,
an inner ring of 1 and an outer ring of 2 (`R` = 3), root `share-h` with
windows `a` and `b`:

| | tile | border box | window rect |
|---|---|---|---|
| `a` | x 0–500 | x 5–495 | x 8–492 |
| `b` | x 500–1000 | x 505–995 | x 508–992 |

The border boxes are 505 − 495 = 10 apart. With `i` = 5 the shares are
2 and 3: `a`'s border box ends at 497, `b`'s starts at 502, 5 apart.

### The reserve trait

A rule may declare a fourth kind of trait (ADR-004 §2 has axis,
transparency and handlers): `reserve`, the name of a function.

```lisp
(reserve params rect style) → (values strip content)
```

`rect` is the container's rect in exact rationals. `strip` and `content`
partition it. The evaluator calls the function before the rule, gives
the rule `content` in place of `rect`, and records `strip`, rounded edge
by edge, in the container's frame. The strip and the children's tiles
are rounded by the same function from one exact boundary, so they meet
without a gap or an overlap.

A reserve is not inset. The tab bar is drawn moved in by the gap share
(§ Desired chrome), which is a drawing step and does not change the
layout.

Gaps do not use the reserve: a reserve per container would double the
gap wherever containers nest (DEC-036).

### `tabbed`

```lisp
(defun tabbed (children params rect active)
  (overlay children params rect active))

(defun tab-strip (params rect style) …)   ; → (values strip content)

(setf (rule-traits 'tabbed) (make-rule-traits :reserve 'tab-strip))
```

`tabbed` places its children as `overlay` does and has `overlay`'s
traits plus the reserve (DEC-039). The strip is the top of `rect`, as
high as the container's `:bar-height` param, or the style's bar height
when the param is unset. A rect lower than that is all strip: the
content has no height and the children are hidden.

`*rules*` becomes `(master-stack share-h share-v overlay tabbed)`, so
`cycle-rule` reaches it.

**Worked case.** The same area and style with a bar height of 20, root
`tabbed` holding `a` and `b`, `a` active:

| | rect |
|---|---|
| root frame | x 0–1000, y 0–600 |
| reserved strip | x 0–1000, y 0–20 |
| tile of `a` and of `b` | x 0–1000, y 20–600 |
| border box of each | x 5–995, y 25–595 |
| window rect of each | x 8–992, y 28–592 |

`b` is hidden and has the same window rect as `a`.

### Invariants

- The zero style gives today's window entries.
- Each window rect grown by its insets is its tile; in a tree of
  `share` rules the tiles partition the padded area exactly.
- Neighbouring border boxes are exactly `i` apart.
- Layout depends on the style only through the padding, the inner gap,
  the reserved ring width and the bar height.

