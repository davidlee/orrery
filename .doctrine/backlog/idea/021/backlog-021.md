# IDE-021: Accordion rule: the focused child fills the container, its siblings fold to strips in child order

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What it is

A vertical container where the focused child fills the space and every other
child is folded to a strip — its title bar, nothing else — with the strips in
child order. Focus another child and the fold moves: the newly focused one
expands, the old one collapses to its strip.

Two shipped conventions, which differ on the one thing that matters here:

- **i3, `stacking`** — "only the focused window in the container is displayed.
  You get a list of windows at the top of the container." Every strip at the top,
  content always at the bottom.
- **xmonad-contrib, `Accordion`** — non-focused windows become "ribbons at the
  top and bottom of the screen". The expanded child opens *in place*, so child
  order reads continuously from top to bottom.

The second is the concertina. That choice is the design.

**Name.** Not `stacking`: orrery already uses "stacking" for float z-order
(DEC-182, `tree.lisp:669`) and, as "the stack", for `master-stack`'s non-master
children. `accordion` is the word both other implementations supply and the one
nothing here collides with.

## Where it lives

A rule, not a command or a mode. `src/model/builtin-rules.lisp`, beside
`overlay` and `tabbed`:

```lisp
(defun accordion (children params rect active)
  "Give the ACTIVE child RECT less the strips of its siblings; give the rest a
strip each, in child order.")
```

`active` already arrives from focus history, so expand-follows-focus is free —
the same input `overlay` uses to decide what to show. The bar height exists:
`:bar-height` in params, else `style-bar-height` (`tab-reserve`, DEC-036), so no
new style token. Each strip is a rect whose entire content is a tab bar of one,
which is chrome this repository already draws (SL-005, IDE-001) — the `:reserve`
trait is not needed, so the DEC-039 pattern holds unchanged: one rule symbol, one
placement function, traits keyed by symbol. `*rules*` gains `accordion` after
`tabbed`, reachable through `set-rule` and `cycle-rule`.

## What the design run has to settle

1. **Strips all at the top, or split above and below the expanded child.** One
   loop versus a true concertina. Decide from a picture.
2. **The expanded child's own bar.** i3 draws every bar; an accordion that opens
   in place needs none for the open one. Whether that is a param, a style input,
   or just the geometry is the design's call.
3. **One child.** Whole rect, nothing folded — or refuse the rule below two
   children, as `overlay` does not bother to.
4. **DEC-034 does not carry over.** That decision says a hidden overlay tab stays
   mapped so switching never resizes a window. In an accordion nothing is hidden
   and switching *does* resize, which is the entire point. Worth a decision line
   so the two rules are not read as one family behaving two ways.

## Interactions worth recording in the design

- **Directional focus gains a route onto folded windows.** Every child is
  visible, so DEC-027 walks from the content onto a strip and focuses its window.
  That is a by-product worth keeping, and it makes IMP-032's tab stepping
  "expand the neighbour" here.
- **A preset over the geometry algebra, not a fifth hand-rolled rule.** The
  accordion is a `run` along the axis with one child taking the remainder
  (IMP-051). Not a dependency — IMP-051 is a refactor and this is small — but if
  the algebra lands first, this should arrive as a preset over it.
- **Spans stay visible.** IDE-007 decision 4 refuses a span inside a rule that
  shows one child, on the grounds that a union outline degenerates into the
  container's own rect. That reasoning is about *unseeable* siblings; in an
  accordion every sibling is a visible strip, so a span there is legible from the
  strips alone. The refusal's wording should be narrowed when the span lands.
- **Weights are ignored.** The expanded child takes the remainder, so magnitude
  verbs are silent here — RFC-002's tension 1 gains a row. The ordering verbs are
  honest, though: `rotate-{next,previous}` reorders the strips, which shows
  (unlike `tabbed`, where only the bar shows it).

## Settled with the user (2026-12-07)

- **Question 1: concertina, as in xmonad.** Strips for children before the
  active one sit above it; strips for children after it sit below it. Child
  order reads top to bottom.
- **Folded windows are hidden.** A folded child's placement is not visible, and
  its strip is chrome drawn over its tile. No window is mapped at strip height.

## Correction: the strips are new chrome

The "Where it lives" section says each strip is "chrome this repository already
draws". That is only partly true. Today a bar is one per container: the rule's
`:reserve` trait cuts one rect off the top (`tab-reserve`), and chrome keys,
drops and colours that bar per container (`placed-bars`, `bar-box`, `bar-drop`,
`bar-key` in `src/model/chrome.lisp`). A concertina needs strips above *and*
below the content, one per folded child. So either the reserve becomes a list
of bands, or bars are placed per strip. Both change the bar model. That is the
main thing the design run must decide.

