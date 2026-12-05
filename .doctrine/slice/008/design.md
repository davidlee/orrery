<!-- doctrine:section sec-01 -->
## Overview

This slice lets a seat select a container above its focused window, act on
that container with the container-level commands, and see it on screen.

**Current behaviour.** Focus is always a window. `set-rule` and
`cycle-rule` act on the container holding the focused window, or the root
without a focus (`focused-target`, `src/commands/commands.lisp:128-145`).
`cycle-root-rule` reaches the root (`:153-156`, DEC-029). A container between
the root and the focused window's container is unreachable by key (DEC-029).

**Target behaviour.**

- Each seat holds a *seat selection*: its focused window, or one of that
  window's ancestor containers (DEC-079, DEC-081).
- `select-parent` (Super+i) raises it one level, stopping at the root.
  `select-child` (Super+Shift+i) lowers it one level, stopping at the window
  (DEC-064, DEC-080).
- `set-rule` and `cycle-rule` act on the selection's container and keep the
  selection, so a repeated `cycle-rule` steps through rules (DEC-073).
- The selection applies only while its window is focused, the cell's tree
  is the tree it was last made or acted in, and the seat's focus history is
  the one it was taken under. Otherwise it is void: it is the focused window
  (DEC-069, DEC-083). No hook resets it.
- While the primary seat's selection is a container, a *selection outline*
  marks it: four input-transparent strips inside its container entry's rect,
  above windows and tab bars (DEC-077, DEC-081).

**Boundary.** The selection is held outside the tree and names a window
(DEC-023, CPT-005). Its representation, `(window, levels, tree, history)`, is private
to one L1 file, `src/model/selection.lisp` (DEC-064). Decisions are pure L1;
the seat slot and the render wiring are L2; the commands are L5 (ADR-003).
Out of scope (slice non-goals): selection extension and grouping (IDE-007),
container variants of window-level commands, the swap cursor (IDE-002),
drawing or migrating the insertion hint (DEC-025, IMP-048), container ids
(IMP-029), directional focus between containers (IDE-008), multi-window
selection (QUE-007).

**Data flow.**

```
 Super+i / Super+Shift+i
   select-parent / select-child (L5) ── raise-selection / lower-selection (L1)
                                                   │
                                                   ▼
                                    seat slot SELECTION (L2, opaque)
                                                   ▲
 Super+w / set-rule                                │ stores the new
   set-rule / cycle-rule (L5) ── edit-through-selection (L1) ── selection and
                                     │                          the new tree
                                     └── edit-tree (L2, cell)

 render (L2) ── wm-desired-chrome (L2)
                  ├── outlined-container (L1): primary seat's selection
                  └── desired-chrome plan … selected (L1)
                        └── selection-outline (L1): 4 strips (:selection edge)
                                  │
                chrome-operations (L1) → create/move/draw (L2)
                give-chrome-role: shell surface, empty input region (L2)
                raise-screen-chrome: bars, then outline strips (L2)
```

Purpose: who calls whom. Only `selection.lisp` reads the selection's
fields; every other layer passes the value through.

<!-- doctrine:section sec-02 -->
## Defined terms

The terms this slice adds (DEC-079). They enter PRD-002 at reconciliation.
"Frame" stays reserved (PRD-002); "anchor" keeps its meaning, a group's
anchor.

| term | meaning |
|---|---|
| selection | The general mechanism (CPT-005): a marker on a cell's layout, held outside the tree and naming a window. Each has a kind, which fixes its owner, what it stands for and what happens when it stops applying. |
| seat selection | The kind this slice builds. One per seat: its focused window, or one of that window's ancestor containers. Container-level commands act on it. When it no longer applies, it is the focused window. Unqualified, in command and user text, *the selection* means this. |
| selection's window | The window a selection names and is resolved from. |
| selection outline | The drawn marker of a seat selection that is a container: four strips inside its container entry's rect (DEC-077). |

Derived names, not terms: style keys `:selection-width` and
`:selection-colour`; chrome key `(:selection edge)`.

Existing terms used here (PRD-002): lineage, edit target, container entry,
focus, current seat, chrome item, ring.

<!-- doctrine:section sec-03 -->
## The selection mechanism

CPT-005 gives every selection kind five parts. This slice builds the shape
with one kind, the seat selection, and maps the other two kinds onto it on
paper only (DEC-067).

**The seat selection in CPT-005's shape.**

| part | seat selection | where |
|---|---|---|
| owner | a seat, one slot | `%selection` slot, `src/wm/seat.lisp` (§ Seat state and commands) |
| selection's window | the seat's focused window when the selection was made | private field of `seat-selection` |
| resolver | `selected-lineage`: the window's lineage, cut at the selected level, clamped at the root (DEC-064) | `src/model/selection.lisp` |
| validity check | at read time, inside the resolver: the window is the seat's focus, the cell's tree is `eq` to the stored tree, and the seat's stored focus history is `eq` to the stored history (DEC-069, DEC-083) | `src/model/selection.lisp` |
| policy on a failed check | void: the selection is the focused window, level 0 (DEC-069) | same |
| consumed by acting | no: container-level commands keep it (DEC-073) | same |
| drawn marker | the selection outline, while the selection is a container (DEC-077) | `selection-outline`, `src/model/chrome.lisp` |

