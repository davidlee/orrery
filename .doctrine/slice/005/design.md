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
  *reserve*: space at its top where a tab bar shows one tab per child.
  `overlay` stays bare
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
    plan[plan:<br/>windows, containers, style]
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
  `*style*`, once per arrange. It insets tiles, applies reserves, and
  publishes the style it used in the plan (DEC-036, DEC-041).
- **plan → desired-chrome.** `desired-chrome` reads the stored plan and
  nothing else about layout. It returns *chrome items*: each has a key,
  an *origin*, a size and a *picture*, a list of fill and text steps
  (DEC-041).
- **live → chrome-operations.** `chrome-operations` compares the items
  on screen with the desired ones and returns destroy, create and
  update operations (DEC-043, DEC-051).
- **applier → live.** Three functions of the applier, in
  `src/wm/chrome.lisp`, write the live table, and nothing else does:
  `apply-chrome` (its operations write through `record-chrome` and
  `unmap-chrome`), `destroy-window-chrome` and `destroy-all-chrome`.
  A chrome-surface carries its item from creation, but only
  `record-chrome` claims the item in the live table, after the commit. `destroy-window-chrome` removes a window's keys as it
  destroys their surfaces. `destroy-all-chrome` empties the table at
  teardown.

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
| ring | One band of a window's border: a width, a focused colour (the window is focused) and an unfocused colour. |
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
| container entry | A container's entry in the plan: its rect, its reserve, whether it is visible, and its active child. |
| reserve | Space a rule takes from its container's rect before the children are laid out. Only `tabbed` reserves any. |
| tab bar | The chrome drawn for a visible `tabbed` container. It is the container's reserve, moved in by the gap share so that it lines up with the border boxes below it. |
| tab | One cell of a tab bar; one per child. |

Chrome:

| term | meaning |
|---|---|
| chrome item | One surface's worth of chrome as a value: a key, an origin, a width, a height and a picture. |
| picture | What a chrome item shows: a list of `(:fill …)` and `(:text …)` steps. |
| origin | Where a chrome item sits: at an offset from a window, or at a screen position. |
| ring strip | One of the four chrome items that draw a window's rings: top, bottom, left, right. |
| live chrome | The chrome items that are on screen now, held by the applier. |
| desired chrome | The chrome items the stored plan asks for. |

Two words are close and mean different things. A **reserve** is space
in the layout; a tab bar is drawn over it. A **strip** is always a ring
strip: a chrome item along one edge of a window.

<!-- doctrine:section sec-03 -->
## Style

L1, `src/model/style.lisp` (new). Decisions: DEC-037, DEC-038, DEC-040,
DEC-047.

A style is one immutable value. It is the evaluator's fourth input and
the only source of chrome sizes, colours and fonts.

```lisp
(defstruct ring
  (width 0)            ; pixels, a non-negative integer
  (focused 0)          ; colour when the window is focused
  (unfocused 0)        ; colour otherwise
  (reserved-p t))      ; takes space from the window

(defstruct style
  (inner-gap 0)        ; pixels between neighbouring border boxes
  (padding '(0 0 0 0)) ; top right bottom left; each may be negative
  (rings '())          ; a window's rings, innermost first
  (bar-height 0)       ; height of a tabbed container's reserve
  (tab-focused nil)    ; (fill text): the active child's tab in the container holding the focus
  (tab-active nil)     ; (fill text): the active child's tab in any other container
  (tab-inactive nil)   ; (fill text): every other tab
  (font-family nil)    ; a string, as fontconfig knows it
  (font-size 0))       ; pixels
```

`(make-style)` is the **zero style**: no gap, no padding, no rings, no
bar. For a tree that uses only the rules that exist before this slice, a
plan evaluated with it has the window entries today's evaluator gives.
That is the regression guard for every existing layout test (DEC-037).
`tabbed` is outside that guard: its `:bar-height` param reserves space
under any style.

**A style cannot change after it is made.** Every slot is read-only,
and `make-ring`, `make-style` and `style-with` are the only ways to get
a ring or a style. Each one checks its values and copies every list and
string it is given, as `container` copies its children. The readers
return the stored values, which are shared with the style and must not
be modified. So a caller that later changes a list it passed in does
not change the style, and the style a plan publishes is the style the
plan was evaluated with.

**Ring order.** Rings are listed innermost first, and every reserved
ring comes before every unreserved one. A list with a reserved ring
after an unreserved one is rejected: the reserved ring would lie outside
the border box.

