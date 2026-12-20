<!-- doctrine:section sec-1 -->
## What changes, and what does not

Inside a `tabbed` container a directional move follows the tab bar, which is
drawn across (DEC-392):

```
 (share-v () a (tabbed () b c d) e)        c :left   →  tabs b c d → c b d
                                           c :right  →  tabs b d c
          ┌ a ───────────────┐             c :top    →  (share-v () a c (tabbed () b d) e)
          ├[ b | c | d ]─────┤  ← the bar  c :bottom →  (share-v () a (tabbed () b d) c e)
          │      c           │
          ├ e ───────────────┤   entering travelling left  → the last tab
          └──────────────────┘   entering travelling right → the first tab
                                 entering travelling up/down → after the recent tab
```

Entry lands at the near end of the bar. Today a step walks tab order on every
side (Up moves one tab left), and a newcomer from any side lands after the
recent tab.

A step along the bar onto a tab that holds a container enters that container,
as today: `take-step` enters any container a step names (DEC-024), and
`tabbed-step` names tabs like any step handler. Ruled by the user in the
design review (RV-268 F-2, option A); whether a step should instead take a
container tab's place is not decided here.

The bar's axis is an axis for **step and entry only**. `rule-axis` of
`tabbed` stays nil, so these do not change: placement, `beside` (a climb still
passes over a tabbed ancestor), `move-edge`, and the root wrap (a tabbed root
wraps on every side, DEC-175 as revised). `overlay` keeps walking order on
every side (IMP-162 D2). Leaving a two-tab container still leaves a one-tab one
(DEC-026). Reach behaviour (SL-041, DEC-391) does not change.

<!-- doctrine:section sec-2 -->
## The bar-axis fact

One constant states that tabs run across their bar:

```lisp
;; src/model/chrome.lisp, beside tab-spans
(defconstant +tab-bar-axis+ :horizontal
  "The axis a tab bar's tabs run along: TAB-SPANS shares the bar's width
among them. Read by tabbed's step and entry handlers (DEC-392) and by a reach
step from a tab along its bar (DEC-391); nothing else. RULE-AXIS, nil for
tabbed, stays what placement, beside, move-edge and the wrap read.")
```

It sits with `tab-spans`, which is what lays the tabs across the width. Any
rule whose reserve gives a tab row has a `:tab` bar (`plan.lisp:927`), so the
fact is about tab bars, not about `tabbed` alone. `chrome.lisp` loads before
`neighbour.lisp` and `direction.lisp`.

`reach-step` (`src/model/neighbour.lisp:145`; the side test at `:168-171`) reads it:

```lisp
(or (and strip (axis-step +tab-bar-axis+ side)
         (step-towards (remove-if-not …) origin side style))
    (step-towards candidates origin side style))
```

`axis-step` answers non-nil exactly for `:left` and `:right` along
`:horizontal`, so reach behaves as before.

Rejected: the constant beside `tab-reserve` (that places the bar; it does not
lay out the tabs); a `:bar-axis` rule trait (generality for a fact that does
not vary).

<!-- doctrine:section sec-3 -->
## The handlers

`tabbed`'s handlers are the default handlers run along `+tab-bar-axis+`. No
handler tests a side.

The axis case of `default-entry` becomes its own function, which both entry
handlers call:

```lisp
;; src/model/direction.lisp, § Default handlers
(defun entry-along (children side axis inputs)
  "The entry position of a newcomer travelling SIDE into a container of
CHILDREN laid along AXIS: along it the near end, :first travelling :next and
:last travelling :previous; across it, and for a nil AXIS, after the
ENTRY-PREDECESSOR of INPUTS (:last when no child is open)."
  (case (axis-step axis side)
    (:next :first)
    (:previous :last)
    (t (let ((predecessor (apply #'entry-predecessor children inputs)))
         (if predecessor (list :after predecessor) :last)))))

(defun default-entry (container side &rest inputs &key &allow-other-keys)
  (entry-along (container-children container) side
               (rule-axis (container-rule container)) inputs))
```

The step needs no change to the defaults: `step-toward` already answers nil for
a nil direction.

```lisp
;; src/model/direction.lisp, § tabbed (after accordion-step)
(defun tabbed-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of tabbed: the neighbouring tab towards SIDE along the tab
bar (+TAB-BAR-AXIS+), which TREE-MOVE enters when it holds a container; nil
across the bar and at an end, leaving the climb and the root wrap to answer
\(DEC-392)."
  (declare (ignore inputs))
  (step-toward (container-children container) child
               (axis-step +tab-bar-axis+ side)))

(defun tabbed-entry (container side &rest inputs &key &allow-other-keys)
  "The entry handler of tabbed: ENTRY-ALONG the tab bar (DEC-392)."
  (entry-along (container-children container) side +tab-bar-axis+ inputs))
```

`tabbed`'s traits (`src/model/builtin-rules.lisp:534-535`) gain
`:step 'tabbed-step :entry 'tabbed-entry`. The trait form names the symbols,
so the later definition in `direction.lisp` is fine (`master-stack-entry` and
`accordion-step` do the same).

- `default-step` and `side-direction` are unchanged: their no-axis branch is
  what `overlay` keeps.
- Handlers take the move's inputs unread and pass them to
  `entry-predecessor` (DEC-024).