No writer resets the selection. Focus changes, tree edits and seat removal
each make the check fail, or drop the seat record (DEC-019, DEC-058,
DEC-007).

**The insertion hint on paper (DEC-025).** It exists as its own mechanism
and stays so; IMP-048 may move it onto this shape.

| part | insertion hint today |
|---|---|
| owner | the cell, one slot (`cell-hint`, `src/wm/cell.lisp:65-76`) |
| selection's window | the hint's target |
| resolver | `tree-insert`'s `(:beside target side)` position, through the target container's beside handler (`insert-beside`, `src/model/tree.lisp:255-268`) |
| validity check | at the insert: the target is the focused window (`policy-position`, `src/model/tree.lisp:203-212`) |
| policy | consume: `take-hint` clears it, used or not (`src/wm/cell.lisp:74-76`) |
| drawn marker | none yet |

One difference from the shape: `cell-remove-windows` clears a hint whose
target is removed (`src/wm/cell.lisp:100-102`), a writer-side reset. The read-time
check already makes such a hint lapse, so IMP-048 can drop that writer.

**The ambient selection on paper (IDE-002, CPT-005).** Owner: a layout
scope, such as a monocle container's subtree. Cardinality: exactly one while
its scope exists. Resolver: a window within the scope. Check: the window is
still in the scope. Policy: repair, falling back to a default window of the
scope. Drawn: always, or while relevant. It would hold its own
representation and resolver, as the seat selection does; it shares the five
parts, not code.

**What the shape asks of a new kind.** A slot on its owner holding an opaque
value; one L1 file that owns the value's fields, its resolver and its check;
a policy expressed in the resolver's answer for a failed check; and a
producer in `desired-chrome` for its marker. No kind registry is built: one
kind does not justify one (DEC-067).

<!-- doctrine:section sec-04 -->
## Representation and resolver

**L1, new `src/model/selection.lisp`.** It is the only code that reads the
selection's fields (DEC-064). The struct's constructor and readers are not
exported; the five functions below are.

```lisp
(defstruct (seat-selection (:constructor make-seat-selection
                                (window levels tree history))
                           (:copier nil) (:predicate nil))
  "A seat selection: WINDOW, the selection's window; LEVELS, how many levels
above it, 0 being the window; TREE, the cell tree and HISTORY, the seat's
stored focus history, it was made or last acted under. Immutable. Read only in
this file (DEC-064)."
  (window nil :read-only t)
  (levels 0 :type (integer 0) :read-only t)
  (tree nil :read-only t)
  (history nil :read-only t))
```

Every function takes the stored value (a `seat-selection` or nil), the cell's
current tree, the seat's focus (a window or nil) and the seat's stored focus
history (DEC-083). The caller never inspects the value. HISTORY is compared
with `eq` only; it is the stored history, not the effective one a pending
switch shows (DEC-058), read through `seat-stored-history`
(§ Seat state and commands).

**The resolver (DEC-064, DEC-069, DEC-083).**

```lisp
(defun selected-lineage (selection tree focus history)
  "The lineage in TREE of what SELECTION stands for, given FOCUS and HISTORY:
FOCUS's lineage from the selected level up. The level is SELECTION's when it
applies (its window is FOCUS, its tree is TREE and its history is HISTORY);
otherwise 0. TREE's lineage, (TREE), without a FOCUS; nil when FOCUS is not in
TREE.")
```

It is built on `lineage` (`src/model/tree.lisp:82-92`), which returns
`(window parent … root)`, nil when absent.

| input | returns |
|---|---|
| FOCUS nil | `(list tree)`: the root, as DEC-020's no-focus rule gives `:root` today |
| FOCUS not in TREE | nil: nothing to act on (DEC-020) |
| SELECTION nil, or its window is not FOCUS, or its tree is not `eq` TREE, or its history is not `eq` HISTORY | `(lineage tree focus)`: void, level 0 (DEC-069, DEC-083) |
| SELECTION applies, levels *k* | `(nthcdr k l)`, *l* = `(lineage tree focus)` |