## Further answers (2026-12-07)

- **Question 2: the expanded child keeps its own bar.** So every child has a
  bar, open or folded, and child order reads from the bars alone.
- **Question 3: one child — "probably collapses".** The user's leaning, not
  final. Read here as: the rule degenerates to the single child with its bar
  over the rest of the rect, no fold. The design run should confirm what
  "collapses" means.
- **Folded container child:** its strip carries the tab label over unchanged —
  "active window +N" (`tab-label`).
- **Still open:** question 4, the decision line saying DEC-034 (overlay tabs
  stay mapped so switching never resizes) does not apply here.

## The fold is a cut, not a compression (2026-12-08)

River's window-management surface offers no content scale, no transform and no
alpha: a node has `set_position`, the `place_*` z-orders and two hard-edged
rect clips (`set_clip_box`, `set_content_clip_box`); a window adds `set_borders`
(the only RGBA in the protocol) and `hide`. IMP-103 carries the table. What
follows from it, settled once here so the design run does not reopen it:

- **A folded child is never a scaled-down picture.** No miniature, no preview
  at 0.6, no coverflow. "Folded windows are hidden" is not a preference; it is
  the only shape available.
- **An expansion is a cut.** The open child is proposed once at its full size
  and pops — every resize does, `propose_dimensions` is window-management state
  (`manage_finish` waits on the client, 100 ms). The sweep itself is a
  `set_content_clip_box` reveal from the fold edge: hard-edged, a wipe and not
  a fade.
- **The strips may still slide.** A strip's place is `set_position`, rendering
  state, so if IMP-103's motion layer lands the concertina animates as the
  strips moving — the fold boundary travels while no window animates its size.

**Question 4, answered:** DEC-034 does not carry over. That decision keeps a
hidden overlay tab mapped so switching never resizes a window. An accordion
hides its folded children and switching resizes the newly open one, which is
the entire point — and it could not do otherwise.

Parked by the user as a backlog item for now; slice when picked up.

## Prototype plan (2026-12-08)

Slicing is expensive: drafting, review, planning, plan review, for a layout rule
whose whole risk is "does a concertina read?". So prototype first, in the
cheapest place that can answer that, and slice only what the prototype proves.
Notes live beside this card in `notes.md` (the code map, the river findings, the
progress log).

**The split.** The rule has two halves and they cost wildly different amounts:

- **Geometry — cheap, and config can hold it.** A rule is a symbol with a
  function and traits (`rule-placements` calls `(container-rule container)`);
  `*rules*` is a `defvar`. Registration needs four names — `placement`,
  `make-rule-traits`, `rule-traits`, `*rules*` — and **all four are already
  exported by `ORRERY`**: a config rule needs no private access at all.
- **The bar model — expensive, and config cannot touch it.** A container entry
  carries one `reserve` rect and `placed-bars` derives one bar per container;
  a concertina needs one strip per folded child. Either the reserve becomes a
  list of bands or bars are placed per child. That is a change inside
  `plan.lisp` and `chrome.lisp`, and it is the slice.

So **v0 is a config prototype** (PRD-003), answering one question: does the
concertina read on screen? v1 is the slice, and the workspace belongs there.

### v0 — what it is

