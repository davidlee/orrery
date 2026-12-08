<!-- doctrine:section sec-overview -->
## Overview

### What changes

A tab bar paints over the rows just below its reserve: its **outer band**,
the reserved rings outside the inner ring. Whatever lies inside the bar's
container and starts in those rows **gives way**: a window's top strip, or a
nested bar, starts painting below the bar instead of under it (SL-005,
ISS-006).

Today the test for giving way reads the reserve, not the bar. It computes
each bar's **seam** (reserve bottom plus the gap's first share), asks whether
the item's top lies in `[seam, seam + O)` where `O` is the outer band, and
takes the first bar that matches. That is right for one bar. It is wrong when
a nested bar has itself given way: a **dropped** bar paints from below its own
seam, and the test cannot see it. A window under it gives way to the outer
bar only and paints over the dropped bar (ISS-024).

This design states giving way against the **placed bars**, the boxes the
bars actually paint:

> An item starts painting at the lowest lower edge among the placed bars that
> hold it and whose box reaches below its first painted row. (DEC-224)

The seam, the band and the style leave the test. The same rule places a
nested bar and clips a window's top strip.

The overlap property `chrome-fills-do-not-overlap` also changes. It reaches
the rare shapes that exercise this rule through a short list of fixed
exemplars, so its reach guards no longer depend on the random seed, and
`*property-seed*` returns to 20260101 (DEC-225, RV-092 F-1).

### The counterexample

Seed 2, trial 919 of 1000 (`research/raw/probe-sl021-review.lisp`). The
style's rings are 1 and 6 wide, so the outer band `O` is 6 and window 6's
top strip is 7 rows, 67–73. Rows on screen, one column of pixels:

```
 rows     (:bar 1)  (:bar 3)  window 6's top strip
                              today        this design
 40–66    ■                   –            –
 67–69    ■                   cut          cut
 70–72              ■         painted ✗    cut
 73                           painted      painted      ← (:bar 3)'s lower edge
```

`(:bar 3)` belongs to a `tabbed` container nested under `(:bar 1)`'s, weighted
1/352, so its pane rounds to 3 px and its 26 px reserve is clamped to it. Its first row, 64, lies inside
`(:bar 1)`'s box, so it drops 6 rows to `(:bar 1)`'s lower edge, 70, and
keeps its own lower edge, 73. Window 6, inside both containers, has
its border box top on row 67. Today the test finds 67 in `(:bar 1)`'s band
`[64, 70)` and returns that bar first: the strip is cut to 70, which removes
rows 67–69 correctly and leaves rows 70–72, which `(:bar 3)` also paints. The
cut is aimed at the wrong bar. Under DEC-224 both bars hold the window and
both boxes reach below row 67; the lowest lower edge is 73.

### Terms

| term | meaning |
|---|---|
| placed bar | `placed-bar`: a bar's container entry, its painted box, and its drop |
| lower edge | the row just below the last row of a placed bar's box |
| holds | a bar holds an item when the item lies inside the bar's container, at any depth (`inside-p`) |
| first painted row | for a window, its border box top; for a nested bar, its reserve top plus the gap's first share |
| drop | how far a bar starts below its reserve top plus the first gap share, because it gave way |
| seam | reserve bottom plus the gap's first share. A descendant's first painted row is never above its bar's seam. After this design `src/` computes it nowhere; the property's reach helpers (`window-top-under-bar-p` and its predicates) still derive it, deliberately, to describe the shapes DEC-225 keeps counting |

### Where the work sits

All of it is pure geometry in the model layer (ADR-003), in
`src/model/chrome.lisp`: `giving-way-edge` changes and loses its style
argument, `bar-lower-edge` is added, `bar-seam` is removed, and `bar-drop`
and `ring-strips` change only their calls. Nothing the appliers read changes
shape. The tests, the property's exemplars and seed, the docstrings that
still describe a seam band, and SL-005's design wording are listed in § Code
impact.

<!-- doctrine:section sec-rule -->
## The rule

### Current behaviour

`giving-way-edge (item top bars style)` loops over the placed bars in plan
order and returns `seam + O` for the first bar whose container holds `item`
and whose band `[seam, seam + O)` contains `top`. It has two callers:

```mermaid
flowchart LR
  PB[placed-bars] -->|"each entry, pre-order"| BD[bar-drop]
  BD -->|"calls with reserve top + before, the bars placed so far"| GWE[giving-way-edge]
  RS[ring-strips] -->|"calls with border box top, every placed bar"| GWE
  RS -->|"passes the edge"| WRS[window-ring-strips: clips the top strip's outer band]
```