*k* never exceeds *l*'s last index: `raise-selection` clamps at the root, the
selection applies only to the tree it stored, and step 5 below only lowers.
The resolver therefore needs no clamp (DEC-064's clamp lives in raise).

Every new selection names FOCUS. Where the old one applied, its window was
FOCUS already.

The `eq` tests are sound because trees and histories are immutable values.
`edit-tree` is the tree's only writer (`src/wm/cell.lisp:60-63`, ADR-004), so
every edit that changes the tree, and is not made through the selection,
replaces it. An edit that changes nothing returns the same tree and keeps the
selection. Every
`focus-window` conses a new history, even for the window already focused
(`history-raise`, `src/model/focus-history.lisp:10-15`; `src/wm/seat.lisp:39-43`),
so every focus change voids the selection for good (DEC-083).

**Raise and lower (DEC-064).**

```lisp
(defun raise-selection (selection tree focus history)
  "The selection one level above SELECTION's, clamped at the root, made in
TREE under HISTORY, naming FOCUS. SELECTION itself when FOCUS is nil or not in
TREE.")

(defun lower-selection (selection tree focus history)
  "The selection one level below SELECTION's, floored at FOCUS, made in TREE
under HISTORY, naming FOCUS. SELECTION itself when FOCUS is nil or not in
TREE.")
```

Both start from the level the resolver gives, so a void selection raises to
level 1. Both store TREE and HISTORY, which makes the result apply until the
next edit or focus change.

**Acting through the selection (DEC-073).**

```lisp
(defun edit-through-selection (selection tree focus history fn)
  "Apply FN, a container-to-container function, to the container SELECTION
stands for in TREE: a selected container itself, or the container holding a
selected window. Returns (values new-tree new-selection). NEW-TREE is
normalised. NEW-SELECTION names FOCUS, stores NEW-TREE and HISTORY, and lowers its level by the number of levels the edit removed from FOCUS's
lineage, floored at 0. TREE and SELECTION unchanged when the resolver gives
nil; NEW-SELECTION is nil without a FOCUS.")
```

Steps:

1. `l` = `(selected-lineage selection tree focus history)`; nil → return the
   inputs.
2. The target lineage is `l` when `(first l)` is a container, else
   `(rest l)`: a selected window stands for its container, as an edit target
   does (DEC-020, DEC-073). Levels 0 and 1 therefore reach the same
   container.
3. `new-tree` = `(edit-lineage target fn)`.
4. Without FOCUS, return `(values new-tree nil)`.
5. `shortening` = `(length (lineage tree focus))` −
   `(length (lineage new-tree focus))`. The level becomes
   `(max 0 (- k shortening))`, *k* being the level the resolver used.

Step 5 is the lineage-length adjustment of DEC-073. On a canonical tree only
the edited container can collapse: `normalise` collapses a transparent
container with one child (`collapsible-p`, `src/model/tree.lisp:417-421`), and
FN changes no child count. Every edit normalises, but a rule's traits
redefined at the REPL can leave a stored tree non-canonical until its next
edit; step 5 may then lower the selection one level too far. The outline shows
it, and one `select-parent` restores it. Examples:

| tree before (focus `w`) | level | edit | tree after | new level, stands for |
|---|---|---|---|---|
| `(share-h () x (tabbed () w))` | 1 (the tabbed) | set its rule to a transparent one | `(share-h () x w)` | 0, `w`, which replaced it |
| `(share-h () x (tabbed () (share-v () w y)))` | 2 (the tabbed) | the same | `(share-h () x (share-v () w y))` | 1, the share-v, which replaced it |
| `(share-h () x (share-v () w y))` | 1 | any rule edit without collapse | same shape | 1, the share-v |

**The edit primitive (`src/model/tree.lisp`).** `edit-container`
(`:162-169`) resolves a DEC-020 target to a lineage and then normalises the
replanted tree. The second half becomes its own function, and both
`edit-container` and `edit-through-selection` call it:

```lisp
(defun edit-lineage (lineage fn)
  "The root of LINEAGE, normalised, with FN (container to container) applied
to LINEAGE's first item.")
```

DEC-020's target type gains no selection form (DEC-064). Explicit targets
keep `edit-container`; the selection path enters at `edit-lineage`.

**The marker's input.**

```lisp
(defun outlined-container (selection tree focus history)
  "The container SELECTION stands for in TREE when it is a container, level 1
or above; nil at level 0, when void, or without a FOCUS in TREE.")
```

It is `(first (selected-lineage …))` when that is a container. With FOCUS nil the resolver gives the root, but there is no
selection to draw, so it answers nil.

<!-- doctrine:section sec-05 -->
## Seat state and commands

**L2, `src/wm/seat.lisp`.** The seat struct (`:7-21`) gains one slot,
private to seat.lisp as `%focus-history` is, and the file three defuns. The
selection is read and written through `seat-selection` and
`(setf seat-selection)`: wm.lisp loads before seat.lisp, so its callers need
defuns, not the struct's accessor (RV-037 F-1).

```lisp
(%selection nil)  ; the seat selection, or NIL; opaque here (src/model/selection.lisp)

(defun seat-selection (seat)
  "The selection SEAT has made, or NIL, as when SEAT is NIL; opaque here
(src/model/selection.lisp).")

(defun (setf seat-selection) (selection seat)
  "Make SELECTION SEAT's selection, replacing any; return SELECTION.")

(defun seat-stored-history (seat)
  "SEAT's stored focus history, ignoring a pending switch; NIL when SEAT is
NIL. For identity checks only (DEC-083): compare it with EQ.")
```

The history slot is private to `seat.lisp` (DEC-008 note), so the stored
history leaves the file through this reader; `seat-focus-history` gives the
effective history, which a pending switch changes (`:29-33`, DEC-058).

Each seat has its own selection (DEC-081). Commands use the current seat's,
as they use its focus (DEC-008). No reset code is added: `focus-window`,
`forget-window` and `mark-seat-removed` (`:39-64`) stay as they are. A focus
change fails the resolver's check (DEC-069, DEC-083); seat removal drops the
slot with the record at reap (DEC-007).

**L5, `src/commands/commands.lisp`.** Two writers of the slot, both here:

```lisp
(defun change-selection (function)
  "Store in the current seat the selection FUNCTION returns from the seat's
selection, the current cell's tree, the seat's focus and its stored history.
Does nothing without a seat.")

(defun select-parent ()
  "Select the container one level above the current seat's selection, stopping
at the root."
  (change-selection #'raise-selection))

(defun select-child ()
  "Select one level below the current seat's selection, stopping at the
focused window."
  (change-selection #'lower-selection))

(defun edit-selected-container (fn)
  "Apply FN, container to container, to the container the current seat's
selection stands for in the current cell, and keep the selection (DEC-073):
the new tree goes to the cell, the new selection to the seat. Without a seat,
edits the root.")
```

`edit-selected-container` calls `edit-tree` with a function that runs
`edit-through-selection` on the tree it is given, keeps the new selection,
and returns the new tree; then it stores the kept selection. The selection is
resolved inside the edit, against the tree it edits (DEC-064). Both writes
happen in one command on the WM thread, so no reader sees one without the
other (ADR-002).

**Container-level commands (DEC-073, DEC-069).** `set-rule` and `cycle-rule`
(`:132-145`) keep their lambda lists' meaning: with no TARGET they act on
the default; with one they act on it. The default changes from
`focused-target` to the selection:

```lisp
(defun edit-command-container (fn target target-p)
  "With TARGET-P, apply FN to the container TARGET names (DEC-020); the edit
voids the selection. Otherwise apply it through the current seat's selection."
  (if target-p
      (edit-tree (current-cell) (lambda (tree) (edit-container tree target fn)))
      (edit-selected-container fn)))

(defun set-rule (rule &optional (target nil target-p))
  (check-type rule symbol)
  (edit-command-container (lambda (container) (container-with-rule container rule))
                          target target-p))

(defun cycle-rule (&optional (target nil target-p))
  (edit-command-container (lambda (container)
                            (container-with-rule container
                                                 (next-rule (container-rule container))))
                          target target-p))
```

- `set-rule` checks RULE as `tree-set-rule` does; the check comes first, so
  an absent target still signals.
- `container-with-rule (container rule)` moves out of `tree-set-rule`'s
  lambda (`src/model/tree.lisp:376-385`), which then calls it. One place
  sets a rule.
- `cycle-rule` reads the rule inside the edit, from the container it
  changes. Today it resolves the container first and edits second
  (`:140-145`); the two steps collapse into one.
- `cycle-root-rule` stays `(cycle-rule :root)` (`:153-156`). An explicit
  target does not act through the selection, so it voids it (DEC-073).
- `focused-target` (`:128-130`) loses its callers; its `:root` fallback is
  now the resolver's no-focus row. It is removed. SL-007 also edits it
  (RV-022 F-13); whichever slice lands second absorbs the other.
- Behaviour with no selection is unchanged: a void selection is level 0,
  which reaches the container holding the focus, or the root without a
  focus, or nothing for a focus outside the tree (DEC-020).

No other command changes. Window-level commands and focus moves act on the
focused window as now; they void the selection by DEC-069's check (DEC-074).

**Default bindings (DEC-080).** `*root-keymap*` (`:290`) gains
`("Super+i" select-parent)` and `("Super+Shift+i" select-child)`. Neither key
is bound today.

<!-- doctrine:section sec-06 -->
## The selection outline

The primary seat's selection, while it is a container, is drawn as four
strips inside its container entry's rect (DEC-077, DEC-081). The chrome
pipeline is SL-005's: a pure `desired-chrome`, reconciled by key in
`chrome-operations`, applied by `src/wm/chrome.lisp` (DEC-041, DEC-043).

**Pure input (L1, `src/model/chrome.lisp`).** `desired-chrome`
(`:437-443`) gains a required fifth argument, the selected container or nil:

```lisp
(defun desired-chrome (plan size-of label-of focused selected)
  "The chrome PLAN asks for: its ring strips, then its tab bars, then the
selection outline of SELECTED, a container of PLAN's tree or nil.")
```

The outline comes last, after the bars, matching its stacking order.

**The producer (L1, `src/model/chrome.lisp`).**

```lisp
(defun selection-outline (plan container)
  "The selection outline of CONTAINER in PLAN: four chrome items keyed
(:selection edge), :top :bottom :left :right, each a strip of the style's
selection width inside CONTAINER's entry rect, filled with its selection
colour, at a (:screen x y) origin. None when CONTAINER is nil or has no entry
in PLAN, or its entry is hidden, PLAN has no style, the width is 0, or the
rect inset by the width has no area.")
```

- **Entry lookup.** The entry is found by `eq` among PLAN's visible
  entries, as `active-window` finds one among all entries (`:403-410`). A
  hidden entry draws nothing, as a hidden bar does. One helper owns that
  rule, and both producers use it:

  ```lisp
  (defun visible-entries (plan)
    "PLAN's visible container entries, in plan order.")
  ```

  `placed-bars` (`:188-200`) iterates `(visible-entries plan)`, and
  `bar-box` (`:173-186`) loses its `container-entry-visible-p` test and the
  "ENTRY is hidden" clause of its docstring. Bars are unchanged: a hidden
  entry never gave a bar, and `bar-drop` reads only placed bars.
  `selection-outline` finds its entry in `(visible-entries plan)`.
  `active-window` keeps its own lookup over all entries, since a label
  follows hidden containers too. The selection is resolved in the
  plan's tree, so a stale plan voids it and draws nothing (DEC-077). An `eq`
  entry lookup alone would not do this, because unedited subtrees are shared
  between trees.
- **Geometry.** With *w* the selection width and *r* the entry's rect,
  `(strip-rect edge (inset-rect r w w w w) w)` for each edge
  (`strip-rect`, `:228-237`; `inset-rect`, `src/model/geometry.lisp:23-30`).
  `strip-rect` places strips outside the rect it is given, so on the inset
  rect they lie inside *r*. The top and bottom strips own the corners. The
  rect lies mid-gap (DEC-077), so the outline never covers a neighbouring
  container.
- **Picture.** One fill of the whole strip: `(fill-steps (list 0 0 width
  height) colour)` (`:71-76`). A transparent colour gives an empty picture.
- **Key.** `(:selection edge)`, built by a new constructor `(selection-key
  edge)` beside `ring-key` and `bar-key`; `chrome-key-kind` returns
  `:selection` for it and its docstring names the third kind. No edge reader
  is added: nothing reads a selection key's edge, since `raise-screen-chrome`
  matches on kind and the strip's position is in its origin. At most one
  outline is drawn, so the key claims no container identity (DEC-042).
  Per-seat outlines would add the seat to the key (DEC-081).
- **Why no area check per strip.** The inset rect having area makes all
  four strips at least 1 by 1, which `buffer-layout` requires
  (`src/wm/chrome.lisp:46-60`, `chrome-side`).

**Resolving the selection for render (L2, `src/wm/wm.lisp`).** `render`
(`:227-238`) assembles `desired-chrome`'s arguments inline, and the headless
chrome fixture repeats that assembly (`desired-chrome-keys`,
`t/chrome-headless.lisp:674-682`). One function now does it, and both call
it:

```lisp
(defun wm-desired-chrome (wm)
  "The chrome the current cell's stored plan asks for, drawn for the primary
seat: its focus rings and its selection outline (DEC-008, DEC-081).")
```

It reads the plan with `cell-plan`, and the container with
`(outlined-container (seat-selection seat) (plan-tree plan) (seat-focus seat) (seat-stored-history seat))`
for the primary seat, nil without one. The selection is resolved in the
plan's tree, not the cell's. When the cell's tree has changed since the plan,
the plan's tree is not the selection's stored tree, the selection voids, and
nothing is drawn (DEC-077).

**`plan-tree` (L1, `src/model/plan.lisp`).**

```lisp
(defun plan-tree (plan)
  "The tree PLAN was evaluated from: its first container entry's container;
nil for a plan with no container entries.")
```

Container entries come in tree pre-order, root first (`plan`,
`src/model/plan.lisp:23-32`), so the first entry's container is the root.

**Applier (L2, `src/wm/chrome.lisp`).**

| site | today | change |
|---|---|---|
| `give-chrome-role` (`:232-250`) | closed `ecase`: `:ring` decoration, `:bar` shell surface + node + empty input region | `ecase` on the origin's kind: `:window` gives a decoration on its window, `:screen` gives a shell surface, node and empty input region; called with the item's origin (`create-chrome`, `:282`, already has it), as `place-chrome` switches (DEC-041, DEC-077 note) |
| `raise-tab-bars` (`:342-351`) | raises live `(:bar n)` surfaces in ascending *n* | renamed `raise-screen-chrome`: bars as now, then the live `(:selection edge)` surfaces, so the outline is above windows and bars (DEC-077) |
| `window-chrome-p` (`:158-162`) | matches `(:ring window …)` only | no change: a `(:selection edge)` key never matches a window |
| `place-chrome` (`:215-224`) | `:screen` origin sets the node position | no change |
| `chrome-surface` docstring (`:9-15`) | names ring strips and tab bars | names the outline strips |

The empty input region lets pointer input pass through to the windows below
(`clear-input-region`, `:226-230`). No new painter step: the picture is fills
only (DEC-041, DEC-077).

**Style (L1, `src/model/style.lisp`; DEC-079).** Two slots, with the same
checks as their neighbours:

| key | check | zero style | meaning |
|---|---|---|---|
| `:selection-width` | `checked-count` | 0 | strip width in pixels; 0 draws no outline |
| `:selection-colour` | `checked-colour` | 0 (transparent) | strip colour |

`%make-style`, `make-style` (`:113-128`) and `style-with` (`:130-143`) gain
both keys. The zero style still yields today's plans and chrome.

**Defaults (left to drafting by DEC-077).** `default-style`
(`src/wm/cell.lisp:16-29`) sets `:selection-width 3` and
`:selection-colour "#83a598"`. The width is a plain value, not derived from
the gap share:

- A derived width couples two style keys, and a zero gap would make the
  outline vanish.
- A width at most `floor(inner-gap / 2)` keeps the outline inside the gap,
  clear of every window's border box (DEC-037). The default gap is 8, so 3
  leaves one pixel of gap between outline and rings.
- A wider outline is still correct: it draws above the windows it overlaps.

The colour differs from the focused ring colours (`#fabd2f`, `#d79921`), so
the outline does not read as focus. Both values are taste; no test reads
them.

<!-- doctrine:section sec-07 -->
## Interactions and lifetime

Every row follows from the resolver's check (DEC-069, DEC-083); none needs code
outside § Representation and resolver and § Seat state and commands.

| event | effect on the seat selection | why |
|---|---|---|
| `select-parent` / `select-child` | level ±1, clamped; stores the current tree and history | DEC-064, DEC-083 |
| `set-rule` / `cycle-rule` with no target | acts on the selection's container; kept, tree and history stored, level lowered by any collapse | DEC-073 |
| `set-rule` / `cycle-rule` with a target; `cycle-root-rule` | acts on the target; voids | explicit target edits the tree outside the selection (DEC-069, DEC-073) |
| focus move: directional, next/previous, `focus-last`, a committed switch | voids for good | the stored history is a new list (DEC-074, DEC-083) |
| window-level command: move, swap, promote, resize, split, group | acts on the focused window as now; voids if it edits the tree | DEC-074. `split` sets the hint and edits nothing, so the selection stays |
| close: the selection's window closes | voids | focus falls back to another window (DEC-008) and the tree is edited |
| a new window is adopted | voids | the tree is edited and the primary seat's focus moves (`adopt-window`, `src/wm/wm.lisp`) |
| another seat edits the tree | voids | the tree is not `eq` (DEC-069) |
| a REPL tree edit | voids | same |
| a pending switch (Super+Tab) | voids while the candidate is not the selection's window; a cancel restores it, a commit voids it | the stored history is unchanged while the switch is pending, so validity rests on the window-is-focus test against the effective history (DEC-058, DEC-083) |
| cell switch | voids | a different tree (DEC-069). Only one cell exists today (`current-cell`, `src/wm/wm.lisp:80-83`) |
| seat removed | dropped with the seat record at reap | DEC-007 |
| tree edited after arrange, before render | outline not drawn this render | the plan's tree is not the selection's (DEC-077) |
| non-primary seat selects a container | commands act on it; no outline | DEC-081 |
| selection at level 0 | focus ring marks the window; no outline | DEC-077 |

A void selection is not cleared from the slot; it stays stale and reads as
level 0. The next `select-parent` starts again from the focused window.

A selection voided by a focus move does not revive when focus returns to its
window: the stored history has changed (DEC-083). Restoring an earlier tree
object at the REPL restores a selection made in it (DEC-069 compares by
`eq`).

**`split` keeps the selection.** `split` writes the cell's hint, not the tree,
and changes no focus, so the check still passes and the outline stays. It does no harm: the hint
targets the focused window, not the selection. Noted here because it is the
one window-level command that does not void. DEC-074 lists `split` among the commands whose edit voids; by DEC-069 and DEC-083 it does not, because it makes no edit and moves no focus.

<!-- doctrine:section sec-08 -->
## Verification

Decisions are tested as pure functions; WM-level tests run commands on a test
WM without river; one headless river test covers what only river shows: the
outline's role, input region and stacking. No test reads the default keymap,
`default-style`, or the default `*rules*`: styles are built in the test,
rules are bound with `with-rules` / `with-rule-traits`
(`t/tree-literal.lisp:48-107`), and trees come from `tree-of` literals.

**Pure: `t/selection.lisp` (new, unit).**

| test | checks |
|---|---|
| resolver table | each row of § Representation and resolver: no focus → `(tree)`; focus absent → nil; nil, other-window, other-tree and other-history selections → level 0 (histories built with `history-raise`, so a re-focus of the same window is a new list); a valid level *k* |
| raise and lower | from void, raise gives level 1; repeated raises stop at the root; lower floors at the window; both return the input for a nil or absent focus; both store the given tree and history, so the result applies to them and not to an edited tree or a later history |
| root clamp | raises past the root stay at the root |
| non-root collapse | a level-2 selection whose level-1 container collapses resolves to a non-nil lineage |
| levels 0 and 1 reach one container | `edit-through-selection` at level 0 and level 1 edits the same container; level 2 edits the grandparent (DEC-073) |
| acting keeps the selection | the new selection applies to the new tree and the same history, at the same level, with the same window; from a nil or void selection it names FOCUS |
| collapse adjustment | the two collapse rows of § Representation and resolver, with a test rule made transparent by `with-rule-traits` |
| no focus | edits the root; the new selection is nil |
| outline input | `outlined-container` is nil at level 0, when void and without a focus; the container at level ≥ 1 |

**Pure: `t/chrome.lisp`.** `selection-outline` and `desired-chrome`, with a
style built by the test (`test-style`, `t/fixtures/styles.lisp:5`):

- four items keyed `(:selection edge)`, `(:screen x y)` origins, each strip
  inside the entry rect, together covering its inside border of width *w*,
  each picture one fill in the style's colour (checked with `is-chrome`,
  `t/tree-literal.lisp:261`);