In `~/.config/orrery/init.lisp`, hot-loadable, no workspace, no tests (STD-001
forbids a test reading the user's config):

- `accordion`, a rule: children before the active one take strips above it,
  those after take strips below it; the active child takes the remainder.
  Strip height is a param, `:strip-height`, clamped so the open child always
  keeps room.
- A param `:fold`, `:slice` (default) or `:hide`, so both presentations can be
  seen live: `:slice` leaves folded children visible at strip height, `:hide`
  hides them and leaves the strip band empty — which is what the slice will do
  once there is chrome to put there.
- Traits `:axis :vertical :transparent-p t`. The axis makes directional focus
  and edge-move work top to bottom; transparency gives question 3's "collapses"
  free — a one-child accordion folds away.
- A command to apply it, and one to set the strip height, so the user can work
  it from keys while looking at it.

Known rough edges of v0, accepted:

- Folded children are **resized to strip height**, which most clients meet
  grudgingly: a terminal snaps to character cells, a client with a minimum size
  ignores the proposal. What appears in a strip is window content, not a title.
- No bars, no labels, so the strips are unlabelled. That is v1's job.
- `:hide` leaves visible gaps where strips will be.

### v0 — how it is judged

By eye, in a running session. The exit criteria:

1. Focusing a child of the container expands it and folds the one that was
   open, with the strips reading in child order top to bottom.
2. Focus walking (directional) moves onto a strip and expands it.
3. `rotate-next` visibly reorders the strips.
4. A one-child accordion collapses.
5. It survives a session restart (params round-trip; the rule symbol decodes).

**Verdict so far (2026-12-09): the geometry passes, the reading does not —
because a tile does not trim its window. See the next section and IMP-115.**

The prototype also yields, free, the **rules-kind gap**: not reach, but shape.
A config author can already do the whole thing through exported names; what
nothing provides is a name, a documented contract, a stability mark, or a
validation that the symbol names a function — `set-rule` will happily store a
symbol that cannot lay out a rect. That goes on DEC-223's consequences, not into
this card's scope.

### v1 — what the slice inherits

Whatever v0 proves, plus the bar model decision (the card's "Correction: the
strips are new chrome"), the reserve-vs-per-child-bars question, and the
production tests v0 deliberately does not have.

## First eyes-on pass (2026-12-09)

The user loaded it in a live session and looked. What was right: the container
geometry, child order, focus following, `cycle-rule` leaving cleanly, a nested
`share-h` laying out inside the open child.

What was wrong, and why — three separate causes, none of them the rule's maths:

1. **The layout plan is exact.** Evaluated headlessly against the shipped
   style, both the flat case and `[A, share-h(B1 B2), C]` partition cleanly:
   `A` 978×14 at y 11, the open child 922 high, `C` 978×14 at y 975, no
   overlaps, no inversions. Nothing to fix in `accordion`.
2. **A tile does not trim its window — orrery sends no clip box.** River draws a
   window at the size its *client* committed (`river/Window.zig:974`); a resize
   is a proposal, and a terminal that snaps to cells or a client with a minimum
   size stays bigger than its strip and paints over its neighbours. With no
   clip (`applySurfaceClip`, `river/Window.zig:1108`) and
   `raise-operations` raising the focused tile (`chrome.lisp:609`), the seam
   follows focus — the "z-order wrong for a sibling" the user saw. This cannot
   be fixed in config: a clip box is rendering state, refused outside a render
   sequence, so it has to come from the plan. Filed as **IMP-115**.
3. **The style insets 7 a side, so a strip under 15 has no area at all.**
   `inner-gap 8` shares 4/4 and the reserved ring adds 3, and `leaf-placement`
   marks a placement with no area invisible — the window is *hidden*. Measured:
   strip 8, 12, 13, 14 → hidden; 16 → 2 pixels of content; 20 → 6; 28 → 14. So
   `:strip-height 14` is `:fold :hide` in disguise, and a fold that looks like
   empty bands is doing what it was told. A rule cannot know this: it never
   sees the style (a DEC-223 gap — rules want the insets, or the leaf step
   wants to report them).

Two config fixes went in with this pass: both commands now wrap their body in
`call-in-wm` (safe from SLY as well as from a key — `call-in-wm` short-circuits
on the WM thread, `session.lisp:222`), and the block documents the inset floor
and the untrimmed-window behaviour. The rule symbol's package sensitivity still
bites anyone who pastes the block into a REPL outside `ORRERY`.

**What this changes about the plan:** the prototype cannot answer its own
question until a window can be trimmed to its placement. So IMP-115 comes
first — it is small, it is the only thing standing between the user's eye and
the concertina, and it unblocks scrolling (IMP-101) and IMP-052's clipped state
as well. Then the accordion slice is strips and bars over a plan that already
holds, with one open boundary question: whether a clip trims *input* too
(no wlroots source here to check) — which decides whether a strip may be
clipped client content or must be our own chrome surface.

## Second eyes-on pass (2026-12-09): the trim lands, the bars do not exist

The clip (IMP-115, SL-022) landed and is right. The user's screenshot of the
concertina: seven folded strips each holding its own band, no bleed, no seam
following focus, and the open child no longer covered. The black rows in a
strip are that client's own top rows, which is what `:fold :slice` promised.

Two things this pass settled, and one it exposed:

- **The geometry half of v0 is proved.** Child order, the fold following focus,
  and the plan's exactness all hold with a trimmed window behind them.
- **Strips are clipped client content, and that is all they are.** No label, no
  title, no bar. This card's correction ("the strips are new chrome") was right
  and is the whole of v1: `placed-bars` walks container entries and gives one bar
  per container, from the rule's `:reserve` trait; a leaf gets rings and a shadow
  and nothing else (`mem.orrery.plan.leaf-has-rings-only`). So an `accordion`
  rule — a rule, which places children — cannot produce a bar per folded child
  however the strips are laid out.
- **Clicking a strip is unprobed.** QUE-011 (does a clip trim river's hit test)
  is unanswered, and it decides whether a strip may stay clipped client content
  or must become chrome. It also decides a second thing: no `:screen` chrome
  takes a press today (an empty input region, `mem.orrery.chrome.roles`), so if
  strips become bars then *some* strip must be built to take a press.

**Next unit is SL-021, then the bar** (ordering corrected 2026-12-09 after a
second opinion: SL-021 lands first, because it fixes today's nested-bar defect
and leaves the bar prototype a working overlap oracle). The bar is then a
prototype run in the same informal style, before any slice. What it has to
answer, as amended by that review (notes.md, "Second opinion on the band
sketch") — the band and the remaining content allocated together at `item-entries`
with the child's tile split *before* the leaf insets; a band identity distinct
from its label's (`(:bar :child item-id)` beside `(:bar container-id)`); each
child band bound to that child's own tile and subtree with enclosing bars placed
before the bars inside them; and one proved action (a press on a folded strip
reopens its child) inside the keep-or-re-slice decision. Beyond those: whether the reserve
becomes a list of bands or bars are placed per child; what a strip's label is
when the child is a container (`tab-label`, "active window +N"); what a strip
looks like at 14-28 px given the style's 7-a-side insets (the first pass
measured: strip 14 → hidden, 20 → 6 rows of content, 28 → 14); and whether a
strip takes a press.

The code from SL-022 is under review before either half is promoted: patch it in
place, or make it the basis of a full slice.

## Unblocked by SL-022 (2026-12-09)

A folded strip may be clipped client content. Render clips each client to its
placement (DEC-226), and river's hit test follows the clip (QUE-011, answered).
So a strip takes presses only within its own band, and a press in a seam
reaches nothing. This was confirmed by eye with the accordion prototype.

The user's note for the bar half: **bars must take presses.** Tab bars take
none today, because bar chrome has an empty input region
(`mem.orrery.chrome.roles`). A bar that selects or folds on a press is chrome
that has to be built with an input region and a press handler. Clipping cannot
provide that. Revisit hit testing once bars exist.

## v0's outcome: kept (2026-12-09, user's call)

The user's judgement after the post-implementation review: the config rule is
**solid enough to keep**. So the accordion stays a config rule for now, and
nothing in `src/` changes until the bar exists. The **layout logic's promotion to
internals** is the follow-up, not a separate card: it rides with the bar unit,
since both touch the same placement code and one pass over it is cheaper than
two.

The bar round is now fanned out onto the backlog:

| card | what it holds |
|---|---|
| IMP-116 | bars per child under any rule, opt-in per context — this card's open design question in general form |
| IMP-117 | minimise to the bar: river's `hide` + the `minimize` capability; the same hidden state as a fold |
| IMP-118 | bar content and buttons: rule token, honest count, zoom/minimise state, press regions |
| IDE-025 | the 45° chip; how far a picture may leave rect-and-text |
| IDE-026 | the Noctalia plugin, and the state feed it needs |

One card per question rather than one per thought: IMP-116 is the mechanism,
IMP-117 and IMP-118 are its first consumers, and this card remains the
track the accordion rides on. IMP-118 carries the press-region gap recorded
above.

## SL-021: a strip is a placed bar, and depth now composes (2026-12-09)

The correction above says the concertina either turns the reserve into a list of
bands or places bars per strip. SL-021 (DEC-224) removed the part of the bar
model that made the second option hard. `giving-way-edge` now starts an item at
the lowest lower edge among the placed bars whose container holds it and whose
box ends below its first painted row; it reads placed boxes rather than a seam,
and `bar-seam` is gone from `src/`.

- **Strips above and below the open child are bars at different depths.** Under
  the old seam test a top gave way only if it lay in one band, first match
  winning, so a lower bar could still be painted over by a higher bar's band.
  DEC-224 states the lowest edge instead, so the concertina's geometry no longer
  depends on a band being deep enough for the drop.
- **What is left is bar identity, not geometry.** A bar belongs to a container
  today (DEC-042/DEC-088 key it `(:bar container-id)`); a strip belongs to a
  child. That change is IMP-116's, and the "either/or" above resolves toward
  placed bars per strip.

Untouched by SL-021: the fold, the strips' places, and the wipe. This note only
records that the give-way rule stopped being an obstacle.