Arrows are calls. `placed-bars` walks the container entries in pre-order, so
every bar that can hold a nested bar is placed before it and is among the
bars `bar-drop` passes. The order matters only for that: the new rule takes a
maximum, so unlike today's first match it does not depend on the order of
the bars it is given.

### Target behaviour

```lisp
(defun bar-lower-edge (bar)
  "The row just below the last row BAR, a placed bar, paints."
  (destructuring-bind (x y width height) (placed-bar-box bar)
    (declare (ignore x width))
    (+ y height)))

(defun giving-way-edge (item top bars)
  "The row from which ITEM starts painting, or nil when it does not give way:
the lowest lower edge among BARS, placed bars, whose container holds ITEM and
whose box reaches below TOP, ITEM's first painted row."
  (let ((edges (loop for bar in bars
                     for edge = (bar-lower-edge bar)
                     when (and (< top edge)
                               (inside-p item (container-entry-container
                                               (placed-bar-entry bar))))
                       collect edge)))
    (when edges (reduce #'max edges))))
```

- **No style.** The test reads boxes only; `bar-drop` and `ring-strips` stop
  passing it. `bar-seam` has no other caller and is removed.
- **The lowest edge, not the first match.** A strip is cut only from its top,
  so the cut must clear every bar that reaches below the top.
- **No seam test.** The old predicate also asked `seam ≤ top`. That always
  holds for a bar that holds the item: a window's border box top is its tile
  top plus the gap's first share, and its tile lies in the container's
  content, which starts at the reserve bottom; a nested bar's first row is
  its reserve top plus the same share, and its reserve lies in that content
  too. So wherever `bar-box` does not clamp the box, its bottom is `seam + O`
  and the old and new predicates accept the same bars: the change is the
  maximum in place of the first match, read off the placed box. Where the
  clamp bites, the lower edge is above `seam + O`, and the rules differ: the
  old one accepted and cut below the bar's container, the new one declines.
  A 1000-trial scan with rule A applied found no such case other than the
  intended max-versus-first difference.
- **No test on the bar's top.** A dropped bar's box may start below the
  item's first row and still cover rows the item would paint (row 70 against
  row 71 above). Requiring the bar to start at or above the item's first row
  was measured and leaves the defects (research.md, Thread 2).
- **Empty is nil.** `(loop … maximize …)` yields 0 on no match, which drops
  every bar; collect, then reduce only when something matched.

### Why the drop stays bounded

`bar-box` moves a bar's top down by its drop but sets its bottom at
`reserve bottom + before + O`, the seam plus the outer band, whatever the
drop. **A drop moves a bar's top, never its lower edge**; a dropped bar is
shorter, not lower. Every bar that holds a nested bar has its seam at or
above the nested bar's first row (above), so every candidate edge is at most
that row plus `O`: **`0 ≤ drop ≤ O`**, as under the old rule. A clamped bar's
lower edge is only higher, which keeps the bound.

### Invariants

1. **No overlap.** No row of an item that gives way is painted by a bar that
   holds it: the item starts at or below every such bar's lower edge.
2. **No gap (ASM-005).** The rows a cut removes lie inside some bar that
   holds the item. By induction on placement order: a bar that does not drop
   starts on its first row; a bar that drops starts at the lower edge of an
   earlier bar that holds it and reaches below its first row, so that bar's
   box covers the rows between. Each bar's box therefore continues, without
   a gap, the boxes of the bars above it that hold it. The bar whose lower
   edge an item is cut to is one of these, so the rows from the item's first
   row to that edge lie in that bar's box or in a bar above it. Measured at
   design time with rule A installed over the old rule: 0 unpainted rows at
   10 seeds × 1000 trials (research.md, Thread 2). `research/raw/
   probe-sl021-holes.lisp` now measures the landed rule and is re-run at
   audit (§ Verification). Pinned by a fixed exemplar (§ Tests).
3. **Only descendants give way.** An item outside a bar's container never
   gives way to it, whatever its row (unchanged; `inside-p`).
4. **One bar, unchanged.** With one bar above, the rule gives the same edge
   as the seam band whenever the item's top lies in that band, and nil when
   the top lies on or below the lower edge. Every existing pure chrome test
   passes unchanged.

### Boundary conditions

- **Top on the lower edge.** `(< top edge)` is false: the item does not give
  way and keeps its whole strip. This is the "off the seam" case (DEC-040's
  window that meets the lower edge).
- **Bar clamped short.** `bar-box`'s bottom is the lower of `seam + O` and
  its container's bottom inset by the gap's second share. When the second is
  higher, the lower edge is that clamped row and the rule reads it as it is.
  At the extreme, a pane only as high as its reserve has no outer band below
  it and no content, so nothing gives way.
