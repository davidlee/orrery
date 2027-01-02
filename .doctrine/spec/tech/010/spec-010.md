# Chrome: what orrery draws

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

**Chrome** is what orrery draws itself: rings, borders, shadows, bars and outlines
(PRD-002). River draws the windows; orrery draws everything around them, each piece on
a Wayland surface of its own. This spec states how a plan becomes those surfaces, and
owns the **style**, the value that holds their sizes, colours and fonts.

It is a component of the WM process (SPEC-001). Everything here runs on the WM thread
(ADR-002), in the render sequence.

```
 plan of a tier (SPEC-002, SPEC-003)     style ── read from the plan only
        │
        ▼
 chrome-parts ──▶ desired items ──▶ chrome-operations ◀── live items
   (pure)          key, origin,        (pure)                 ▲
                   size, picture,         │ destroy, create,  │
                   press regions          ▼ move, draw        │
                                     apply-chrome ────────────┘
                                          │
                                     paint (cairo) ─▶ buffer ─▶ surface ─▶ river
        raise-operations (pure) ─────────────────────▶ stacking requests
```

**What this spec owns, and what it cites.**

| Subject | Owner |
|---|---|
| Items, pictures, keys, the reconcile, surfaces and buffers, the painter, drawn icons | this spec |
| Press regions: which parts of a bar take a press, and which one a press landed in | this spec |
| The style value: its slots, checks, fallbacks, derived styles, how `:classified` changes merge | this spec |
| Where bars, borders and gaps lie, and the space they take | SPEC-002 § Boxes, borders and gaps |
| The tiers, when the pad dim shows, the order in which styles are laid over each other | SPEC-003 |
| `set-style`, the public readers, undoing a style change | SPEC-005 |
| Whether a press still counts, and what it does | SPEC-006 § Presses on bars |
| Chrome's place in the render sequence; reporting a failure | SPEC-001 |

**Posture.** Retrospective: it describes what ships. Intended work is marked with its
backlog item.

## Structure

**Decide, then apply** (ADR-003). The model decides the whole look as data. The WM
layer carries it out and decides nothing about it.

| Layer | File | Holds |
|---|---|---|
| L1 | `src/model/style.lisp` | the style value |
| L1 | `src/model/icon.lisp` | drawn icons |
| L1 | `src/model/chrome.lisp` | desired items, press regions, the raise order, the reconcile |
| L2 | `src/wm/paint.lisp` | the painter: a picture to pixels; knows nothing of Wayland |
| L2 | `src/wm/chrome.lisp` | the applier: surfaces, buffers, roles |
| L0 | `src/foreign/cairo.lisp`, `shm.lisp` | thin bindings, with no policy |

`tier-chrome` (`src/wm/wm.lisp`) joins the two: it calls `chrome-parts` once for each
drawn tier with that tier's plan, cell and focus. Within `chrome.lisp` only
`raise-operations` sees more than one tier (DEC-260).

## Chrome items

A **chrome item** is one surface's worth of chrome as an immutable value (DEC-041).