**Value formats** (agent's proposal; no decision fixes them):

- **A colour** is stored as an integer `#xRRGGBBAA`, which compares
  with `eql`. Alpha 0 is transparent. Where a colour is given, three
  forms are accepted (the second and third: user, 2026-12-04):

  | form | example | alpha |
  |---|---|---|
  | integer `#xRRGGBBAA` | `#xd79921ff` | as given |
  | string `"#rrggbb"` | `"#d79921"` | `ff` |
  | string `"#rrggbbaa"` | `"#d7992180"` | as given |

  The short form is a string because an integer cannot tell `#xRRGGBB`
  from an `#xRRGGBBAA` with leading zeros. Hex digits may be in either
  case. Any other value is an error.
- **A font** is a family string and a size in pixels. Weight and slant
  are not configurable; labels use the regular face.
- **Padding** is a list of four integers in the order top, right,
  bottom, left.

**Derived values.** Layout reads only the last two; colours, fonts and
unreserved rings never affect a rect (DEC-037).

```lisp
(colour designator) → integer                ; one of the three forms above, as #xRRGGBBAA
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
`reserved-p` false and a transparent unfocused colour (DEC-038). The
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
  reserve -->|reserve| centry[container entry]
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
(reserve params rect style) → (values reserve content)
```

`rect` is the container's rect **after rounding**: the integer rect its
container entry records. `reserve` and `content` are integer rects that
partition it. The evaluator calls the function before the rule, gives
the rule `content` in place of the container's rect, and records
`reserve` in the container entry. The rule then works in exact
rationals inside `content`, as today.

A reserve is a whole number of pixels because it is cut from an integer
rect. Were it cut from the exact rect, rounding could change its height:
a 1-pixel reserve from y = 100½ would round to rows 100–102, 2 pixels, and
one from y = 101½ to no rows at all. A container without a reserve is
not rounded first, so layouts without `tabbed` keep today's arithmetic.

A reserve is not inset. The tab bar is drawn moved in by the gap share
(§ Desired chrome), which is a drawing step and does not change the
layout.

Gaps do not use the reserve: a reserve per container would double the
gap wherever containers nest (DEC-036).

### `tabbed`

```lisp
(defun tabbed (children params rect active)
  (overlay children params rect active))

(defun tab-reserve (params rect style) …)   ; → (values reserve content)

(setf (rule-traits 'tabbed) (make-rule-traits :reserve 'tab-reserve))
```

`tabbed` places its children as `overlay` does and has `overlay`'s
traits plus the reserve (DEC-039). The reserve is the top of `rect`,
as high as the container's `:bar-height` param, or the style's bar
height when the param is unset. The bar height is therefore the exact
height of the reserve in pixels. A rect lower than that is all reserve:
the content has no height and the children are hidden.

`*rules*` becomes `(master-stack share-h share-v overlay tabbed)`, so
`cycle-rule` reaches it.

**Worked case.** The same area and style with a bar height of 20, root
`tabbed` holding `a` and `b`, `a` active:

| | rect |
|---|---|
| root container entry | x 0–1000, y 0–600 |
| reserve | x 0–1000, y 0–20 |
| tile of `a` and of `b` | x 0–1000, y 20–600 |
| border box of each | x 5–995, y 25–595 |
| window rect of each | x 8–992, y 28–592 |

`b` is hidden and has the same window rect as `a`.

### Invariants

- The zero style gives today's window entries, for trees without
  `tabbed`.
- A window rect with area, grown by its insets, is its tile. A tile too
  small for its insets gives a window rect without area, and growing
  that does not give the tile back; such a window is hidden and has no
  border box.
- Tiles are not changed by the style: in a tree of `share` rules they
  partition the padded area exactly, whatever the insets.
- Two windows with area whose tiles share an edge have border boxes
  exactly `i` apart across it.
- A reserve is exactly as high as the bar height, or as high as its
  container's rect when that is lower.
- Layout depends on the style only through the padding, the inner gap,
  the reserved ring width and the bar height.

<!-- doctrine:section sec-05 -->
## The plan

L1, `src/model/plan.lisp`. Decisions: DEC-035, DEC-041.

The plan stays the one published geometry (ADR-004 §6). It becomes a
struct with three parts.

```lisp
(defstruct plan
  (windows '())     ; ((window . placement) ...) in tree order: today's alist
  (containers '())  ; one container entry per container with children, in tree pre-order
  (style nil))      ; the style the plan was evaluated with

(defstruct container-entry
  container       ; the container, for its rule, params and children
  rect            ; its rect, rounded edge by edge like a tile
  reserve         ; its reserve, rounded, or nil
  visible-p       ; inherited: its parent is visible and placed it visible
  active)         ; its active child
```

Every slot is read-only. `(make-plan)` is the **empty plan**: no
window entries, no container entries, no style. It yields no operations
and no chrome.

```
tabbed                    plan-windows     a → (8 28 984 564) visible
 ├─ a                                      b → (8 28 984 564) hidden
 └─ b                     plan-containers  #<container-entry tabbed,
                                             rect (0 0 1000 600),
                                             reserve (0 0 1000 20),
                                             visible, active a>
                          plan-style       the style of § Layout's worked case
```

- **A container entry's container is not an identity.** Edits replace
  containers, so the container in a container entry is good for reading
  that plan's tree and for nothing across plans (DEC-035). Chrome keys
  do not use it (§ Desired chrome).
- **Visibility is inherited**, for container entries as for window
  entries: a container entry is visible when its parent's entry is and
  its parent's rule placed it visible. The root's entry is visible.
- **The active child** is the one the evaluator passed to the rule,
  chosen by the primary seat's focus history, as today.
- **An empty container has no container entry.** Its rule and its
  reserve are not called, as today. Only the root can be empty, so an
  empty desktop shows no tab bar. (Agent's choice; DEC-035 says only "root included".)
- **No partial plan.** A rule or a reserve whose result cannot be used
  signals `invalid-placements`; `evaluate-cell` then answers the empty
  plan, as today. A reserve's result is checked like a rule's: two
  rects that are sendable and lie in the container's rect.
- **The style in the plan** is what chrome reads. A style change between
  an arrange and the next render cannot draw new widths around old
  rects (DEC-041).

### Readers

Every reader of the plan changes an accessor and nothing else.

| reader | reads |
|---|---|
| `plan-placement`, `arrange-operations`, `render-operations`, `plan-neighbour` | `plan-windows` |
| `desired-chrome` | all three parts |
| `evaluate-cell`, `replan`, `cell-remove-windows`, `make-cell` | answer or store `(make-plan)` where they have `'()` today |

`render` remains the stored plan's only production reader (DEC-032).
`desired-chrome` is called from `render` with the stored plan, never
with a fresh one.

The slot is named `containers`, as DEC-035 words it. Its elements are
container entries, not containers.

<!-- doctrine:section sec-06 -->
## Desired chrome

L1, `src/model/chrome.lisp` (new). Decisions: DEC-040, DEC-041, DEC-042,
DEC-050. The user chose the bar's lower edge on 2026-12-04 (below).

```lisp
(desired-chrome plan size-of label-of focused) → chrome items
;; = (append (ring-strips plan size-of focused)
;;           (tab-bars plan label-of focused))

(defstruct chrome-item key origin width height picture)
```

`size-of` maps a window to the size it reported, as for
`render-operations`. `label-of` maps a window to its label, a string
(§ Windows). `focused` is the primary seat's focus. The function is
pure and reads the layout only from the plan.

### Items are plain values

| part | form | example |
|---|---|---|
| key | `(:ring window edge)` or `(:bar n)` | `(:ring #<window> :top)` |
| origin | `(:window window dx dy)` or `(:screen x y)` | `(:screen 5 5)` |
| width, height | positive integers | `990`, `22` |
| picture | a list of steps, painted in order | below |

```lisp
(:fill x y width height colour)
(:text string x y width height colour family size)
```

Step coordinates are integers relative to the chrome item's top-left
corner.
A `:text` step draws `string` on one line, starting at the left of its
rect, centred vertically, and clipped to the rect.

Chrome items hold only symbols, integers, strings and windows, so two
items are the same when their parts are `equal`. `equal` compares
strings with case and windows by identity, which is what redraw detection needs
(DEC-041's note). An item with no area is never returned.

### Ring strips

Every window entry whose rect has area gets four ring strips, visible
or not. River hides a hidden window's decorations with it (DEC-043).

Let `T` be the sum of all ring widths, reserved or not. The **ring
box** is the window rect grown by `T`; when no ring is unreserved it is
the border box. Reserved rings come first in a style (§ Style), so the
reserved rings fill the border box exactly and the unreserved ones lie
outside it. The strips tile the ring box around the window rect:

```
   ┌──────────────── top: full width, T high ─────────────────┐
   ├──────┬───────────────────────────────────────────┬───────┤
   │ left │              window rect                  │ right │
   │  T   │                                           │   T   │
   ├──────┴───────────────────────────────────────────┴───────┤
   └─────────────── bottom: full width, T high ───────────────┘
```

- **Picture.** Each ring that crosses the strip paints its band at its
  distance from the window, in the ring's focused colour when the
  window is `focused`, else its unfocused colour. The top and bottom
  strips span the corners (DEC-038), so in them a ring is a run along
  the strip and a leg at each end: up to three `:fill`s. In a left or
  right strip it is one `:fill`. A ring with
  zero width or a transparent colour gives no step. With `T` = 0 a
  window has no strips.
- **Origin.** A decoration is placed by an offset from the window's
  top-left corner, and the window is centred in its rect by the size it
  reported (`align`). The strip must sit on the planned ring box, so its
  offset is the strip's planned position minus the window's actual
  position. That is the only use of `size-of` (DEC-050).

  ```
  offset of the top strip = (−T − cx, −T − cy)
  where (cx, cy) is how far align moves the window inside its rect
  ```

  A client that took the proposed size has `cx` = `cy` = 0. A smaller
  one is centred and its rings stay on the planned box, with a band of
  background between ring and window. A client resize changes origins
  only, so it costs moves and no redraw.

### Tab bars

Every container entry that is visible and has a reserve with area gets
one tab bar, when the bar has area. Let `before` and `after` be the gap shares, `r`
the width of the innermost ring (the **inner ring**) and `O` the
reserved ring width outside it (the **outer band**; 2 in the default
style).

**Rect.** The bar is the reserve moved in by the gap shares on its
left, top and right, and extended at the bottom to the top of the
inner ring of the windows below:

```
x: reserve left + before   to   reserve right − after
y: reserve top + before    to   reserve bottom + before + O,
                                but no lower than container bottom − after
```

The bar never leaves its container's rect inset by the gap shares, so
it cannot reach a sibling of that container. In a container only as
high as its reserve, the bar is the reserve inset on all four sides,
and there is no outer band.

**The lower edge** (user, 2026-12-04). The bar is a plain rectangle. It
takes the outer band along its whole width, also over a gap between two
windows below it; there its lower edge has no line. The picture does
not depend on what is under the bar.

**What is under a bar gives way.** Only a bar's own descendants give
way to it: the windows and the bars of the `tabbed` containers inside
the bar's container. A placed bar's **lower edge** is the first row below
its box. A descendant starts painting at the lowest lower edge among the
enclosing bars whose boxes reach below its first painted row (DEC-224,
ISS-006). A window clips its top strip at that row. A nested bar starts
there and clips its upper rings. Use the placed box of each enclosing bar,
including a bar that has itself dropped. The enclosing bars together cover
the rows removed by the cut (ASM-005). When the top lies on the **seam**
at `reserve bottom + before`, one inner-ring line separates the two
(DEC-040). With a zero-width inner ring (`r` = 0) nothing separates
them: a ring with zero width draws nothing. The test reads only the plan: descent from the containers in the
container entries, and position from the rects. A window outside the
container never gives way, even when its border box happens to start on
the same row.

**Picture**, outside in:

1. The outer rings along the top, left and right edges, in their
   focused colours when the bar's container holds `focused`, else their
   unfocused colours.
2. The inner ring along the top, left and right, inside them.
3. One tab per child, in child order, sharing the remaining width
   equally. Tab `k` of `n` spans from `⌊k·w/n⌋` to `⌊(k+1)·w/n⌋`. Each
   tab but the first gives its first `r` columns to a separator in the
   inner ring's colour.
4. Each tab is a `:fill` in its state's fill colour and a `:text` of
   its label in its state's text colour, in the style's font. The text
   rect is the tab inset by half the font size on the left and right
   (agent's choice: the style has no slot for it).

| tab state | when | style slot |
|---|---|---|
| focused | the container's active child, and the container holds `focused` | `tab-focused` |
| active | the container's active child otherwise | `tab-active` |
| inactive | every other child | `tab-inactive` |

**Labels.**

```lisp
(tab-label child plan label-of) → string
```

- A window child's label is `(label-of window)`.
- A container child's label is the label of its **active descendant**:
  follow each container's active child, read from that container's
  entry in this plan, until a window is reached. When the container
  holds `N` other windows, ` +N` follows.

A bar is drawn for one tab too (REQ-025 criterion 3).

### Keys

- A ring strip's key is `(:ring window edge)`. A window is a stable
  identity.
- A tab bar's key is `(:bar n)`: it is the `n`-th bar returned, counting
  from 0 in the order of the container entries (DEC-042). Containers
  have no identity across edits (IMP-029). The key cannot make chrome
  wrong, because a chrome item is a complete value; it only decides how
  much an edit redraws.

### Worked example

Area 1000 × 600, no padding, `i` = 10, an inner ring of 1 and an outer
ring of 2 (`r` = 1, `O` = 2, `T` = 3), bar height 20. `a` is focused.

```
tabbed
 ├─ share-h       ← active child
 │   ├─ a
 │   └─ b
 └─ c             ← hidden tab
```

| | x | y |
|---|---|---|
| reserve | 0–1000 | 0–20 |
| tab bar `(:bar 0)` | 5–995 | 5–27 |
| border box of `a` | 5–495 | 25–595 |
| border box of `b` | 505–995 | 25–595 |
| window rect of `a` | 8–492 | 28–592 |
| border box of `c` (hidden) | 5–995 | 25–595 |

```
y=5   ┏━━━━━━━━━━━━━━━━━━━━━━━━━━┯━━━━━━━━━━━━━━━━━━━━━━━━━━┓
      ┃ title of a +1            │ title of c               ┃  tab bar
y=25  ┃· · · · · · · · · · · · · · · · · · · · · · · · · · ·┃  outer band: bar
y=27  ┠────────────────────────┐   ┌────────────────────────┨  inner rings of a, b
y=28  ┃ a                      │gap│ b                      ┃
```

- The bar has two tabs. The first is in the focused state and reads
  `a`'s label and ` +1`; the second is inactive and reads `c`'s label.
- `a`, `b` and `c` each have a border box top at y = 25, which is the
  reserve bottom (20) plus `before` (5), so all three give way: their top
  strips draw only the inner ring, on row 27. Rows 25 and 26 belong to
  the bar.
- `a`'s outer ring on columns 5–6 continues the bar's. The bar's left
  outer ring covers those columns from y = 5 to 27, `a`'s top strip
  paints the ring's leg on row 27, and `a`'s left strip runs from
  y = 28 down. The outline is continuous.
- The right outer ring of `a` and the left outer ring of `b` start at
  y = 27, below the bar. Over the gap (x 495–505) the bar ends at y = 27
  with no line.
- Bottom, left and right strips of every window are complete.

**Nested bars.** Were `c` a `tabbed` container and the active child, its
container entry would have the rect x 0–1000, y 20–600 and a reserve at
y 20–40. Its bar's planned top is 25, on the first bar's
`reserve bottom + before`, so it
gives way: it spans y 27–47 and draws no outer rings on its top. The
two bars meet at y = 27 with one inner-ring line between them.

<!-- doctrine:section sec-07 -->
## Reconcile

L1, `src/model/chrome.lisp`. Decisions: DEC-043, DEC-051.

```lisp
(chrome-operations live desired) → operations
```

`live` and `desired` are lists of chrome items; `live` holds the items
as they were last put on screen. The function is pure, as
`binding-operations` is for key bindings. It matches items by key.

| the key is | and | operation |
|---|---|---|
| live, not desired | | `(:destroy key)` |
| desired, not live | | `(:create item)` |
| both | width, height or picture differs | `(:draw item)` |
| both | only the origin differs | `(:move item)` |
| both | nothing differs | none |

The result lists the destroys in `live`'s order, then the creates, the
moves and the draws, each in `desired`'s order.

- **A draw carries the origin too.** `(:draw item)` means: make the
  surface show this chrome item at this item's origin. The applier
  never moves a surface without its new content (DEC-051). `:move` is
  for an item whose content is already right.
- **There is no hide.** A hidden window keeps its strips desired and
  live, and river hides them. A tab bar of a container that is no
  longer visible is not desired; the later bars take lower ordinals, so the
  count of bar surfaces falls by one and the rest are redrawn or moved
  (DEC-042, DEC-043).

**What common changes cost.**

| change | operations |
|---|---|
| focus moves from `a` to `b` | draws for the strips of `a` and `b`; a draw for each bar whose focused state changed |
| tab switch in one `tabbed` container | one draw for its bar; draws for the strips of the two windows whose focus colour changed; no create, no destroy |
| a client takes a size other than the proposed one | four moves |
| a window's title changes | one draw per bar that shows it |
| a window closes | four destroys; draws or moves where rects changed |
| a `tabbed` container appears before another in tree order | one create; a draw for each later bar; draws or moves for the strips of the windows whose rects changed, as when a window closes |
| nothing changed | none |

<!-- doctrine:section sec-08 -->
## Drawing and the render sequence

Decisions: DEC-044, DEC-045, DEC-051. L0: `src/foreign/cairo.lisp`,
`src/foreign/shm.lisp` (new). L2: `src/wm/paint.lisp`,
`src/wm/chrome.lisp` (new).

```mermaid
flowchart LR
  subgraph L1
    item[chrome item]
  end
  subgraph L2
    paint[paint.lisp:<br/>picture → pixels]
    chrome[chrome.lisp:<br/>surfaces, buffers, live table]
  end
  subgraph L0
    cairo[cairo bindings]
    shm[shared-memory bindings]
  end
  item --> chrome
  chrome --> paint --> cairo
  chrome --> shm
  chrome --> river[(river, wl_shm, wl_compositor)]
```

### Bindings (L0)

Thin, as `xkb.lisp` is: foreign functions and constants, no policy.

- **cairo:** an image surface over caller-owned memory (ARGB32), a
  context, source colour, rectangle, fill, clip, save and restore, the
  toy text calls (select font face, set size, font extents, move, show
  text), flush and destroy, and the status of a surface and of a
  context.
- **shared memory:** `memfd_create`, `ftruncate`, `mmap`, `munmap`,
  `close`.

The known traps apply (mem.pattern.cffi.binding-footguns): `ftruncate`
is a locked CL symbol, CFFI's `:double` refuses integers, and a struct's
default constructor collides with a same-named function.

### The painter (L2, no Wayland)

```lisp
(paint picture pointer width height)
;; Clear WIDTH × HEIGHT ARGB32 pixels at POINTER to transparent, then
;; paint PICTURE's steps in order.
```

`paint` is the one interpreter of pictures. It knows `:fill` and `:text`
and signals an error for any other step. It creates and destroys its
cairo objects itself, also when a step fails.

**Cairo reports failure as a status, not as a null pointer.** An image
surface that cairo refuses, for example one wider than cairo's limit,
comes back as a usable-looking object in an error state, and drawing on
it does nothing. `paint` therefore reads the surface's status after
creating it, and the context's status after creating it and again after
the last step, and signals an error unless each is success. A context's
error is sticky, so the last check covers every step. It can be tested against
plain foreign memory with no compositor (DEC-048).

Text uses cairo's toy API: the family and size from the step, the
regular face, the baseline placed so that the font's ascent and descent
are centred in the rect, clipped to the rect. There is no ellipsis and
no fallback font.

### State

All of it belongs to the WM thread (ADR-002).

```lisp
;; wm gains
compositor   ; the wl_compositor global
shm          ; the wl_shm global
chrome       ; key → chrome-surface, an EQUAL hash table: the live table

(defstruct chrome-surface
  item          ; the chrome item it shows: what chrome-operations sees as live
  surface       ; wl_surface
  role          ; river_decoration_v1 or river_shell_surface_v1
  node          ; river_node_v1 of a shell surface, else nil
  buffer        ; the buffer it shows
  retired)      ; replaced buffers river has not released yet

;; wm also gains
unmapped     ; chrome-surfaces taken off screen, to be destroyed in the next render

(defstruct buffer proxy pool fd pointer size released-p)
```

A ring strip is a `get_decoration_above` surface of its window. A tab
bar is a shell surface with a node. `session` binds `wl_compositor` and
`wl_shm` at connect and destroys them at teardown, after
`destroy-all-chrome` has destroyed the live chrome and the `unmapped`
list.

### Two steps: prepare, then emit

River ends the connection when a `sync_next_commit` is not followed by
a commit before `render_finish`. `render` always sends `render_finish`,
so an error between the two would end the session. The applier
therefore splits a draw (DEC-045):

```lisp
(prepare-buffer wm item) → buffer
;; Check the size, allocate shared memory, create the wl_buffer, paint
;; the item's picture. Fallible. Sends no rendering state. On failure
;; it frees what it allocated and signals.

(emit-buffer chrome-surface buffer width height)
;; attach, damage, sync_next_commit, commit: in that order, with
;; nothing else between. The only place sync_next_commit is sent.
;; With no BUFFER it sends wl_surface.attach with a null buffer, and no
;; damage. The null attach unmaps the surface when the commit takes
;; effect, and it replaces an attach left pending by a failed emit.
```

`prepare-buffer` checks the item's width and height before it allocates
or sends anything: positive integers, each within cairo's image limit,
with a stride and a byte size that fit the pool request's signed 32-bit
arguments.

`emit-buffer` checks its arguments before the first request. The sync
is the third request because the generated request wrappers do work of
their own, and only the commit may follow the sync.

### Applying operations

```lisp
(apply-chrome wm operations)
```

| operation | steps |
|---|---|
| `(:destroy key)` | unmap: emit with no buffer, a null attach; drop the key; put the surface on the `unmapped` list |
| `(:create item)` | prepare; create the surface and its role (a tab bar also gets an empty input region); place it; emit; record |
| `(:move item)` | place it; record the item |
| `(:draw item)` | prepare; place it; emit; retire the old buffer; record the item |

**Removal is in two steps.** River's protocol makes a surface commit
part of the frame only through `sync_next_commit`; the destroy requests
are not rendering state and may take effect at once. A surface destroyed
in a render sequence could therefore vanish one frame before the windows
move, which REQ-022 forbids. So a surface that is on screen is first
unmapped by a synced commit of a null attach, which takes effect with
the rest of the frame. Its objects and buffers are destroyed at the start of
the next render sequence's chrome step, when nothing shows them. If no
render follows, they wait, unmapped; teardown destroys them. A surface
that never committed a buffer is destroyed at once.

"Place" is `set_offset` for a `(:window …)` origin and `set_position` on
the node for a `(:screen …)` origin. "Record" (`record-chrome`) stores
the item in the live table, and happens last: the table never claims
content that was not committed. A created chrome-surface holds its item
from creation; holding it is not a claim.

**Failure** (REQ-021, DEC-051). Each operation runs under its own
handler. **Ownership passes at the commit.** Until `emit-buffer`
returns, the operation owns what it made: the new buffer, and for a
create the new surface. Nothing else refers to them. When `emit-buffer`
returns, the applier at once makes the new buffer the surface's current
buffer and, for a draw, puts the old one on the retired list: slot
updates only, which cannot fail. Only then is a retired buffer that river
has already released freed. From then on the surface owns its
buffers, current and retired, and destroying the surface frees them all.

When an operation fails, the applier warns and cleans up by which side
of the commit it stood:

| failed operation | cleanup |
|---|---|
| create, before the commit | destroy the new surface and its role at once, then free the new buffer. The surface never committed a buffer, so it was never on screen; destroying it discards an attach that was pending. |
| draw, before the commit | remove the live item; then free the new buffer |
| create or draw, after the commit | unmap the surface and put it on the `unmapped` list, as in the removal above; a draw's key also leaves the live table. The surface owns the new buffer and, for a draw, the retired old one; the next render destroys the surface and them with it. |
| move | remove the live item |

"Before the commit" means `emit-buffer` did not return. A failure inside
it after the commit request went out is handled as before the commit,
which is still safe: a create's surface was not on screen before this
frame, and a draw's surface is unmapped by the later commit either way.
Freeing a buffer clears each handle as it releases it, so a free that
fails part way is finished by the next one and nothing is released
twice.

"Remove the live item" is the two-step removal above: an emit with no
buffer, whose null attach also replaces an attach left pending by the
failed emit,
then the `unmapped` list; the key leaves the live table. If that emit
fails too, the surface is destroyed at once. It may then vanish one
frame early, which is better than a stale item or a lost session. Other
operations proceed. The item is then absent, never stale or misplaced.
The next render finds it desired and not live, and creates it. orrery
does not request that render: in an idle session a failed item stays
absent until something else causes a manage sequence. A fault that
persists warns on every render.

### Buffer ownership

Each draw paints a fresh buffer. A buffer is destroyed when it is no
longer shown and river no longer reads it (DEC-044).

```mermaid
stateDiagram-v2
  [*] --> prepared: prepare-buffer
  prepared --> current: emit-buffer
  prepared --> [*]: the operation fails (freed once nothing is pending on it)
  current --> retired: a newer buffer is emitted
  current --> [*]: its surface is destroyed
  retired --> [*]: river sends release
  retired --> [*]: its surface is destroyed
```

- **Release while current.** River may release a buffer it still shows,
  once it has copied the pixels. The handler sets `released-p`. When
  that buffer is later replaced it is retired and then freed at once,
  without waiting for a release (§ Applying operations, failure).
- **Release of a retired buffer** frees it and removes it from its
  surface's retired list.
- **A surface destroyed before a release.** The surface is destroyed
  first, then every buffer it holds, current and retired, released or
  not. No surface can show them any more. A release that arrives
  afterwards finds no buffer and is ignored. (Inference from the
  protocol text, not observed: wl_shm lets a client destroy a buffer and
  unmap its side of the pool at any time; the server keeps its own
  mapping while it needs one.)
- **A prepared buffer that never commits** may still have been attached:
  `emit-buffer` attaches first, and an attach is pending surface state
  until a commit. Such a buffer is freed only after the pending attach
  is gone, because its surface was destroyed or a later attach replaced
  it (§ Applying operations, failure). River never showed it.

Freeing a buffer destroys the wl_buffer and the pool, unmaps the memory
and closes the descriptor. The release handler is a one-line adapter in
`river.lisp` that calls `release-buffer` in `chrome.lisp`.

### The render sequence

```mermaid
sequenceDiagram
  participant R as river
  participant W as render
  participant M as model (pure)
  R->>W: render_start
  W->>M: render-operations (stored plan)
  W->>R: show, hide, position, top
  W->>M: desired-chrome (stored plan), chrome-operations (live, desired)
  W->>R: destroy the surfaces unmapped in the last render
  W->>R: chrome: unmaps, creates, moves, draws
  W->>R: place_top for each live tab bar, in key order
  W->>R: render_finish
  Note over R: windows and chrome change in one frame
```

1. The window operations, as today.
2. The surfaces on the `unmapped` list are destroyed. Then the chrome
   operations, in the order `chrome-operations` gives them.
3. Every live tab bar is placed on top, in key order.

**Stacking** (agent's proposal). From the bottom: windows, with the
focused window above the others, each with its ring strips directly
above it; then the tab bars, above every window. A window that overflows
its tile then passes under a bar and leaves it readable. The pixels ring
strips and bars paint do not overlap, by construction. Step 3 is sent every render,
because `(:top focused)` is.

**Closed windows.** In the manage sequence, `reap-closed-windows` calls
`destroy-window-chrome` before it destroys the window's own objects.
`destroy-window-chrome` destroys the window's ring strips without
unmapping them first: river has already taken the window and its
decorations off screen. As it destroys each surface, it removes that
key from the live table. The next render then has nothing live for that
window.

**Tab bars and the pointer.** A bar is display only in this slice, so
it is created with an empty input region, as the prototype's selection
frame was. Pointer and touch events pass to what is below, also where a
bar covers a window that overflows its tile. Clicking tabs later means
giving the bar an input region again.

<!-- doctrine:section sec-09 -->
## Windows and configuration

Decisions: DEC-040, DEC-046, DEC-047.

### Titles and app ids

```lisp
;; src/wm/wm.lisp: window gains
(title nil)     ; the last title river sent: a string or nil
(app-id nil)    ; the last app id river sent: a string or nil

(window-label window) → string
;; the title; without one, the app id; without either, ""
```

`river.lisp` gains one-line adapters for `river_window_v1.title` and
`app_id`. River follows each with a manage sequence, so a new title
reaches the bar without a request from orrery. River allows a null
title; the label then falls back as above (agent's proposal).

`render` passes `window-label` to `desired-chrome`, as it passes
`window-size`.

### Server-side decoration

`adopt-new-windows` sends `use_ssd` once for every new window, beside
`set_tiled`. `decoration_hint` is not read. A client that supports only
client-side decoration keeps its title bar, with rings around it: an
accepted risk (DEC-046).

### `*style*` and `set-style`

```lisp
;; src/wm/cell.lisp, beside *rules*
(defvar *style* (default-style))

;; src/wm/wm.lisp
(plan-inputs wm) → (values area history style)   ; style is *style*

;; src/model/style.lisp
(style-with style &rest changes) → style
;; A copy of STYLE with the slots named by the keyword arguments
;; replaced. Signals an error, and returns nothing, when a value is
;; not valid for its slot.

;; src/commands/commands.lisp
(set-style &rest changes) → style
```

`plan-inputs` remains the only place that chooses an evaluation's
inputs, so `arrange` and `fresh-plan` cannot disagree on the style.

`set-style` takes the style's slot names as keywords:

```lisp
(set-style :inner-gap 12 :padding '(6 6 6 6))
(set-style :rings (list (make-ring :width 1 :focused "#928374" :unfocused "#3c3836")
                        (make-ring :width 2 :focused #xd79921ff :unfocused "#28282880")))
```

It first checks the changes in the caller's thread, by applying them to
the zero style; validity depends on each value alone. So an invalid
value is an error at the REPL and nothing is posted. It then applies the
same changes to the current style **on the WM thread**, as `bind`
updates a keymap (`update-keymap`). Two calls from two threads are thus
merged one after the other, and neither is lost. While orrery runs, it stores the copy on the WM thread
and the manage sequence that carries the call arranges with it, so the
change shows at once. Before orrery runs it only stores the copy, so an
init file uses the same call.

A plain `setf` of `*style*` takes effect at the next manage sequence. A
value that is not a valid style makes the evaluation fail; `arrange`
then warns and stores the empty plan, as for a failing rule.

`*style*`, `set-style`, `make-style`, `make-ring`, the style readers
and `tabbed` join the facade's exports. The README gains a section on
configuration.

<!-- doctrine:section sec-10 -->
## Verification

Decision: DEC-048. Four levels; most of the slice is checked without a
compositor (REQ-024).

**No test depends on the default style.** Every test builds its own
style with a test helper; none reads `*style*`, `default-style` or
their values. Editing the default style must break no test.

### Helpers

- `test-style`: builds a style from keywords, with short ring forms.
- `plan-literal` and `is-plan` gain a container entries part and
  compare the style.
- `chrome-literal` and `is-chrome`: chrome items as readable forms, with
  windows named as in tree literals.
- `painted`: paints a picture into foreign memory and answers a
  function from (x, y) to a colour.

### Pure tests (L1)

| subject | cases |
|---|---|
| leaf step | insets for even and odd gaps; reserved rings; an inset larger than the tile hides the window; a hidden tab has the visible tab's rect |
| padding | positive, zero, negative; a negative padding that cancels the gap share |
| reserve | `tabbed` reserve and content; the `:bar-height` param overrides the style, also under the zero style; a rect lower than the bar; a container whose exact rect starts at y = 100½ and one at 101½ each reserve exactly the bar height; an invalid reserve result gives the empty plan |
| style values | the three colour forms give one integer; a malformed colour signals; a reserved ring after an unreserved one signals; changing a list after passing it to `make-style` or `style-with` leaves the style as it was |
| container entries | pre-order; rects; inherited visibility; active child; no container entry for an empty root |
| ring strips | sizes and pictures for one and several rings; focused and unfocused colours; a transparent or zero-width ring gives no step; a hidden window with area has strips, a zero-area window has none; offsets for a client that took a smaller size |
| tab bars | rect from the reserve; a `tabbed` pane only as high as its reserve, above a sibling: the bar stays inside its container's rect and the sibling's top strip is complete; no bar for a reserve without area; one, two and three tabs; the three states; labels of window and container children, with ` +N`; an empty label; a bar for one tab; no bar for a hidden container |
| giving way | the worked example of § Desired chrome, value for value; nested bars; a window outside the bar's container whose border box starts on the bar's seam row does not give way |
| keys | bar ordinals follow the order of the container entries |
| `chrome-operations` | each row of § Reconcile's first table; order of the result; a title that changes only in case gives a draw |
| `style-with` | each slot; an invalid value signals and returns nothing |
| `set-style` | two changes to different slots, queued before the WM thread runs either, both take effect |

### Properties

- **Zero style.** For generated trees without `tabbed`, the window
  entries under the zero style equal those of the evaluator before this
  slice. The existing plan properties run under the zero style
  unchanged.
- **Partition.** For generated `share` trees and styles, the window
  entries under the style pair up with those of the zero style
  evaluated **in the padded area**: that zero-style rect is the tile.
  (The zero style has no padding, so the reference must be given the
  area already inset.) Each styled window rect with area, grown
  by its insets, equals its tile; each without area belongs to a tile
  too small for the insets. The tiles partition the padded area.
- **Gap.** For generated `share` trees and styles, any two windows with
  area whose tiles share an edge have border boxes exactly the inner
  gap apart across it.
- **Tab switch.** For a generated tree with `tabbed` containers,
  changing the focus history changes no `:propose` operation.
- **No overlap.** For generated trees and styles without unreserved
  rings, where every client took the proposed size, no two `:fill`
  steps of different visible items cover the same screen pixel.
- **Reconcile converges.** `(chrome-operations desired desired)` is
  empty; applying the operations for `(live, desired)` to `live` as
  values gives `desired`.

### Painter tests

`paint` into foreign memory, then read pixels: a fill colours exactly
its rect; later steps cover earlier ones; pixels outside every step are
transparent; a text step changes pixels inside its rect and none
outside it; an unknown step signals; a size cairo refuses signals and
is not reported as painted. These tests need cairo and the
pinned font, which the dev shell provides, and no compositor.

### Headless river test (one)

Gaps and a `tabbed` container holding a nested container, driven
through tab switches and tree edits. It must witness chrome on the real
connection, since a session that survives with no chrome would
otherwise pass:

1. After the first render the live table holds the expected keys.
2. A tab switch replaces a bar's buffer, and river then **releases the
   replaced buffer**. The release is the witness: river sends it only
   for a buffer that was attached and committed.
3. A failure is injected once at each of four points: in
   `prepare-buffer`; after the attach inside `emit-buffer` on a create;
   after the attach inside `emit-buffer` on a redraw; after
   `emit-buffer` returns on a redraw. Each time the chrome item is
   absent from the live table, the WM warns and stays connected. A live surface is
   unmapped in that render and destroyed in the next; river accepts
   both, for a decoration and for a shell surface. The test observes the
   requests orrery sends and checks that every object the failed
   operation made is destroyed: the wl_buffer, and on the create the
   surface and its role, in that render; after the commit, the surface
   in the next render and both its buffers by then. Absence and a later recreate do
   not show this: a create that leaked its surface would pass them.
4. A later render creates the item again. The test notes that item's
   buffer, switches tabs so that it is replaced, and waits for the
   release of **that buffer**.

Stubbing out `emit-buffer` must fail the test at step 2. This test is
the REQ-021 evidence for chrome.

Not tested: that a removed surface and the window positions change in
the same frame. That needs a frame captured while `render_finish` is
held back, which DEC-048 ruled out with stored screenshots. The claim
rests on the protocol text for `sync_next_commit`.

### Human check (one)

A live session with the default style: gaps and rings look even; the
focused window is distinct; no client title bar on a client that
supports server-side decoration; a tab bar with readable labels; nested
bars meet with one line; a tab switch resizes nothing.

### Gates

`just` test and lint green with zero warnings (POL-001). The layer
check passes with the new files: `style.lisp` and `chrome.lisp` in the
model use nothing above L0; `paint.lisp` names no Wayland symbol.

<!-- doctrine:section sec-11 -->
## Code impact

| Path | Change |
|---|---|
| `src/model/style.lisp` | new: `ring`, `style`, `colour`, `gap-shares`, `reserved-width`, `style-with` |
| `src/model/geometry.lisp` | add `inset-rect` |
| `src/model/rule.lisp` | `rule-traits` gains `reserve`; add a reader for it |
| `src/model/builtin-rules.lisp` | add `tabbed`, `tab-reserve` and the `tabbed` traits |
| `src/model/plan.lisp` | `plan` and `container-entry` structs; `evaluate` takes a style, insets the area, applies reserves, collects container entries; `leaf-placement` insets; add `border-box`; the readers use `plan-windows` |
| `src/model/direction.lisp` | `plan-neighbour` reads `plan-windows` |
| `src/model/chrome.lisp` | new: `chrome-item`, `desired-chrome`, `ring-strips`, `tab-bars`, `tab-label`, `chrome-operations` |
| `src/foreign/cairo.lisp`, `src/foreign/shm.lisp` | new: the bindings |
| `src/wm/paint.lisp` | new: `paint` |
| `src/wm/chrome.lisp` | new: `chrome-surface`, `buffer`, `prepare-buffer`, `emit-buffer`, `apply-chrome`, `release-buffer`, `destroy-window-chrome`, `destroy-all-chrome`; the last two and `apply-chrome` (through `record-chrome` and `unmap-chrome`) are the only writers of the live table |
| `src/wm/cell.lisp` | `*style*`, `default-style`; `tabbed` joins `*rules*`; the empty plan where `'()` stood; `evaluate-cell` and `replan` take a style |
| `src/wm/wm.lisp` | `window` gains `title` and `app-id`; `window-label`; `wm` gains `compositor`, `shm`, `chrome`, `unmapped`; `plan-inputs` answers the style; `use_ssd` at adoption; `reap-closed-windows` calls `destroy-window-chrome` first; `render` applies chrome and restacks the bars |
| `src/river/river.lisp` | adapters for `title`, `app_id` and `wl_buffer.release` |
| `src/session/session.lisp` | bind `wl_compositor` and `wl_shm`; at teardown, `destroy-all-chrome`, then the globals |
| `src/commands/commands.lisp` | `set-style` |
| `src/packages.lisp`, `orrery.asd` | exports and components; the model loads `style` after `geometry`, and `chrome` after `plan` |
| `t/` | new files for style, chrome and the painter; `t/plan.lisp`, `t/rules.lisp`, `t/properties.lisp`, `t/cell.lisp`, `t/direction.lisp`, `t/tree-literal.lisp`, `t/fixtures.lisp`, `t/headless.lisp`, `t/layers.lisp` change as § Verification says |
| `justfile` | the `style-independence` recipe (§ Verification) |
| `README.md`, `.doctrine/project-orientation.md` | configuration, the `tabbed` rule, the file map, the restart below |

Unchanged: `src/model/tree.lisp`, `src/model/resize.lisp`,
`src/wm/seat.lisp`, `src/wm/bindings.lisp`, `src/session/keymaps.lisp`.

**Upgrading a running session.** The slice adds slots to `rule-traits`,
`window` and `cell`'s plan type. SBCL will not redefine a struct while
instances exist, so a session cannot be carried across this slice by a
reload. Start a fresh Lisp image once, as for SL-004.

### Governance

Binding and followed: ADR-002 (chrome state belongs to the WM thread;
`set-style` reaches it through a manage sequence), ADR-003 (layout,
desired chrome and reconcile are L1; the applier decides nothing),
ADR-004 (one published plan; chrome derives from it), ADR-005 (the plan
is per cell; titles are per window), POL-001, REQ-021 (met as
§ Drawing's failure rule; DEC-045 is the record), REQ-022 (chrome is
rendering state sent in the render sequence; removal is unmapped in
step with the frame), REQ-024.

**REQ-025 criterion 3 is not met as written** (user, 2026-12-04). It
allows a single-window container only when it is visibly one. A
`tabbed` container meets it: its bar is drawn for one tab. A bare
`overlay` that is left with one window does not: SL-004 keeps it, and it
has no bar (DEC-039). The user accepts that and the criterion is
revised; `overlay` is not made transparent.

Text this design makes stale. One revision is written at
reconciliation, once the code exists; until then this design is the
authority for the difference (DEC-049).

| record | revision |
|---|---|
| ADR-004 §2 | a rule may declare a `reserve` trait; a `tabbed` row; the evaluator takes a style and insets leaves; the `overlay` row is unchanged |
| ADR-004 §6 and CPT-004 | the plan is a struct of window entries, container entries and the style, against SL-004's revised text |
| REQ-025 criterion 3 | a single-window `overlay` container may remain without a visible sign; a `tabbed` one shows its one-tab bar |
| PRD-001 §2 | "an `overlay` container shows one child at a time under a tab bar": the bar belongs to `tabbed`; `overlay` has none (DEC-039) |

Dated notes already stand on DEC-025, DEC-035, DEC-036, DEC-038,
IDE-001 and IDE-004. REQ-021 is not revised.

### Open items

- **Agent's choices not fixed by a decision,** each cheap to change:
  the colour, font and padding formats and the default style's values
  (§ Style); the struct name `container-entry` and no container entry
  for an empty container (§ The plan); the label inset of half the font
  size (§ Desired chrome); tab bars stacked above every window (§ Drawing);
  the label of a window with no title (§ Windows).
- **Inference to confirm in the headless test:** river releases a
  replaced wl_shm buffer; a buffer may be destroyed right after its
  surface; a synced commit of a null attach unmaps a decoration, as the
  prototype saw it unmap a shell surface (§ Drawing).
- **Accepted risks:** clients with only client-side decoration keep
  their title bars (DEC-046). After a drawing fault a chrome item can stay
  absent in an idle session (DEC-051). A window larger than its tile
  overflows it, and its rings stay on the planned box (DEC-050).
- **Not handled:** output scale. Buffers are drawn at scale 1, as the
  layout works in logical pixels; on a scaled output chrome is
  upscaled by river. Not in the slice scope.
- **Later work this slice makes possible:** stable container ids as
  bar keys (IMP-029), tab stepping (IMP-032), clicks on tabs, selection
  and cursor markers (IDE-004, IDE-002), buffer reuse and single-pixel
  buffers as optimisations (DEC-038, DEC-044).