- **Zero outer band (`O = 0`).** No bar reaches below its seam, so nothing
  gives way and no bar drops.
- **A level skipped.** A nested bar may drop to a grandparent's lower edge
  rather than its parent's: the rule takes the lowest edge among all the bars
  that hold it. A bar whose box clamps to nothing is not placed, so what lies
  under it gives way to the bars above it. Neither case needs code of its
  own. No pure test or fixed exemplar states them; the property's random
  trials may reach them, and that is accepted, not claimed as coverage.

<!-- doctrine:section sec-tests -->
## Tests

Every test here is pure: it builds a plan from a tree literal and reads the
chrome the model computes (STD-002, ADR-003). Nothing reads the user's config
(STD-001).

### Shared exemplars (`t/fixtures/plans.lisp`)

The give-way shapes are named once and used twice: by the pure tests that
state their geometry, and by the overlap property, which runs them through
its oracle before its random trials (DEC-225, STD-003).

| fixture | tree literal | shape |
|---|---|---|
| `*dropped-bar-tree*` (new) | `(tabbed () (tabbed (:bar-height 1) b c))` | a bar dropped by the bar above it, a window under both, and a cut above the dropped bar's top (DEC-224, ASM-005) |
| `*sliver-tile-tree*` (new; extracted from the ISS-006 test) | `(tabbed () (share-v () (a 1) (b 999)))` | ISS-006's 1-px tile: a window top inside a bar's outer band |

`barred-plan` moves from `t/chrome.lisp` to the same file, beside
`barred-style` (already in `t/fixtures/styles.lisp`), so `t/properties.lisp`
can build the exemplars. One new helper:

```lisp
(defun give-way-exemplar-plans ()
  "The plans of the give-way exemplars under barred-style, b most recent."
  (mapcar (lambda (form) (barred-plan form :history '(b)))
          (list *dropped-bar-tree* *sliver-tile-tree*)))
```

The overlap oracle moves with them. `rects-intersect-p` and
`fill-overlap-defect` sit in `t/properties.lisp`, which the system loads after
`t/chrome.lisp`, so a pure test cannot call them without an undefined-function
warning at compile and a lint failure (POL-001). They move to
`t/fixtures/plans.lisp`, beside `screen-fill-rects` and `visible-chrome`, which
`fill-overlap-defect` already calls: one oracle, reached by both the pure test
and the property, with the property's call site unchanged.

Measured on the current code with rule A substituted (`barred-style`: rings
1 and 2, so `O = 2`; gaps 5; `*wide-area*`):

```
*dropped-bar-tree*
  (:bar 1)  box (5 5 990 22)   rows 5–26   lower edge 27   drop 0
  (:bar 2)  box (5 27 990 1)   row  27     lower edge 28   drop 2
  b         border box (5 26 990 569): first row 26
  old rule: cut to 27, b's top strip overlaps (:bar 2) at (5 27 990 1)
  rule A:   cut to 28; row 26 lies in (:bar 1), row 27 in (:bar 2)
```

### Pure tests (`t/chrome.lisp`, under ";;; Nested bars")

1. **`a-window-under-a-dropped-bar-gives-way-to-the-dropped-bars-lower-edge`**
   on `*dropped-bar-tree*`: the two bars' geometry as above, b's top strip
   picture with its outer band cut to row 28 (only the inner ring and what
   lies below it), the cut clearing the dropped bar's box on its own (the
   original defect pinned as geometry), and no fill overlap among the
   exemplar's visible chrome, asserted through the shared oracle.
2. **`a-cut-above-a-dropped-bars-top-leaves-no-row-unpainted`** on the same
   tree: with `rows-covered`, the rows from the outer bar's top to b's inner
   ring are all painted in a column through the bars, none missing (ASM-005's
   pinned example).

The existing give-way tests (`t/chrome.lisp:535–670`) do not change. The
ISS-006 test reads its tree from `*sliver-tile-tree*`. The section comment
";;; Giving way is for descendants whose top lies in the outer band" becomes
";;; Giving way is for descendants that a bar holding them reaches below".

### The property (`t/properties.lisp`)

`chrome-fills-do-not-overlap` keeps its oracle and its four reach counters.
Its per-plan body moves into one local function, called first for each
exemplar plan and then for each random trial:

```mermaid
flowchart LR
  EX[give-way-exemplar-plans] --> CHECK
  GEN[random trials: form, area, style, history] -->|evaluate| CHECK
  CHECK["check one plan: no overlap (fill-overlap-defect); count reach"] --> GUARDS["reach counts asserted positive"]
```