| Part | Meaning |
|---|---|
| key | which piece this is, the same from one plan to the next |
| origin | `(:screen x y)`, or `(:window-below window dx dy)`, an offset from the window's client |
| width, height | its planned size, in logical pixels |
| orientation | `:horizontal`, or `:vertical` for a bar that stands |
| picture | its drawing steps |
| press regions | the parts that take a press; none for most chrome |
| shown | the part to draw, or nil for the whole (§ Cut at the output's edge) |

**An item is complete.** Any live surface could be made to match any item by moving and
redrawing it. So a key decides only how much work a change costs, never whether the
result is right (DEC-042).

**Chrome follows the plan, not the client** (DEC-050). A window that takes another size
than it was given keeps its rings where they were. Only a shadow's offset reads the
reported size, because its origin is relative to the client.

**Style comes from the plan.** The plan carries the style it was evaluated with, so
chrome cannot draw new widths around old rects. A plan without a style asks for no
chrome. The one exception is orrery's own message, which has no plan and reads the
global style.

### Kinds

| Key kind | What it draws | Named by |
|---|---|---|
| `:ring` | a strip on one edge of an item: its inner border, outer border and rings | window, edge |
| `:frame` | the outer border round a bar that titles a container | bar, its monitor with it, edge |
| `:container` | a nested container's line, or an embed's frame | container id, monitor, edge |
| `:shadow` | one strip of one layer of a window's shadow | window, layer, edge |
| `:bar` | a shared tab bar | container id (DEC-088), monitor |
| `:bar` | a title or a folded strip | window, or container id (DEC-232) and monitor |
| `:pad-dim` | the wash under a shown pad's windows | monitor: one for each output that shows a pad |
| `:selection` | a strip of the outline round a selected item | index, edge |
| `:split` | the strip that marks a pending split | edge |
| `:drop` | a strip of a drag's outline: the item carried, or where it would land | role, edge |
| `:message` | orrery's own message | one for all outputs, as the selection, split and drop outlines are |

- **Keys are read through `chrome-key-kind` and `chrome-key-window`.** Their shape is
  the model's own.
- **A title keeps its key when it folds**, so the surface survives. It never shares
  a key with a tab bar, since a container can have both.
- **A container's key is its id and its monitor's**, since a context and an embed of it
  can be in view on two outputs, each drawing the container for the windows it owns. An
  output that owns none of them, another having them, does not draw it. So a tree must
  be stamped with ids before it is
  drawn. `bar-key` refuses a container without one.
- **A frame is four strips.** The top and bottom ones own the corners. One hollow surface
  would need a buffer the size of what it surrounds.

### What gives way

SPEC-002 says which border wins a shared line. In the model this is cutting: a strip's
fills lose the part another item owns, so the result does not depend on alpha or on
stacking alone.

- Every tiled window's inner border is cut by the bars.
- An unfocused tiled window's strips are cut by the focused item's box.
- An unreserved outer border is cut by the other tiles and by the bars.
- A tile's shadow is cut to its own tile, and by the bars. A float's is whole.
- A bar, or a window's top strip, starts below a bar that holds it and reaches past its
  first row (DEC-224, DEC-233).

A window shown fullscreen has no strips and no bar. No shadow is cast by a tier's tiles
while one of them is zoomed, nor by its floats while anything in the tier is.

### Cut at the output's edge

While river has a second output, what lies past an output's edge is cut there, so that
it does not show on the next one (DEC-527). `cut-rect` decides whether: river's outputs
count, identified or not. With one output nothing is cut.

- `cut-chrome`, a pure function, leaves out an item wholly outside, and gives one across
  the edge a `shown` box, the part of it to draw, in its own coordinates.
- The buffer, its place and its input region are of that part. The picture is made for
  the whole, so a tab's label is laid out for the whole tab. An item is drawn again when
  `shown` changes.
- Shadows are passed over: river cuts them with their window (SPEC-001 § Render
  sequence).
- Orrery's own message is not cut.

### Orrery's own message

One line of text that orrery shows itself, for what nothing else can say: a report when
noctalia cannot show it as a notification, a context's name when noctalia cannot show
that (SPEC-001 § What the user is told, and the lock), and what became of a lock (DEC-514).
`show-message` sets it, in place of any before it, for `*message-seconds*`.

- **It is no tier's chrome.** `message-item` derives it from the text, the clock and the
  area of the focused output, not from a plan. It takes no press.
- **It lies** centred, a font size below the top of the area, and as wide as its text. A
  text too long for the area is clipped.
- **It ends by a wake** (SPEC-001 § The wake service). Where no wake service runs, it goes
  at the first render after its time.
- **It is always legible.** It has the `:bar-focused` pair, the bar's border and the
  style's font. Without an opaque pair it is light text on dark, and without a font,
  `sans-serif` at 14 (`message-style`).

### Floats as pictures

When a plan floats a container, `plan-pictures` divides it: the tiles first, then each
float as a plan of its own. Inside such a float a window looks as a tile does, and
nothing drawn in one float cuts or covers another's. A float has no gaps, whatever the
tiles have (`floating-style`), and casts one shadow round its whole box.

## Pictures

A **picture** is a list of steps, painted in order, in the item's own coordinates. There
are four kinds, and `paint-step` signals for any other.

| Step | Draws |
|---|---|
| `(:fill x y width height colour)` | a rect |
| `(:text string x y width height colour family size)` | one line from the left, centred vertically and clipped to its rect |
| `(:glyph …)`, as `:text` | the same, with its ink centred across the rect |
| `(:shape rings colour)` | closed outlines filled even-odd, so an inner one cuts a hole |

- **The model cannot measure text.** Nothing in a layout may depend on how wide a label
  is. That is why tabs share a bar equally and a label is clipped.
- **A vertical bar is the picture of one lying down**, turned a quarter anticlockwise by
  the painter. Its border sides are swapped to suit.
- **A transparent colour gives no step**, so an item can have an empty picture and still
  be live.
- **Pictures are compared exactly**, with case. A title that changes only in case is
  drawn again.

**Bars.** A tab bar's picture is each tab's face and divider; a title's or a strip's is one
face. A face is a fill, a label and, where there is room, the icon of the innermost
container's rule. The bar's outline is drawn last. A bar followed by another on the same
seam leaves that line to it.

The label is the caption window's title with `+N` for the other windows inside
(`item-label`), or an embed's home name, with the connector when several outputs are
connected. It follows the style's `:title-badge`. IMP-118
adds a count of the hidden ones, a state mark and buttons.

**Drawn icons.** An icon is `(:grid n shape…)`, with shapes `:rect`, `:frame` and
`:polygon` on a square grid (IMP-218). `icon-steps` scales it into the largest centred
square of its cell and rounds each point to a whole pixel, so that straight edges are
sharp. `*layout-icons*` holds the built-in ones. A style may give a string in place of
an icon, which is drawn as a `:glyph`. IDE-040 would share this vocabulary with another
program.

**Scale.** Everything is painted at logical size, so an output at scale 2 shows it
enlarged and soft. IMP-219 paints at the output's scale. Rounding, here and in icons, then moves
to the painter.

## The style

A **style** is one immutable value. `make-style` checks every slot and copies every list
and string, and signals an error that names the slot and the value. `style-with` answers a
new style with some slots changed, checked the same way. There is no writer and no
copier, so a style that exists is valid, and one shared by a plan cannot change under it.

One table, `define-style`, gives each slot its default, check and meaning. The structure,
`make-style`, `style-with` and the list of slots all come from it, and a test holds the
user docs' table of settings to that list.

Not every slot is about chrome. It is still one value, because a border's width decides
both where a window goes and what is drawn, and the two must agree.

| Group | Slots | Read by |
|---|---|---|
| Space | `inner-gap` `nested-gap` `padding` `title-bars` `dialog-title-bars` | the evaluator |
| Floats | `float-offset` `float-margin` | the evaluator |
| Scrolling strips | `strip-centre` `strip-centre-fitting` | `run-h` |
| Borders | `rings` `inner-border` `outer-border` `container-border` `embed-border` | the evaluator for widths, chrome for colours |
| Bars | `bar-height` | the evaluator |
| Bar faces | `tab-focused` `tab-active` `tab-inactive` `bar-focused` `bar-active` `bar-inactive` `bar-minimised` `bar-border` | chrome |
| Labels | `font-family` `font-size` `title-badge` `layout-icons` `icon-size` | chrome |
| Marks | `selection-width` `selection-colour` `split-width` `split-colour` `pad-dim` | chrome |
| Shadows | `float-shadow`, for tiles too | chrome |
| Changes to the style | `pinned` `classified` | `context-style`, the plan |

- **A colour** is `#xRRGGBBAA`. A designator is that integer or a string `#rrggbb[aa]`.
- **A ring** is a width, a focused and an unfocused colour, and whether it takes space.
  Reserved rings come before unreserved ones.
- **Focus changes colours only.** Layout reads widths and `reserved-p`, so moving the
  focus never resizes a window (DEC-037).

### Fallbacks

| When | Then |
|---|---|
| `bar-minimised` is unset | the inactive pair: `bar-inactive` for a bar, `tab-inactive` for a tab (DEC-346) |
| `bar-border` is transparent | the inner border's unfocused colour, else no line |
| `nested-gap` is unset | `inner-gap` |
| `embed-border` is unset | an embed has the line of any nested container (DEC-485) |
| there is no inner border | no container line, and bar outlines 1px wide |
| `icon-size` is unset | `font-size` |
| a colour pair is unset | that face is not painted, only the bar's outline |
| there is no font family, or the size is 0 | no text |

Font names go to fontconfig, which substitutes another font for one it lacks and says
nothing (IMP-037).

### Changes laid over a style

`pinned` is a plist of style changes. It may not hold `pinned`, `classified` or a setting
that a context has for itself.

`classified` is a list of entries `((name value) . changes)`. An entry may set bar and
tab pairs, border and ring colours, and the shadow's colour, and may say that it `:rises`
to the containers that hold a matching window. The check refuses any other key.

- **Matching entries merge in list order**, the later winning one colour at a time: an
  entry that sets only a border's focused colour leaves its unfocused one alone.
- **A container takes only bar and tab pairs**, from the entries that rise.
- **Sizes are inherited.** A change to a border or a shadow that the style lacks does
  nothing.
- **Resolved once, on the plan.** `subject-style` answers the style a window or a
  container is drawn with (DEC-498). Chrome never matches an entry.
- **A bar's pair** is chosen in this order: one that an entry set, then an embed's frame
  colour, then the style's pair for the bar's state (DEC-492).

SPEC-003 § Contexts gives the order of the layers. SPEC-005 § Style gives config's view.

## Press regions

A **press region** is a box on a bar and what a press there refers to: the window its
caption names, the subject it stands for (a window or a container), the cell its plan is
of, and whether it is a title or tab and not a folded strip.

- A title and a folded strip have one region over the whole bar. A tab bar has one for
  each tab that names a window.
- Everything else has none. **Chrome with no region has an empty input region**, so a
  press goes through it to what lies beneath.
- **The surface's input region is the boxes of its item's regions**, sent in the commit
  that shows the picture. River therefore hit-tests what the user sees.

**Finding the region.** River reports a press by the surface it landed on.
`pressed-region` takes that surface's live item. With one region the answer is that
region, whatever the pointer's position, because a touch does not move the pointer
(DEC-234). With several, the pointer's position picks one.

**The contract with input.** A region describes the frame on screen, not the state now.
This spec guarantees that it matches what was last drawn. SPEC-006 must check that it
still holds before acting (§ Presses on bars there). IMP-118's buttons would add an action to a region; input would run it.

## Reconciling

`chrome-operations` compares live and desired items by key (DEC-043):

| Live | Desired | Operation |
|---|---|---|
| yes | no | destroy |
| no | yes | create |
| yes | another origin only | move |
| yes | another size, orientation, picture, press region or `shown` box | draw, which also moves |
| yes | the same | none |

They run in that order. **A changed press region is a draw even when the picture is the
same**, because an input region takes effect only with a commit.

A sliding strip therefore costs moves. A focus change costs a draw of each strip and
bar whose colours changed. Unchanged chrome costs nothing but its raise.

### Stacking

`raise-operations` lists the whole order, and every render sends all of it. Within a tier,
bottom to top:

1. the pad dim, in the pad's tier;
2. the focused tile;
3. the frames, the unfocused tiles' rings, the container lines, the bars, the focused
   tile's rings;
4. each float in turn: its rings and title, then its window.

When floats are drawn as pictures, each picture goes through this list whole, a floating
container's windows first. The outlines (selection, split and drop) are raised once,
above every tier, and orrery's own message above those. Shadows are never raised: each is a decoration under its window, and
river keeps it there.

Rings are screen surfaces and not decorations, because a decoration can lie neither above
a neighbour's bar nor round a folded strip, whose window is hidden (DEC-242).

A tier above a fullscreen window of the same output draws no chrome (`drawn-tiers`).

## Surfaces and buffers

The applier holds a `chrome-surface` for each live item, in a table by key, and a list of
surfaces that are unmapped and wait to be destroyed.

**The origin decides the role.** `:screen` gives a river shell surface with a node, placed
by position. `:window-below` gives a decoration below that window, placed by offset.

**Prepare, then emit** (DEC-045). Everything that can fail in orrery comes first:
allocating, painting, making the role. Then `emit-buffer` attaches, damages, sends
`sync_next_commit` and commits, with nothing between. River ends the connection if that
request is not followed by a commit before `render_finish`, so `emit-buffer` is its only
sender.

**Buffers.** Each draw paints a new `wl_shm` buffer over a memfd; none is painted twice.
A side is at most 32,767 pixels and a buffer at most 2³¹−1 bytes; a larger item is
refused before anything is allocated.

- A replaced buffer is freed when river has released it, and is kept as retired until then
  (DEC-044).
- A removed surface is unmapped with this frame and destroyed at the next render,
  because the commit takes effect only when the frame does.
- When a window closes, its ring and shadow strips are destroyed at once: river has
  already taken it off the screen.

**The dim** is the exception (DEC-288). It covers its own output with one colour, which
at 4K
would be a 32 MiB buffer. It takes a single-pixel buffer stretched by a viewport, in
premultiplied colour (`premultiplied-rgba`). Without both protocols it falls back to
`wl_shm`. The path is chosen by the dim's key, which is safe because its picture is
always one fill. IMP-154 would give it to all one-fill chrome. It must then choose by
picture, and add or drop the viewport as a surface's picture changes.

### Failure

Each operation, raise and destroy is its own contained step (SPEC-001 § Failure
containment). The rule is **absent, never stale** (DEC-051): missing chrome is plainly a
fault, and wrong chrome is not.

| Fails in | What happens |
|---|---|
| create, before the commit | the new surface and buffer are destroyed |
| draw, before the commit | the live item is removed and the new buffer freed |
| create or draw, after the commit | the item is unmapped |
| move | the item is removed |
| destroy | what is not yet released stays listed, and the next render goes on from there (DEC-448) |
| raise | reported; the next raise still goes |

A failed item is not recorded as live, so the next render creates it again. Nothing asks
for that render: in an idle session the chrome stays missing until something changes. A
fault that persists is reported at every render.

## Verification

| What to check | Evidence |
|---|---|
| Items, pictures, labels, cuts, keys, the raise order, press regions | `t/chrome.lisp`, `t/floating-containers.lisp`, `t/embeds.lisp`, `t/pending-split.lisp` |
| No two items paint a pixel that only one should; the reconcile converges | `t/properties.lisp` |
| The style's checks, copies, fallbacks and merging | `t/style.lisp` |
| Icons | `t/icon.lisp` |
| Pixels, by painting into memory | `t/paint.lisp` |
| Request order, buffer lifetimes, each failure, the dim's two paths | `t/chrome-applier.lisp` |
| Chrome per tier, and the dim in its tier | `t/tiers.lisp`, `t/chrome.lisp` |
| Commits, presses and faults against a real river | `t/chrome-headless.lisp` |
| How it looks | by eye, in a live session (DEC-048) |

No test reads the default style (STD-001). No test compares screenshots: fonts and river
versions would break them more often than orrery would.

## Decisions

- Items, keys and the reconcile: DEC-041, DEC-042, DEC-043, DEC-050, DEC-088, DEC-232.
- Drawing and failure: DEC-044, DEC-045, DEC-051, DEC-448.
- Rings, bars and outlines: DEC-037, DEC-077, DEC-224, DEC-233, DEC-242, DEC-249, DEC-485.
- Tiers, the dim and the cut: DEC-260, DEC-288, DEC-527.
- Orrery's own message: DEC-514.
- The style: DEC-293, DEC-346, DEC-492, DEC-498.
- Presses: DEC-234, DEC-376, DEC-433.
- Verification: DEC-048.

## Concerns

- **Some of the look is outside the style.** The drop outlines' colours and width
  (`*drop-hint-colours*`, `*drop-grabbed-colour*`, `*drop-outline-width*`) and the
  shadow's throw (`*shadow-offset*`) are global variables, read when chrome is derived.
  Changing one skips the style's checks, and the plan does not carry it. IMP-185 and
  IMP-119 move them into the style.
- **Cleanup after a second failure can strand a surface or a buffer** (RSK-006): when an
  operation fails and a request in its cleanup fails too.
- **A touch on a tab bar may pick the wrong tab.** With several regions the mouse
  pointer's position decides, and a touch does not move it.
- **A character the font lacks is drawn as a box** (IMP-212).

Shapes past rects are possible since `:shape`, but every cut and every overlap check
reasons in rects. A bar with a chipped corner (IDE-025) has to settle that first.