- none for nil, for a container without an entry in the plan (a container of
  another tree), for a hidden entry whose rect has area
  (`overlay(a, share-v(b, c))` with `a` active), for width 0, for an inset
  rect without area, for a plan without a style;
- stale plan: a plan of tree T0 and a selection made in T1, sharing the
  selected subtree, give no outline through `outlined-container` with
  `plan-tree` (the `wm-desired-chrome` path);
- `visible-entries` gives the visible entries of an overlay plan in plan order; the existing tab-bar tests and properties pass unchanged, so moving the hidden test out of `bar-box` keeps bars as they were;
- `desired-chrome` appends the outline after the bars, and with nil gives
  today's items.

**Pure: `t/style.lisp`.** `make-style` checks both keys like their
neighbours; `style-with` keeps them; the zero style has width 0.

**Property: `t/properties.lisp`.** The fill-overlap property (`chrome-fills-do-not-overlap`, `:941`)
passes nil. Inside the chrome-operations round trip (`:1030-1052`) only, the
style is wrapped with `style-with` and `:selection-width (random-between 1 4)
:selection-colour (first (random-colour-pair))`, and a random container of
the plan's tree, or nil, is passed as SELECTED to both `desired-chrome`
calls. A counter of trials whose operations `:move` or `:draw` a
`(:selection edge)` key must end positive, as the existing `trials-with-*`
counters do. `gen-chrome-style` stays unchanged.