- The counters add up across both, so "a window top inside a bar's outer
  band" and "a bar gives way to a bar above it" are reached on every seed.
- Each exemplar also asserts the shape it is there for (`some-bar-dropped-p`,
  `window-top-under-bar-p … #'top-inside-band-p`), so an exemplar that stops
  reaching its shape fails by name instead of silently.
- The random trials and their count are unchanged (CHR-027).
- `*property-seed*` returns to 20260101 (DEC-225, RV-092 F-1).

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code

| path | change |
|---|---|
| `src/model/chrome.lisp` | `bar-lower-edge` added. `giving-way-edge (item top bars)` replaces the seam-band test (§ The rule). `bar-seam` removed. `bar-drop` and `ring-strips` drop the style argument from their calls. |
| `src/model/chrome.lisp`, prose | Docstrings and comments that describe the seam band are restated against placed bars: the ";;; Placed bars" comment above `placed-bar`, the `placed-bar` struct, `bar-drop`, `ring-strips`, and `window-ring-strips`' BAR-EDGE. |
| `t/fixtures/plans.lisp` | `barred-plan` moved in; `*dropped-bar-tree*`, `*sliver-tile-tree*`, `give-way-exemplar-plans` added; `rects-intersect-p` and `fill-overlap-defect` moved in from `t/properties.lisp`, so both tests reach one oracle and the fixtures load first. |
| `t/chrome.lisp` | Two new pure tests; the ISS-006 test reads `*sliver-tile-tree*`; the give-way section comment reworded. |
| `t/properties.lisp` | The overlap oracle moves out to the fixtures. `chrome-fills-do-not-overlap` checks the exemplars before its random trials; `*property-seed*` 20260101 and its docstring stops claiming the reach hangs on rare trials. |

Nothing outside the model layer and its tests changes; the appliers read the
same chrome items as before.

### Governance

- **ADR-003.** The rule stays a pure function below the appliers.
- **SL-005 design, § "What is under a bar gives way"** (`.doctrine/slice/005/
  design.md:597`). At reconcile, rewritten around placed bars: a bar's lower
  edge is the row below its placed box; a descendant gives way when a bar
  holding it reaches below its first row and starts at the lowest such edge
  (DEC-224, ISS-006); nested and dropped bars are named; the bars above fill
  the rows it leaves (ASM-005); the seam stays as prose locating DEC-040's
  inner-ring separator, and as the test-side term the property's reach
  helpers use; it is no longer part of the rule. The paragraph from "With a zero-width inner
  ring" on is unchanged.
- **DEC-040.** Unchanged: its "lower edge" reads as the placed bar's.
- **ISS-006 ruling.** Satisfied: the shape is made harmless, with no floor.
- **DEC-224, DEC-225, ASM-005.** The records this design rests on.
- **POL-001, POL-002, STD-001–003, CHR-027.** Zero warnings, the
  perturbation run green, tests that supply their own style and read no
  config, shared fixtures in `t/fixtures/`, and no added trials.

<!-- doctrine:section sec-verification -->
## Verification

| what | how | mode |
|---|---|---|
| Rule A on the dropped-bar shape | pure test 1 (§ Tests) | test |
| No gap under a cut above a bar's top (ASM-005) | pure test 2 | test |
| One bar unchanged | every existing pure chrome test passes unmodified | test |
| No overlap, reach independent of the seed | `chrome-fills-do-not-overlap` with exemplars, at `*property-seed*` 20260101, each reach guard positive and each exemplar reaching its shape | test |
| No overlap beyond the suite's trials | at audit, `research/raw/probe-sl021-sweep.lisp` against the landed code, seeds 20260101, 20260102, 1–7 and 99, 1000 trials each: 0 overlaps. Its reach counts vary by seed and are not asserted; the suite's reach comes from the exemplars (DEC-225) | agent |
| No unpainted rows beyond the suite's trials | at audit, `research/raw/probe-sl021-holes.lisp` as committed (it calls the landed `giving-way-edge` and computes the old rule's seam itself), same seeds and trials: 0 unpainted rows | agent |
| Suite budget | no trials added (CHR-027); the reported unit-suite time stays at its baseline, which already reports over budget (5.1 s against 5 s) | test |
| Gate | unit suite green, lint zero warnings (POL-001), default-perturbation run green (POL-002) | test |
| Governance | SL-005's paragraph rewritten at reconcile as § Code impact states | agent |

The level-skipped and clamped-to-nothing bars (§ The rule, boundary
conditions) are not stated by any test; that is accepted.