- Nothing is exported: tests reach the handlers through `tree-move`.

Rejected: an `:axis` keyword input to the default handlers. DEC-024's keyword
inputs are the move's inputs from the command layer, not rule configuration.

<!-- doctrine:section sec-4 -->
## Verification

Pure `tree-move` tables in `t/direction.lisp` (STD-002, STD-005: nothing here
needs river). Every row that depends on the recent tab supplies `:history`
(STD-001).

**Flips.** `*no-place-moves*`, "a rule with no axis steps by order" becomes
"tabbed steps along its bar, and leaves it up and down":

| press on `(tabbed () a b c)` | before | after |
|---|---|---|
| `b :left` | `(tabbed () b a c)` | `(tabbed () b a c)` (same) |
| `b :top` | `(tabbed () b a c)` | `(share-v () b (tabbed () a c))` |

**New rows in `*worked-moves*`:**

| name | form, press | expected |
|---|---|---|
| tabbed: up leaves the tabs, above | `(share-v () a (tabbed () b c d) e)`, `c :top` | `(share-v () a c (tabbed () b d) e)` |
| tabbed: down leaves the tabs, below | same, `c :bottom` | `(share-v () a (tabbed () b d) c e)` |
| tabbed: entry travelling right lands first | `(share-h () a (tabbed () b c) d)`, `a :right`, `(:history (c))` | `(share-h () (tabbed () a b c) d)` |
| tabbed: entry travelling left lands last | same, `d :left`, `(:history (b))` | `(share-h () a (tabbed () b c d))` |
| tabbed: entry from above lands after the recent tab | `(share-v () a (tabbed () b c) d)`, `a :bottom`, `(:history (b))` | `(share-v () (tabbed () b a c) d)` |
| tabbed: a step along the bar onto a container tab enters it | `(tabbed () a (share-v () k1 k2))`, `a :right`, `(:history (k1))` | `(tabbed () (share-v () k1 a k2))` |

The first four differ from today; the fifth pins entry across the bar, the
sixth entering a container tab (RV-268 F-2).

**Renamed.** `overlay-moves-by-order-as-tabbed-does` becomes
`overlay-moves-by-order-on-every-side`; expectations unchanged.

**Unchanged and expected green:** the other tabbed rows (`t/direction.lisp`
`:678-680`, `:711-716`, `:717-719`), the accordion slot rows, the no-axis default-handler
tests (`:80-112`, overlay and an untraited rule), the random-move properties
(`t/properties.lisp`), and the DEC-391 reach tests, which cover the
`reach-step` change.

Slice end: unit and integration suites green, zero warnings (POL-001), the
default-perturbation run green (POL-002).

<!-- doctrine:section sec-5 -->
## Code impact

| file | change |
|---|---|
| `src/model/chrome.lisp` | `+tab-bar-axis+` beside `tab-spans` |
| `src/model/neighbour.lisp` | `reach-step` reads `+tab-bar-axis+` |
| `src/model/direction.lisp` | `entry-along`; `default-entry` calls it; `tabbed-step`, `tabbed-entry` |
| `src/model/builtin-rules.lisp` | `tabbed` traits gain `:step` and `:entry` |
| `t/direction.lisp` | the rows and rename of § Verification |

Not touched: `src/packages.lisp` (nothing exported), `orrery.asd`, and
`src/commands/` and `src/wm/`. CHR-050 (splitting `wm/pads.lisp`) is in flight
in the shared working copy and changes `orrery.asd`, `src/packages.lisp` and
the pads files; this slice touches none of them, so commit by explicit path.

## Records and follow-ups

At reconcile (DEC-392 holds the ruling):

| record | action |
|---|---|
| DEC-039 | amendment note: tabbed's traits are overlay's plus `:reserve`, `:step` and `:entry`, so it no longer keeps overlay's default direction handlers and differs from overlay in more than one trait; stepping between tabs stays a separate action |
| DEC-024 | dated note: its built-in answers for "overlay, and any rule with neither axis nor handler" no longer cover tabbed; tabbed's answers are DEC-392's |
| SPEC-002 § Rule traits and handlers | "Without an axis, the step handler…" becomes "the default step handler…", followed by tabbed's handlers as the exception. The `tabbed` row's axis cell stays "No axis, keeps one child" (REV) |
| SPEC-002 § Directional movement | the bar-axis paragraph (same REV) |
| ADR-004 §2 | unchanged, stated here: it describes the default handlers and what master-stack and overlay declare, all still true (precedent: `accordion-step`) |
| ISS-036 | dated note: its statements that tabbed walks tab order on every side, and its constraint "No non-accordion movement may change" as it bears on tabbed, are superseded by DEC-392 |
| IMP-162 | note: `+tab-bar-axis+` does not make tabbed an axis rule; its `cross-rule` sketch reads `rule-axis` (DEC-392) |
| IMP-032 | note: "stay the same for `tabbed` as for `overlay` (DEC-039)" superseded; tab stepping stays a separate action |

In the last phase: remove `tabbed-step`, `tabbed-entry` and their
`set-rule-trait` line from `~/.config/orrery/join.lisp`. Its `enter-neighbour`
asks `rule-handler` for `:entry`, so it then gets the built-in handler. The
live session is not reloaded.