**WM-level: `t/commands.lisp`.** On `make-test-wm` (`t/fixtures/wm.lisp:23`),
through `run-command` and `run-command-as`, with rules given explicitly:

- `select-parent` twice then `set-rule` changes the grandparent container
  of the focus, on a three-level tree (the slice's VH case, without river);
- after two `select-parent`s, two `cycle-rule`s each step the
  grandparent's rule through the bound `*rules*`; the parent's rule does not
  change;
- `set-rule` with a non-symbol signals `type-error`, with and without a
  target;
- select a container on `a`; start a switch and step to `b`: commands now
  resolve at level 0. Cancel: the selection applies again. Repeat with a
  commit: it is void (here or in `t/modes.lisp`, beside `switcher-cancel`);
- after a focus move, a window-level edit, an explicit target or
  `cycle-root-rule`, `cycle-rule` acts on the focus's container again;
- after focus leaves the selection's window and returns with no tree edit,
  `cycle-rule` acts on the focus's container, not the old selection
  (DEC-083);
- two seats keep independent selections (DEC-081);
- existing `set-rule` / `cycle-rule` tests pass unchanged: no selection
  behaves as today;
- no test checks the two DEC-080 bindings: they are shipped configuration,
  and no test depends on the default config (SL-007 deleted
  `*default-bindings*` for that reason). The commands' export is checked by
  `*facade-exports*` (§ Code impact); the bindings by the human check below.

**Headless river: `t/chrome-headless.lisp`.** In `with-chrome-session`,
with the test's style given a selection width and colour
(`chrome-test-style`, `t/chrome-headless.lisp:649`):

1. Focus `b` (inside the tabbed container) and run `select-parent`. The live
   table gains the four `(:selection edge)` keys; each was given a shell
   surface (`get_shell_surface` in the request record) and an empty input
   region; in the render's request record its `place_top` comes after the
   bar's.
2. Focus `c`. The outline keys leave the live table and are unmapped by a
   null attach (`check-null-attaches`).

`desired-chrome-keys` (`:674-682`) calls `wm-desired-chrome`, so the fixture
and `render` share one assembly.

**Manual (VH).** In a session, build `share-h(a, share-v(b, tabbed(c, d)))`.
Focus `c`, press Super+i twice: the outline moves from the tabbed container
to the share-v. Press Super+w: the share-v's rule cycles, the outline stays.
Press Super+Shift+i: the outline returns to the tabbed container. Click a
window under an outline strip: the click reaches the window. Focus `a`: the
outline goes.

<!-- doctrine:section sec-09 -->
## Code impact

| path | layer | change |
|---|---|---|
| `src/model/selection.lisp` (new) | L1 | `seat-selection` struct (private); `selected-lineage`, `raise-selection`, `lower-selection`, `edit-through-selection`, `outlined-container` |
| `src/model/tree.lisp` | L1 | `edit-lineage` split out of `edit-container`; `container-with-rule` split out of `tree-set-rule` |
| `src/model/plan.lisp` | L1 | `plan-tree` |
| `src/model/chrome.lisp` | L1 | `desired-chrome` gains SELECTED; `selection-outline`; `visible-entries`, used by it and `placed-bars`; `bar-box` drops its own visible test; `selection-key`; `chrome-key-kind` and item docstrings name `:selection` |
| `src/model/style.lisp` | L1 | slots and keys `:selection-width`, `:selection-colour` in `%make-style`, `make-style`, `style-with` |
| `src/wm/seat.lisp` | L2 | seat slot `%selection` with `seat-selection` / `(setf seat-selection)`; reader `seat-stored-history` (DEC-083) |
| `src/wm/wm.lisp` | L2 | `wm-desired-chrome`; `render` calls it and `raise-screen-chrome` |
| `src/wm/chrome.lisp` | L2 | `give-chrome-role` chooses the role by origin kind and takes the item's origin, its caller `create-chrome` passing it; `raise-tab-bars` → `raise-screen-chrome`; `chrome-surface` docstring |
| `src/wm/cell.lisp` | L2 | `default-style` sets the two selection keys |
| `src/commands/commands.lisp` | L5 | `change-selection`, `select-parent`, `select-child`, `edit-selected-container`, `edit-command-container`; `set-rule` and `cycle-rule` default to the selection; `focused-target` removed; two root bindings |
| `src/packages.lisp`, `t/layers.lisp` | — | exports of the new L1, L2 and L5 names; `select-parent` and `select-child` in the facade list (`*facade-exports*`); orrery.model also exports `edit-container` and `container-with-rule` (called from orrery.commands) and `plan-tree`; orrery.model and the facade export `style-selection-width` and `style-selection-colour` |
| `orrery.asd` | — | `src/model/selection.lisp` after `tree`; `t/selection.lisp` |
| `README.md` | docs | the default keys list gains `i` and `Shift+i`; the `w` row (`:70-71`) reads "the selection's container"; the source-map row for `commands.lisp` (`:335`) names `select-parent`, `select-child`; a paragraph "Once, after SL-008: start a fresh Lisp image again", beside the SL-004 and SL-005 ones (`:133-139`): the structs `seat` and `style` change layout |
| `t/selection.lisp` (new) | unit | § Verification |
| `t/chrome.lisp`, `t/style.lisp`, `t/properties.lisp` | unit, property | § Verification; existing `desired-chrome` calls pass nil |
| `t/commands.lisp` | WM-level | § Verification |
| `t/chrome-headless.lisp` | integration | `desired-chrome-keys` via `wm-desired-chrome`; the outline steps |
| `t/chrome-applier.lisp` | unit | the raise test follows the rename to `raise-screen-chrome` and covers the selection strips (PHASE-04/EX-2) |
| `scripts/perturb-defaults.lisp` | POL-002 | the perturbed style sets `:selection-width` and `:selection-colour` (PHASE-04/EX-3) |

`src/session/keymaps.lisp` and `src/wm/paint.lisp`, named in the slice's
coarse surface, do not change: the bindings live in `commands.lisp`, and the
outline's picture is fills, which the painter already draws.

**SL-007 overlap.** SL-008 is implemented after SL-007. Its file:line
citations, fixture paths and names are refreshed against the post-SL-007
code (SL-007 phases 1-11 complete). The surfaces both slices touch:

| surface | SL-007 | SL-008 meets it as |
|---|---|---|
| `src/commands/commands.lisp` | one private `focused-window`; `focused-target` is `(or (focused-window) :root)`; `*entry-policy*`; `enter-keymap`, `leave-keymap` move here | `focused-target` removed; the selection commands and two root bindings added |
| `src/model/tree.lisp` | renames (DEC-063, DEC-078); `reorder-window`; insertion split into `fresh-child`, `insert-at`, `insert-beside`; the `hint` struct | `edit-lineage` and `container-with-rule` split out |
| `src/model/chrome.lisp` | key constructors `ring-key`, `bar-key` and readers `chrome-key-kind`, `chrome-key-window`, `chrome-key-edge`, `chrome-key-ordinal`; wrappers `ring-strips`, `tab-bars` deleted; `placed-ring-strips` → `ring-strips`, `placed-tab-bars` → `tab-bars` | SL-008 adds the constructor `selection-key` and the kind `:selection` (§ Selection outline); `placed-bars`, `bar-box`, `desired-chrome` change |
| `src/wm/chrome.lisp` | `window-chrome-p`, `give-chrome-role` and `raise-tab-bars` read keys through the readers | `give-chrome-role` dispatches on origin kind; `raise-tab-bars` → `raise-screen-chrome` |
| `t/fixtures.lisp` | split into `t/fixtures/*`; `make-test-wm` moves to `t/fixtures/wm`, `test-style` to `t/fixtures/styles` | § Verification's fixture citations move with them |
| `t/headless.lisp` | `with-orrery` takes `:style` (default the zero style); `with-session` passes it through; tests independent of default config | the outline's integration steps pass their style as `:style` |
| `t/commands.lisp` | `*default-bindings*` deleted (a copy of the shipped keymap) | no binding test: DEC-080's bindings are shipped config, checked by hand (§ Verification) |
| tree-wide | the § Names renames and the CHR-010, RV-022, RV-029 renames | names in this design follow them |

**Records to reconcile.**

| record | change |
|---|---|
| DEC-029 | "intermediate ancestors stay unreachable by key" is superseded: `select-parent` reaches them; `cycle-root-rule` stays as a shortcut |
| DEC-020 | note: container-level commands also reach a container through the seat selection's resolver; the target type is unchanged (DEC-064) |
| DEC-037 | "containers have no rings until selection" answered without a ring: the selection outline is separate chrome (DEC-077) |
| SPEC-002 | § Tree edits (`edit-lineage`; container edits through the seat selection); and either § Command surface's set-rule row plus OQ-1 "Container selection" (committed text), or § Concerns' "Container selection" bullet (in-flight rewrite), whichever stands at reconciliation |
| DEC-077 | applier: role follows origin; no key-kind branch (DEC-077 note); `window-chrome-p` needs no branch; only the raise step changes |
| DEC-077 | note: stale-plan suppression is by resolving in the plan's tree, not by entry absence |
| DEC-041 | note: `desired-chrome` gains a fifth argument, the selected container or nil (DEC-077) |
| DEC-069 | note: `eq` admits A→B→A: a restored tree object restores its selection |
| DEC-064 | note: the clamp lives in raise; a stored level never exceeds the stored tree's depth (DEC-069, DEC-073), so the resolver needs none |
| DEC-011 / DEC-030 | binding tables gain Super+i and Super+Shift+i (DEC-080) |
| DEC-008 | note: the seat selection is per seat; rendering draws the primary seat's (DEC-081) |
| DEC-074 | note: `split` edits no tree, so it keeps the selection (§ Interactions) |
| PRD-002 | four terms (§ Defined terms, DEC-079) |
| CPT-005 | note: the insertion hint's writer-side clear (§ The selection mechanism) |

