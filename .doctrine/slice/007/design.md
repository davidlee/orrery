<!-- doctrine:section sec-01 -->
## Overview

This slice is a behaviour-preserving refactor. It acts on two design-quality
code reviews: RV-022 (findings F-1..F-15, on SL-004's directional moves and
focus) and RV-029 (F-1..F-11, on the code SL-005, SL-006 and IMP-039 added
since). It also takes three riders that touch the same code: IMP-036 (no test
may depend on the default config), CHR-006 (one definition of the most recently
focused child) and CHR-010 (one helper for "the neighbour of a child along an
axis"). The coverage table in § Verification maps every finding and rider to
its change.

**What changes.** No user-visible behaviour changes. The changes are:

- **Model module shape.** The side vocabulary gets its own file,
  `src/model/side.lisp`. Directional focus (`plan-neighbour` and its geometry)
  moves out of `src/model/direction.lisp` into `src/model/neighbour.lisp`. One
  function, `recent-child`, answers "which child holds the most recent focus".
- **Names.** "Position" means only a *tree position* or a *container
  position*, the two terms PRD-002 defines. The placement variables become
  *policies*. `move-window` becomes `reorder-window`. `group-children`'s
  child-struct parameters stop borrowing the window words `anchor` and
  `members`.
- **Decomposition.** `tree-insert`, `take-step` and `climb-beside` are split
  into named helpers.
- **Surface and layering.** The insertion hint becomes a model value. Test-only
  exports leave the public surface. The chrome item key gets model-owned
  readers. `enter-keymap` and `leave-keymap` move to the commands file.
- **Tests.** Shared helpers move into a `t/fixtures/` module. Each test binds
  the config it relies on. The property suite drives the real WM in place of a
  test-only imitation of it.

**Why it matters.** Each finding is a place where the code says two things with
one name, holds one idea in two places, or tests something other than the code
that runs. Each one makes a later change cost more, or lets a test stay green
for the wrong reason.

**Boundary.** Everything stays inside orrery's own source and tests. The river
protocol layer, rule geometry, chrome painting and keymaps do not change,
except where a rename reaches them. Where a test's expectation and the real
code disagree, this slice halts and asks the user (§ Properties drive the real
WM). It does not fix either side.

**Terms.** These are PRD-002's terms, used throughout:

- *tree position*: where a new window goes, named relative to windows:
  `:first`, `:last`, `(:after W)`, `(:before W)`, `(:beside W SIDE)`.
- *container position*: where a child goes among the children of one
  container, named relative to child structs: `:first`, `:last`, `(:before C)`,
  `(:after C)`, `(:swap C)`.
- *anchor* and *members*: the windows of a group (`tree-group`, DEC-026).
- *insertion hint*: the one-shot `(target side)` request stored on the cell
  (DEC-025).
- *entry*: the entry question a rule answers when a window crosses into its
  container (DEC-024).

The slice is laid out by theme, one section each. The diagram shows which
layer (ADR-003) each theme touches. ADR-003 puts pure decisions in L1
(`src/model/`) and thin appliers above them: L2 `src/wm/`, L5
`src/commands/`.

```mermaid
flowchart TB
  subgraph T["tests (t/)"]
    FX["t/fixtures/ module<br/>(§ Test fixtures)"]
    IND["each test binds its config<br/>(§ Test independence)"]
    PR["properties step a test WM<br/>(§ Properties drive the real WM)"]
  end
  subgraph L5["L5 src/commands/"]
    CMD["focused-window; enter-keymap, leave-keymap;<br/>switch-window names its keymap once"]
  end
  subgraph L2["L2 src/wm/"]
    WM["hint read via hint-target;<br/>chrome applier uses key readers"]
  end
  subgraph L1["L1 src/model/"]
    SIDE["side.lisp (new)"]
    NB["neighbour.lisp (new)"]
    TREE["tree.lisp: names, decomposition,<br/>hint value"]
    DIR["direction.lisp: tree moves only"]
    CHR["chrome.lisp: key readers"]
  end
  PR --> WM
  PR --> CMD
  CMD --> WM
  WM --> TREE
  WM --> CHR
  DIR --> SIDE
  TREE --> SIDE
  CMD --> NB
```

The edges show which code calls which. The properties now call the WM and the
commands (the `split` command), not only the model. That is the point of
DEC-071.

**Governance.** ADR-003 decides where each moved symbol lands. ADR-004 keeps
every edit a pure tree-to-tree function with one `normalise`, and keeps the
active child derived from history, never stored. POL-001 requires zero
compiler warnings after every phase. The decisions this design applies are
DEC-063, DEC-065, DEC-066 (refined by DEC-076), DEC-068, DEC-070, DEC-071
(refined by DEC-075), DEC-072 and DEC-078. The governance text that names
renamed code (SPEC-002, DEC-024, DEC-025, DEC-027, DEC-031, DEC-042, DEC-047)
is updated at reconcile, not in this slice.

<!-- doctrine:section sec-02 -->
## Model module shape

RV-022 F-3 and F-4, and CHR-006. The aim is one concept per L1 file.

**Current.** The side vocabulary is spread over three files.
`src/model/rule.lisp` holds `axis-step`. `src/model/direction.lisp` holds
`side-order` and `side-span`. `src/model/tree.lisp` holds `side-rule` and
`side-ordered`. A test file holds `*sides*`. `side-order` and `side-ordered`
read as one idea but do different jobs. `direction.lisp` also holds two
concepts: tree moves, which read the tree, and directional focus, which reads
only a plan. CHR-006: `entry-anchor`'s `:after-recent` branch repeats
`active-child`'s body (`src/model/plan.lisp`).

**Target.** The diagram shows the model files that change and the load order
in `orrery.asd`. A file uses only what loads before it.

```mermaid
flowchart LR
  rule["rule.lisp<br/>(loses axis-step)"] --> side["side.lisp (new)<br/>axis-step, side-direction,<br/>side-rule, side-ordered"]
  side --> tree["tree.lisp<br/>(loses side-rule, side-ordered)"]
  tree --> br["builtin-rules.lisp"] --> rs["resize.lisp"] --> plan["plan.lisp<br/>recent-child"]
  plan --> nb["neighbour.lisp (new)<br/>side-span … plan-neighbour"]
  nb --> chrome["chrome.lisp"] --> dir["direction.lisp<br/>(tree moves only)"]
```

### `src/model/side.lisp` (DEC-066, refined by DEC-076)

A new L1 file. It loads right after `rule.lisp` in the `model` module. It holds
four functions:

| function | was | signature | returns |
|---|---|---|---|
| `axis-step` | `rule.lisp`, moved, same name | `(axis side)` | `:previous`, `:next` or nil |
| `side-direction` | `direction.lisp` `side-order`, renamed | `(rule side)` | `:next`, `:previous` or nil |
| `side-rule` | `tree.lisp`, moved, same name | `(side)` | `share-h` or `share-v` |
| `side-ordered` | `tree.lisp`, moved, same name | `(side item anchor)` | `(item anchor)` or `(anchor item)` |

Each body moves unchanged. `side-direction`'s docstring says it answers in
`toward`'s vocabulary (`:next` / `:previous`). The new name removes the
`side-order` / `side-ordered` clash. `default-step` is its only caller.

`*sides*` is not defined here. No source code reads a list of the four sides,
so the list is a test fixture (DEC-076; § Test fixtures).

Exports in `src/packages.lisp`: `axis-step` leaves the "rule form" group, and
`side-rule` and `side-ordered` leave the "tree" group. All three go into a new
"sides" group of `orrery.model`. The set of exported symbols does not change.
`side-direction` stays internal, as `side-order` was.

### `src/model/neighbour.lisp` (DEC-068)

A new L1 file. It loads right after `plan.lisp`. It holds `side-span`,
`doubled-centre`, `beyond-p`, `strict-p`, `centre-distance-squared`,
`nearest-window` and `plan-neighbour`, with their bodies unchanged and in the
same order. It reads only the plan accessors and rect readers, so it can load
at once after `plan.lisp`. DEC-027's behaviour does not change: visible entries
only, no wrap, and a hidden window can be the starting point. Only its home
moves. `direction.lisp` keeps its name and holds only the tree moves. Its
header comment loses the directional-focus sentence.

Its tests move with it. The whole `directional-focus` suite moves from
`t/direction.lisp` to a new `t/neighbour.lisp`: the figure plan literal, the
`side-span` test (R11) and every `plan-neighbour` test. `t/neighbour.lisp`
loads after `t/direction.lisp`. The `plan-neighbour` property stays in
`t/properties.lisp`.

### One definition of the recent child (DEC-065, CHR-006)

`plan.lisp` gains `recent-child`, and both former copies call it:

```lisp
(defun recent-child (children history)
  "The child of CHILDREN holding the first window of HISTORY (most recent
first) found among them, at any depth, else the first child; nil when
CHILDREN is empty."
  (let ((positions (history-positions history)))
    (or (and positions (most-recent-child children positions))
        (first children))))

(defun active-child (container history)
  "The child of CONTAINER the focus history points at (see RECENT-CHILD)."
  (recent-child (container-children container) history))
```

`entry-anchor`'s `:after-recent` branch becomes `(recent-child children
history)`. The two bodies it replaces are the same expression, so the change
preserves behaviour exactly. The active child stays derived from history and is
never stored (ADR-004). `recent-child` stays internal: `entry-anchor` and
`active-child` are its only callers. Their existing tests cover it:
`active-child-*` in `t/plan.lisp`, `active-child-agrees-with-reference` in
`t/properties.lisp`, and the `:after-recent` entry cases in `t/direction.lisp`.

<!-- doctrine:section sec-03 -->
## Tree-edit naming and decomposition

RV-022 F-5, F-10 and F-14, and CHR-010. The edits in `src/model/tree.lisp` and
`src/model/direction.lisp` keep their behaviour. They get one meaning per name
and one decision per function.

### Names (DEC-063, DEC-078, inq-7)

**Current.** `position` names both kinds of position, and the two meet in
`tree-insert`: it takes a tree position and builds container positions inside.
`anchor` and `members` mean windows in `tree-group` (DEC-026), but child
structs in `group-children`, `place-child` and `toward`. `entry` is the name
of the entry question (DEC-024), but also a local for a child in
`group-children` and for an entry answer in `take-step`. `move-window` sits
beside `tree-move`, the directional move, but it only reorders a window among
its siblings.

**Target.** A parameter or local is named `tree-position` or
`container-position` wherever its kind is not otherwise clear, and always
where both kinds meet. Docstrings use the PRD-002 terms. A function name
changes only where it would mislead. The renames:

| site | now | becomes | basis |
|---|---|---|---|
| `place-child` parameter | `position` | `container-position` | DEC-063 |
| `place-child` destructured local | `anchor` | `sibling` | DEC-063 (a child struct, not a group anchor) |
| `move-child` parameter | `position` | `container-position` | DEC-063 |
| `toward` parameter | `anchor` | `child` | DEC-063 |
| `move-window` | function name | `reorder-window` | inq-7 |
| `reorder-window` parameter | `position-fn` | `container-position-fn` | inq-7, DEC-063 |
| `resolve-position` parameter | `position` | `tree-position` | DEC-063 |
| `tree-insert` parameter | `position` | `tree-position` | DEC-063 |
| `group-children` parameter | `anchor` | `anchor-child` | DEC-078 |
| `group-children` parameter | `members` | `member-children` | DEC-078 |
| `group-children` lambda variable | `entry` | `member-child` | DEC-078 |
| `group-children` final loop variable | `entry` | `candidate` | DEC-078 |
| `adopt-window` local (`src/wm/wm.lisp`) | `position` | `tree-position` | DEC-063 |
| `reorder-window` local | `position` | `container-position` | DEC-063 |
| `insert-at` parameter (new, § Decomposition) | — | `container-position` | DEC-063 |

`candidate` is not `child`, because the same forms call the `child`
constructor. `reorder-window` stays internal. Its callers are `tree-swap` and
`tree-promote`, and no test calls it. `policy-position`, `swap-position` and
`resolve-position` keep their names: each returns the kind of position its
docstring names. `entry-anchor` keeps its name. It is exported from the facade
for rule authors, and DEC-063 does not rename functions that do not mislead.
The direction-handler header comment (`direction.lisp`) says that step and
beside answer "a container position or nil", and that entry always answers a
container position.

### Decomposition (inq-9)

**Current.** `tree-insert` packs two local functions, a three-way `cond`, and
a tagged position decoded by hand in four places (`second`, `first`, `first`,
`third`). `take-step` builds the entered container inline. `climb-beside` holds
an `ldiff`, a replant of the vacated subtree and a replant of the ancestor in
one `let*`. "Re-enter this child's item at weight 1" is written out in
`take-step`, `climb-beside` and `group-children`.

**Target.** Five small named functions. The two insert helpers move to the top
level, and `tree-insert` only dispatches:

```lisp
;;; tree.lisp
(defun fresh-child (child)
  "A new child holding CHILD's item at weight 1: CHILD re-entering elsewhere."
  (child (child-item child)))

(defun insert-at (container new container-position)
  "CONTAINER with the child NEW placed at CONTAINER-POSITION."
  (replace-children container
                    (place-child (container-children container)
                                 new container-position)))

(defun insert-beside (container new target-child side)
  "CONTAINER with the child NEW beside its member TARGET-CHILD on SIDE: at the
container position its beside handler gives, or, given nil, grouped with
TARGET-CHILD in a new container of SIDE-RULE (see GROUP-CHILDREN)."
  (let ((container-position
          (funcall (rule-handler (container-rule container) :beside)
                   container target-child side)))
    (if container-position
        (insert-at container new container-position)
        (replace-children container
                          (group-children (container-children container)
                                          target-child
                                          (side-ordered side new target-child)
                                          (side-rule side))))))

(defun tree-insert (tree window tree-position)
  "…docstring as now, in PRD-002 terms…"
  (check-type window tree-window)
  (let ((resolved (resolve-position tree tree-position))
        (new (child window)))
    (cond ((lineage tree window) tree)
          ((atom resolved)
           (edit-container tree :root
                           (lambda (container) (insert-at container new resolved))))
          (t
           (destructuring-bind (kind other &optional side) resolved
             (edit-holder tree other
                          (lambda (container other-child)
                            (if (eq kind :beside)
                                (insert-beside container new other-child side)
                                (insert-at container new
                                           (list kind other-child))))))))))
```

The resolved tree position is destructured once. The old `other` test, `(and
(consp resolved) (second resolved))`, becomes `(atom resolved)`. The two are
the same because `resolve-position` returns a list only when its window is in
the tree.

```lisp
;;; direction.lisp
(defun enter-container (container child side inputs)
  "CONTAINER with CHILD's item entered at weight 1, at the container position
CONTAINER's entry handler answers towards SIDE with INPUTS."
  (insert-at container (fresh-child child)
             (apply (rule-handler (container-rule container) :entry)
                    container side inputs)))

(defun vacate (lineage child)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, removed from P.
Not normalised."
  (let ((parent (first lineage)))
    (replant lineage
             (replace-children parent (remove child (container-children parent))))))
```

`take-step`'s container branch becomes `(with-item (remove child children)
sibling (enter-container target child side inputs))`. `climb-beside` keeps its
answer-and-tail climb. It uses `(fresh-child child)` in `placed`, and
`(vacate (ldiff lineage (rest tail)) child)` for `vacated`. Its comment about
building `placed` before the holder is rebuilt stays, because the dependency
on order stays. `group-children`'s `(child (child-item member-child))` becomes
`(fresh-child member-child)`.

Each new function is internal. `group-children`, `place-child` and
`move-child` stay test hooks. The existing tests are the guard:
`tree-insert-*`, `tree-move-*` and the worked moves, and the `group-children`
tests. No new test is needed for a helper whose callers' tests already pin
each branch. The exception is a branch no test reaches: § Verification lists
the check that finds one.

### CHR-010 closes without a helper

CHR-010 asked for one helper for "the neighbour of a child along
`axis-step`". `step-toward`, `trade-edge` (`src/model/resize.lisp`) and
`swap-position` already share the step that matters, `neighbour`
(`src/model/lists.lisp`). Each builds something different from it: a `toward`
container position, a weight trade, and a `:swap` container position. A shared
wrapper would add a name and remove nothing (inq-9). CHR-010 is resolved at
close with that reason.

<!-- doctrine:section sec-04 -->
## Placement policies and the insertion hint

RV-022 F-5 (its policy half), F-11 and F-12. Two values that cross layers get
proper names and one owner.

### Policy names (DEC-065)

**Current.** `*entry-position*` (`src/commands/commands.lisp`) holds
`:after-recent` or `:last`. `*new-window-position*` (`src/wm/cell.lisp`) holds
`:after-focused`, `:first` or `:last`. Neither value is a tree position or a
container position. Each is a policy that a function turns into a position.

**Target.** The names change and the values do not:

| now | becomes | home | exported from |
|---|---|---|---|
| `*entry-position*` | `*entry-policy*` | `src/commands/commands.lisp` | `orrery.commands`, facade |
| `*new-window-position*` | `*new-window-policy*` | `src/wm/cell.lisp` | `orrery.wm`, facade |
| handler input `:entry-position` | `:entry-policy` | read only by `entry-anchor` | — |

All sites change in one commit: `entry-anchor`'s lambda list, `move`'s call,
`tree-move`'s docstring, `adopt-window`, the export lists in
`src/packages.lisp`, `*facade-exports*` in `t/layers.lisp`, every
`:entry-position` in `t/direction.lisp`, and the property generator's
`:entry-position` (`t/properties.lisp`, `random-edit`'s `:move` and
`apply-move`). There is no compatibility alias. No user config sets either
variable (checked 2026-12-05).

The risk is a missed site. `entry-anchor` takes `&key … &allow-other-keys`,
so a caller that still passes `:entry-position` gets the default policy and no
error. The existing tests that pass `:last` guard against this: if one site is
missed, `:after-recent` comes back and their assertions fail. The
whole-symbol rename search in § Verification must also find nothing when the
commit lands. A plain substring search would also hit
`t/chrome-headless.lisp`'s local helper `entry-position`, which this slice
keeps.

### The hint is a model value (DEC-070)

**Current.** The insertion hint is a bare list `(target side)`. `set-hint`
builds it and `cell-remove-windows` reads it with `first`, both in
`src/wm/cell.lisp`. `policy-position` in `src/model/tree.lisp` destructures it.
`cell-hint`, its reader, is exported as public WM surface, but only tests call
it.

**Target.** `tree.lisp` defines the hint beside `policy-position`, its one
pure consumer:

```lisp
(defstruct (hint (:constructor hint (target side)))
  "An insertion hint (DEC-025): the next new window goes on SIDE of TARGET if
TARGET still has the focus when it arrives."
  (target nil :read-only t)
  (side nil :read-only t))

(defun policy-position (policy focused &optional hint)
  "The tree position POLICY gives a new window when FOCUSED, a window or nil,
is in focus: … HINT, nil or a hint, wins when its target is FOCUSED:
\(:beside TARGET SIDE). A hint on any other window lapses."
  (if (and focused hint (eq (hint-target hint) focused))
      (list :beside focused (hint-side hint))
      (ecase policy …unchanged…)))
```

The guard is `(and focused hint (eq (hint-target hint) focused))`. A nil
`hint` still means no hint (R6). The `focused` term keeps today's behaviour:
the old code needed a non-nil target equal to the focus. Without it, a hint
whose target is nil, with nothing focused, would go beside nil. The test
`policy-position-with-nothing-focused-ignores-the-hint` pins exactly that
case. The review-round revision wrote this guard without the `focused` term.
That version would break the test, so the design keeps the term.

The L2 sites:

- `set-hint` stores `(hint target side)` and returns it.
- `cell-remove-windows` clears the hint when `(and hint (member (hint-target
  hint) windows))`, where `hint` is the cell's stored hint.
- `take-hint` does not change. It returns the stored value, a hint or nil.

Exports: `hint`, `hint-target` and `hint-side` are external in `orrery.model`,
in the "tree" group. L2's `set-hint` builds the value, and L2's
`cell-remove-windows` reads it. `cell-hint` moves from the public block of
`orrery.wm` to its test-hooks block. `set-hint` stays public, because the
`split` command (L5) calls it. DEC-025's contract does not change: one slot on
the cell, used once, and used through `(:beside target side)`.

**Tests.** Tests compare hints through a fixture, `hint-data` (`t/fixtures/wm`),
which returns `(list (hint-target h) (hint-side h))`, or nil for nil. A literal
`'(a :bottom)` stays readable: `(is (equal '(a :bottom) (hint-data (cell-hint
cell))))`. The `policy-position` tests in `t/tree.lisp` build their hints with
`hint`: `(hint 'w :bottom)` in place of `'(w :bottom)`, and `(hint nil
:bottom)` in place of `'(nil :bottom)`.

<!-- doctrine:section sec-05 -->
## Surface and layering tidy

RV-022 F-13 and RV-029 F-7..F-11. Each exported name is one that its callers
use. Each shape belongs to one layer.

### One reader of the focus in commands (RV-022 F-13)

**Current.** `src/commands/commands.lisp` reads `(seat-focus (current-seat))`
at six sites: `edit-focused-window`, `focus-in-tree-order`, `close-window`,
`focused-target`, `focused-neighbour` and `split`.

**Target.** One private reader, and each site calls it:

```lisp
(defun focused-window ()
  "The current seat's focused window, or nil, as without a seat."
  (seat-focus (current-seat)))

(defun focused-target ()
  "The focused window, or :root without a focus."
  (or (focused-window) :root))
```

`seat-focus` already answers nil for a nil seat, so the reader adds no guard
and changes no behaviour. `move` reads the seat's history, not its focus, so
it does not change. Each site keeps its `let` / `when` and binds the window
from `(focused-window)`.

### `enter-keymap` and `leave-keymap` move to commands (RV-029 F-10)

**Current.** Both are user commands, but they are defined in the WM applier
file `src/wm/mode.lisp` (L2).

**Target.** Both `defun`s move, unchanged, to `src/commands/commands.lisp`
(L5), next to `switch-window`. Their **symbols stay exported from
`orrery.wm`** (`src/packages.lisp`, the modes group) for this reason:
`seat-active-keymap` in `src/wm/mode.lisp` passes `'leave-keymap` as data
when it injects the cancel keys into a mode. L2 names the symbol and never
calls the function. That is allowed by ADR-003, but it needs the symbol to be
visible in L2. `orrery.commands` `:use`s `orrery.wm`, so the `defun` in
`commands.lisp` defines that same inherited symbol, `orrery.wm:leave-keymap`.
The facade's export of both symbols does not change.

A later tidy must not move the export into `orrery.commands`. L2 could then
name the symbol only by importing it from L5, an upward reference that the
layer check refuses. Without the import, `mode.lisp` would intern a different
`leave-keymap`, and every cancel key would name a function that does not
exist. The moved
`leave-keymap` carries a one-line comment that says so. The cancel-key tests
guard the injected binding: `t/seat.lisp`'s cancel-key tests and `t/modes.lisp`'s
headless cancel test. Their assertions stay unchanged. The headless test's
wrapper, `with-switcher-test-mode`, is replaced by the shared switcher fixture
`with-test-switcher` (§ Test fixtures).

### `switch-window` names its keymap once (RV-029 F-11)

**Current.** `'*switcher-keymap*` is written twice: in the body's
`enter-mode` call, and in `(setf (entered-keymap 'switch-window)
'*switcher-keymap*)`.

**Target.** One private named constant, used by both forms:

```lisp
(defconstant +switch-window-keymap+ '*switcher-keymap*
  "The keymap SWITCH-WINDOW enters, by name.")

(defun switch-window ()
  "…"
  … (enter-mode seat +switch-window-keymap+ switch) …)

(setf (entered-keymap 'switch-window) +switch-window-keymap+)
```

The body does not read the trait. `(setf entered-keymap)` is a public writer:
a user who clears the trait must not break `switch-window`, as it would if the
body read it (R5). A symbol constant is `eql` to itself when the file is
reloaded, so `defconstant` is safe here.

### Chrome surface and key (RV-029 F-7, F-8; inq-12)

**Current.** `ring-strips`, `tab-bars` and `tab-label` are exported from
`orrery.model`, but only tests call them. Production goes through
`desired-chrome`, which calls `placed-ring-strips` and `placed-tab-bars`. The
key's shape, `(:ring window edge)` or `(:bar n)`, is defined only in a
docstring. The WM applier (`src/wm/chrome.lisp`) destructures it at three
sites: `window-chrome-p`, `give-chrome-role` and `raise-tab-bars`.

**Target.**

- The wrappers `ring-strips` and `tab-bars` are deleted.
  `placed-ring-strips` is renamed `ring-strips`, and `placed-tab-bars` is
  renamed `tab-bars`. Both stay internal. `desired-chrome` is the one entry
  point, and its body is otherwise unchanged.
- `tab-label` leaves the export list. The model is its only caller.
- The model owns the key (`src/model/chrome.lisp`, beside `chrome-item`). The
  key stays a list (DEC-042), so tests may still write literal keys:

  | function | returns |
  |---|---|
  | `ring-key (window edge)` | `(:ring window edge)` |
  | `bar-key (n)` | `(:bar n)` |
  | `chrome-key-kind (key)` | `:ring` or `:bar` |
  | `chrome-key-window (key)` | a ring key's window |
  | `chrome-key-ordinal (key)` | a bar key's n |

  `window-ring-strips` and `bar-item` build keys with `ring-key` and `bar-key`.
  `chrome-key-kind`, `chrome-key-window` and `chrome-key-ordinal` are exported
  in the "desired chrome" group, because the L2 applier calls them. The
  constructors stay internal. There is no edge reader: nothing reads a ring
  key's edge, since a strip's position is in its origin (QUE-008). The `chrome-item`
  docstring points at the constructors and no longer describes the list.
- The WM applier uses only the readers:
  - `window-chrome-p` becomes `(and (eq :ring (chrome-key-kind key)) (eq
    window (chrome-key-window key)))`.
  - `give-chrome-role` dispatches with `(ecase (chrome-key-kind key) …)` and
    reads `(chrome-key-window key)`.
  - `raise-tab-bars` keeps a key when `(eq :bar (chrome-key-kind key))` and
    sorts by `chrome-key-ordinal`.

  The old `destructuring-bind` in `window-chrome-p` compared a bar's `n`
  with the window, which is always false. The kind test gives the same result.

The tests change with the surface. § Test fixtures gives the rewrites.

### The facade exports `rule-traits-reserve` (RV-029 F-9)

`rule-traits-reserve` joins the "rules" group of the `orrery` facade in
`src/packages.lisp`, beside its writer `make-rule-traits`, and joins
`*facade-exports*` in `t/layers.lisp`. `facade-exports-public-api` pins the
list.

### Reloading a running image

`hint` becomes an external symbol of `orrery.model`. A running image whose
`orrery.wm` or test package already interned its own `hint` gets a name
conflict when the packages are redefined. The facade docstring gains one more
"start a fresh Lisp image once more after SL-007 lands" line, in the same form
as the SL-004 and SL-005 lines.

<!-- doctrine:section sec-06 -->
## Test fixtures

RV-022 F-6, F-7 and F-15, and RV-029 F-4, F-5 and F-6. The rule: one helper
per idea, defined in one shared place, never reached across test files by load
order.

### The `t/fixtures/` module (DEC-072, DEC-076)

**Current.** `t/fixtures.lisp` is the only shared file. Other shared helpers
live in ordinary test files, and their users find them only because
`orrery.asd` loads the files in order (`:serial t`). Some examples:
`*share-axes*` (`t/rules.lisp`) is used by `t/direction.lisp`. `answer-data`
and `child-items` (`t/direction.lisp`) are used by `t/properties.lisp`.
`evaluated-plan`, `ringed-style` and `*wide-area*` (`t/plan.lisp`) are used by
`t/chrome.lisp`. `reported-sizes` and `visible-chrome` (`t/chrome.lisp`) are
used by `t/properties.lisp`. `with-entered-keymap` (`t/mode.lisp`) is used by
`t/modes.lisp`. `*test-font*` (`t/paint.lisp`) is used by the integration
system. If you run one file alone, or reorder the components, these break.

**Target.** `t/fixtures.lisp` becomes the module `t/fixtures/`, one file per
concept. The new load order is `package` → `tree-literal` → `named-trees`
→ `fixtures/` → the test files. Both test systems see it, because
`orrery/integration` depends on `orrery/tests`. The fixtures load after the
tree vocabulary because they use it: `tree-of`, `plan-from-literal`, `*tile*`,
the `is-tree` macro and `call-with-definitions`. A free reference to `*tile*`
before its `defparameter` is a compile warning, which POL-001 forbids. No test
file defines a helper that another file uses. `t/tree-literal.lisp` and
`t/named-trees.lisp` stay as the shared tree vocabulary. `child-items` moves
into `t/tree-literal.lisp`.

```mermaid
flowchart LR
  pkg["t/package.lisp"] --> tl["tree-literal, named-trees"] --> fx
  subgraph fx["t/fixtures/ (serial)"]
    g["globals"] --> s["sides"] --> w["wm"] --> st["styles"] --> p["plans"] --> k["keymaps"] --> r["requests"] --> ru["rules"] --> a["answers"]
  end
  fx --> tests["every unit test file"]
  fx --> hl["t/headless.lisp (integration support)"] --> integ["orrery/integration files"]
```

| file | holds | moved from |
|---|---|---|
| `globals` | `with-saved-global`, `with-saved-values`, `with-saved-root-keymap`, `with-saved-style`, `with-zero-style` | `t/headless.lisp` (macro); new |
| `sides` | `*sides*` (the four sides) | `t/direction.lisp` (DEC-076) |
| `wm` | `make-test-wm`, `run-command`, `run-command-as`, `make-focused-seat`, `focus-in-order`, `sized-output`, `cell-form`, `fresh-visible-p`, `warnings-from`, `hint-data` | `t/fixtures.lisp`; `hint-data` new |
| `styles` | `test-style`, `ringed-style`, `barred-style`, `*test-font*` | `t/fixtures.lisp`, `t/plan.lisp`, `t/chrome.lisp`, `t/paint.lisp` |
| `plans` | `evaluated-plan`, `*wide-area*`, `reported-sizes`, `visible-chrome` | `t/plan.lisp`, `t/chrome.lisp` |
| `keymaps` | `lookup`, `keymap-options`, `test-keymap`, `test-cancel-keys`, one switcher fixture, `with-entered-keymap` and its test keymaps, `*super*` | `t/fixtures.lisp`, `t/mode.lisp`, `t/seat.lisp` |
| `requests` | `requests-sent`, `signal-due-p`, `kinds`, the request tables, one row per request | `t/fixtures.lisp`, `t/layer-shell.lisp` |
| `rules` | `*built-in-rules*`, `*share-axes*`, subsets derived by trait, `with-minimum-share` | `t/properties.lisp`, `t/rules.lisp` |
| `answers` | `handler-answer`, `answer-data` | `t/rules.lisp`, `t/direction.lisp` |

`*sides*` gets a small file of its own because three suites use it: rules,
direction and properties. It does not belong with the handler answers. The
inline four-side lists in `t/rules.lisp`, `t/properties.lisp` (`random-side`,
`random-edit`) and `t/direction.lisp` become `*sides*` (RV-022 F-7).

### One helper per idea (RV-029 F-5, RV-022 F-7)

- **Cancel keys.** Keep `test-cancel-keys` (F12, Ctrl+F12). Delete
  `cancel-keys-fixture` (`t/keymap.lisp`), which spells the shipped default
  (Escape, Ctrl+g). Its tests take `test-cancel-keys`, and their expected keys
  change to match.
- **Switcher.** Keep one fixture, `with-test-switcher`, in
  `t/fixtures/keymaps`. It takes the root keymap and the switcher keymap. They
  default to the unit values: `(test-keymap)` and an empty keymap with `:exit
  (:release "Super")`. It sets `*root-keymap*`, `*switcher-keymap*` and
  `*cancel-keys*` (to `(test-cancel-keys)`) through `with-saved-values`, not
  `let`. A global set is visible to the WM thread, so the unit tests in
  `t/seat.lisp` and the headless tests in `t/modes.lisp` can share it. The
  integration caller in `t/modes.lisp` wraps it in `(with-entered-keymap
  ('enter-test-switcher '*switcher-keymap*) …)` and passes `(test-keymap
  "Super+Tab" 'enter-test-switcher)` and `*test-switcher-keymap*`. Its three
  switcher tests share that wrapping through one local macro,
  `with-switcher-on-super-tab`.
  `enter-test-switcher`, its mark and `*test-switcher-keymap*` stay in
  `t/modes.lisp`, their one user. `with-switcher-test-mode` is deleted.
- **Tab-bar styles stay two (DEC-082).** `barred-style` moves to
  `t/fixtures/styles`. `chrome-test-style` stays beside its one user in
  `t/chrome-headless.lisp`, under its name. The two share only the bar height.
  Building one from the other would override seven of its eight slots and tie
  the headless pixel tests to `barred-style`'s values. `chrome-test-style`'s
  docstring gains one line that says this. DEC-082 waives the tab-bar-style
  part of RV-029 F-5. `ringed-style` stays as well: it is a rings-only style
  and does a different job.
- **Rule lists.** `*built-in-rules*` lists all five built-in rules. The
  subsets are functions of it, so a new rule reaches them all. For example,
  `(rules-without-reserve)` is `(remove-if #'rule-reserve *built-in-rules*)`.
  The property generators that drew from `share-h`, `share-v`, `master-stack`
  and `overlay` draw from `(rules-without-reserve)`, which is the same list.
  `*tabbed-rules*` and `*rules-without-reserve*` are deleted.
- **Request tables.** `*layer-requests*` (`t/layer-shell.lisp`) is built from
  rows of the shared tables, and no row is repeated.
- **The Super bit.** `*super*` is defined once. The literal `64` in
  `t/seat.lisp` and `t/session.lisp` becomes `*super*`.
- **Handler answers.** One helper serves every handler question:

  ```lisp
  (defun handler-answer (handler form window &rest arguments)
    "What HANDLER answers for the container of the tree literal FORM, about
  WINDOW's child, with ARGUMENTS; with WINDOW nil (the entry question) the
  child is left out. Returns the answer and the container."
    …)
  ```

  `answer-data` reads a container position as data. The move-edge tests read
  the container they get back as `:same` or as a tree literal, in a local
  reader in `t/rules.lisp`. `direction-answer` and `handler-result` become
  calls to `handler-answer`.

### Tests that pin shape, not behaviour (RV-022 F-6, F-15; RV-029 F-6)

Deleted:

- The assertions that compare a trait's handler slot, or `rule-handler`'s
  answer, with a handler symbol, listed here: in
  `t/rules.lisp`, `rule-handler-of-an-untraited-rule-is-the-default-for-every-question`,
  `rule-handler-of-master-stack-is-master-stack-move-edge`,
  `rule-handler-of-overlay-is-the-default`,
  `rule-traits-direction-slots-default-to-nil-and-are-read-back`, and the
  move-edge slot assertion in
  `master-stack-traits-have-no-axis-are-transparent-and-have-its-own-move`; in
  `t/direction.lisp`, `master-stack-names-its-direction-handlers`. The
  dispatch test `rule-handler-answers-an-override-for-its-question-only`
  stays, and so does `rule-handler-of-an-unknown-question-signals`.
  Axis and transparency assertions stay. So do the null handler slots of
  the default traits, and `rule-traits-set-is-read-back-on-the-next-call`,
  which tests the traits registry, not a shape.
- `resolve-position-sends-an-absent-{before,after,beside}-*-last`
  (`t/tree.lisp`). Each one repeats a `tree-insert` test of the same absent
  case. `resolve-position` then has no test caller, so it leaves the test-hooks
  export.
- `tree-move-has-sixteen-worked-cases` (`t/direction.lisp`).
- `rule-traits-reserve-has-no-writer` (`t/rules.lisp`).
- `tabbed-traits-are-overlays-plus-the-reserve`, whole: its six
  accessor-by-accessor comparisons, its repeated check of overlay's null
  reserve, and its last assertion, which repeats
  `rule-reserve-reads-the-declared-reserve`.
  `tabbed-places-as-overlay` covers placement, and the reserve tests cover the
  bar.
- The item count `(= 13 (length chrome))` in
  `desired-chrome-is-the-strips-then-the-bars`.

### Chrome tests after the surface change (inq-12, R9)

- `desired-chrome-is-the-strips-then-the-bars` asserts a literal, ordered
  list of the `chrome-item-key`s of `desired-chrome`: the twelve ring keys of
  the worked tree's windows, `:top :bottom :left :right` per window in plan
  order, then `(:bar 0)`. The old test compared `desired-chrome` with the
  wrappers. Once the wrappers are gone, a filtered `desired-chrome` would be
  compared with itself.
- `strips-of` and `bars-of` filter `desired-chrome` by `chrome-key-kind`.
  Every test that called `ring-strips` or `tab-bars` goes through them.
- `tab-steps` and the inline `(nthcdr 6 …)` call `bar-tab-steps`
  (`src/model/chrome.lisp`) on the placed bar, in place of skipping six ring
  steps of the bar picture. `bar-tab-steps` joins the model's test hooks,
  beside `placed-bars`. It takes `focused-p`, a boolean: the tests that pass a
  focused window pass whether that window is inside the bar's container.
- `tab-labels-name-windows-and-the-active-descendant-of-containers` reads the
  labels through `tab-texts` of a tabbed container that holds the same five
  children, not through `tab-label`. Each of the five label cases (a window, a
  container with others, a lone window, a descent through an active child, an
  empty container) must still show as a text step. If one cannot, the phase
  stops and asks the user before it re-exports `tab-label` as a test hook.
- The raw key reads left in `t/chrome-headless.lisp`, `t/chrome-applier.lisp`
  and `t/properties.lisp` read through `chrome-key-kind` too.
  `raise-tab-bars-places-each-bar-on-top-in-ordinal-order`
  (`t/chrome-applier.lisp`) reaches `chrome-key-ordinal` with two bars.

<!-- doctrine:section sec-07 -->
## Test independence

RV-022 F-1, IMP-036, and RV-029 F-1, F-2 and F-3. The user rule (IMP-036,
2026-12-04): "If I change default config and a test fails, it was written
wrong." DEC-048 says the same for styles and keymaps.

### What counts as shipped config

A *shipped default* is the value a source file gives one of the variables
below, or a binding in one of the shipped keymaps:

| variable | home |
|---|---|
| `*rules*` | `src/wm/cell.lisp` |
| `*new-window-policy*` | `src/wm/cell.lisp` |
| `*style*`, `default-style` | `src/wm/cell.lisp` |
| `*entry-policy*`, `*resize-step*` | `src/commands/commands.lisp` |
| `*minimum-share*` | `src/model/resize.lisp` |
| `*cancel-keys*` | `src/wm/mode.lisp` |
| `*root-keymap*` (the variable) | `src/wm/seat.lisp` |
| the bindings of `*root-keymap*`, and `*switcher-keymap*`, `*passthrough-keymap*` and any other keymap the commands file defines | `src/commands/commands.lisp` |

A test may read one of these only after it sets or binds that variable itself,
directly or through a fixture. A test that exists only to pin a default is
deleted. A default is config, not behaviour.

### The rule, applied

- **Tests that pin a default are deleted:** `entry-position-defaults-to-after-recent`
  and `resize-step-defaults-to-a-twentieth` (`t/commands.lisp`),
  `minimum-share-defaults-to-one-twentieth` (`t/rules.lisp`), and the
  `*rules*` and `*new-window-position*` assertions in
  `t/cell.lisp`'s new-cell test, `cell-defaults`. That test binds `*rules*`
  to a literal list whose first rule is not `master-stack`. It asserts that a
  new cell's root takes that rule, which replaces `(is-tree '(master-stack ())
  …)`. Its plan assertions stay.
- **Placement and entry policies.** Each test that adopts a window or moves
  one across an axis binds `*new-window-policy*` or `*entry-policy*`. The
  `t/cell.lisp` helper `form-after-adopting` binds the policy as
  `adopt-into` already does. `split-wm` binds none: `split` reads no policy. So do the `t/commands.lisp` move tests that
  RV-022 F-1 names.
- **Rule order.** The `cycle-rule` and `cycle-root-rule` tests bind `*rules*`.
- **The edge-move floor (RV-029 F-1).** The `clamp-transfer` tests bind
  `*minimum-share*` through one fixture, `with-minimum-share`
  (`t/fixtures/rules`), which wraps each test's body. FiveAM runs a test body
  outside any binding around its definition, so the floor's value lives in
  the macro, in one place. Their expected values are
  computed from the bound floor, not written down from 1/20.
  `clamp-transfer-follows-minimum-share` binds both floors it compares. The
  edge-move properties in `t/properties.lisp` (`below-floor-p` and the defect
  check that calls it) bind `*minimum-share*` through the same fixture.
- **The shipped root keymap (RV-029 F-3).** `*default-bindings*` and
  `default-table-names-commands` (`t/commands.lisp`) are deleted. They are a
  copy of the shipped keymap checked only against itself. The comment in
  `t/bindings.lisp` that claims a check of the commands file is corrected:
  no test reads the shipped keymap.
- **`t/shutdown.lisp`.** The test binds its own key, `Super+F11`, so it does
  not depend on the default. It changes the live `*root-keymap*`, so it wraps
  that change in `with-saved-root-keymap`, and the change does not leak into
  later tests.

### The style (RV-029 F-2)

**Current.** `run-suite` (`t/package.lisp`) sets `*style*` to the zero style,
`(make-style)`, for the whole run. A test that reads the style without
supplying one passes under `run-suite`, but fails when it runs alone against
the shipped style. Two examples are the exact tiles in `t/cell.lisp`, and
`check-quiet-after-stop` in `t/headless.lisp`. The save-and-restore idiom has a
macro, but the macro is in the integration system, so the unit files write the
idiom out by hand.

**Target.**

- `with-saved-global`, `with-saved-values`, `with-saved-root-keymap` and
  `with-saved-style` move from `t/headless.lisp` to `t/fixtures/globals`.
  The hand-written copy in `t/cell.lisp` uses them. The copy in
  `t/package.lisp` cannot: that file loads before the fixtures. It goes away
  because `run-suite` stops setting `*style*`.
- `with-zero-style` (`t/fixtures/globals`) sets `*style*` to `(make-style)`
  for its body, through `with-saved-values`. It sets a global value, not a
  binding, because the WM thread reads only global values.
- Each test that reads the style without supplying one wraps its body in
  `with-zero-style`. The integration session fixture (`with-session` in
  `t/headless.lisp`) supplies it for every session it starts: `with-orrery`
  takes `:style`, by default `(make-style)`, and sets `*style*` through
  `with-saved-values` for the whole run (startup, body and teardown);
  `with-session` passes the style through as a second `&optional`, since an
  `&optional` beside `&key` is a style-warning (POL-001). The fixture
  supplies the style; the shipped default never does.
- `run-suite` no longer sets `*style*`. The suites then run against the
  shipped style, so any test that still depends on the zero style fails at
  once. That makes the rule self-checking for the style.
- The false comment in `t/cell.lisp` ("the one test that touches `*style*`")
  goes.

**Assumption, named.** With `with-orrery` supplying the style, most
integration tests need no change. If removing the global set turns red more
tests than the sweep can wrap in one phase, the phase stops and consults the
user. It does not put the global set back.

### Checking the rule

A search alone cannot prove that a test binds what it reads. The check runs
the code instead. It repeats the method RV-022 F-1 used. For each variable in
the table, the phase runs the unit suite and the integration suite once with
that default changed to another legal value: for example `*entry-policy*`
`:last`, `*rules*` reversed, `*minimum-share*` 1/10, `*resize-step*` 1/10,
`*cancel-keys*` (F11), `*style*` the shipped `default-style` with a different
gap, and the root keymap emptied. Every run must stay green. The driver is
`scripts/perturb-defaults.lisp`: `sbcl --script scripts/perturb-defaults.lisp
[ROW]` runs every row, or the one named. Each row runs in a fresh child image
that calls `run-suite`, never `asdf:test-system`, which reloads the sources
and undoes the change. `just style-independence` runs its style row. A new
shipped default needs a new row.

<!-- doctrine:section sec-08 -->
## Properties drive the real WM

RV-022 F-2, F-8 and F-9. DEC-031 decided that the property suite runs the
real split, adopt and remove paths in the WM fixture that needs no compositor.
DEC-071 makes that concrete, and DEC-075 refines how windows are removed.

**Current.** `t/properties.lisp` imitates the WM. `run-state` is an immutable
`(tree focused hint)` value. `step-run` reimplements focus, hint, adopt, remove
and group, and `run-steps` folds `step-run` over an edit sequence. The
imitation differs from the real code in two places. The real adopt always
focuses the new window, but `step-run` focuses it only when the tree changed.
The real remove falls back to the seat's history for focus, but `step-run`
sets the focus to nil. `unfocused-hint-is-ignored` randomises a tree that
`policy-position` never reads. Two properties wrap `evaluate` in
`ignore-errors`, so a failure in the evaluator skips a trial in silence.

**Target.** The run state is a test WM, built with `make-test-wm`, which
changes in place. `make-test-wm :tree` takes a tree or a literal, so
`run-steps` passes its root straight in. After each step, the runner records a *snapshot*: a value
holding the tree, the primary seat's focus and the cell's hint. The properties
read only snapshots, never the WM. A tree is an immutable value, so a snapshot
can keep the tree struct itself.

```mermaid
sequenceDiagram
  participant P as property
  participant R as run-steps
  participant W as test WM (make-test-wm)
  P->>R: tree, edits
  R->>W: make-test-wm :tree root
  loop each edit
    R->>R: before := snapshot(W)
    R->>W: apply the edit through a real entry point
    R->>R: after := snapshot(W)
    R-->>P: (edit before after)
  end
```

The snapshot replaces `run-state`:

```lisp
(defstruct (snapshot (:constructor snapshot (tree focus hint)))
  "What a property may observe of the run's WM after a step: the cell's TREE,
the primary seat's FOCUS (a window or nil) and the cell's HINT (a hint or
nil)."
  (tree nil :read-only t)
  (focus nil :read-only t)
  (hint nil :read-only t))
```

The runner reads the hint through `cell-hint`, which stays a WM test hook (§
Placement policies and the insertion hint). The runner function is
`(run-steps tree edits)`. It returns a list of `(edit before after)`, as today.
The first argument is now the root tree, not a run state.

### Steps and their real entry points

| step (data) | what the runner calls |
|---|---|
| `(:focus :nth i)` | `focus-window` on `(current-seat wm)`, for the i-th window (modulo) of the tree. Nothing for an empty tree. |
| `(:split side)` | `(run-command wm #'split side)`: the real command, which hints beside the current focus. Replaces `(:hint :nth i side)`. |
| `(:adopt w policy)` | `adopt-window`, with `*new-window-policy*` bound to `policy` |
| `(:remove ws)` | `cell-remove-windows` on the current cell, then `forget-window` for each window, in that order (DEC-075) |
| `(:group …)` and every tree edit | `edit-tree` on the current cell, with the model edit as today (`group-windows`, `apply-edit`) |

`(:remove ws)` repeats `reap-closed-windows`'s order: first the tree (with the
stale plan and any hint on a removed window), then each seat forgets each
window. Reap destroys each window's proxies between those two steps. The test
WM has no proxies, so the runner skips the destroy and keeps the order. Both
functions are already WM test hooks. `src/wm/wm.lisp` does not change, and no
`forget-windows` is extracted (DEC-075 supersedes that clause of DEC-071).

### Generators

The sequence generator (`random-edits`) draws a hinted case in place of the
two it draws today:

- case 0: `(:focus :nth i) (:split side) (:adopt …)`. The hint is on the focus,
  so the adopt honours it.
- case 1: `(:focus :nth i) (:split side) (:focus :nth j) (:adopt …)`. The hint is on a
  window that may no longer have the focus. If it does not, the hint lapses at
  the adopt.

`random-edit`'s `:hint` kind becomes `:split side`, and its `:move` kind
passes `:entry-policy`. `unfocused-hint-is-ignored` and its generator
`gen-unfocused-hint` are deleted (RV-022 F-8). Case 1 now reaches the
unfocused path through the real adopt, and the `policy-position` examples in
`t/tree.lisp` cover the decision.

### Oracles

Where the old imitation and the real code disagree, the oracles follow the
real code (DEC-071). After an adopt, the focus is the adopted window. After a
remove that takes the focused window, the focus is the next window in the
seat's history. The rewritten property
`run-steps-keeps-a-hint-for-one-adopt-and-until-its-target-leaves` states both.

The coverage guards stay: `move-generator-includes-steps-enters-and-climbs`
and the path-coverage assertions of
`group-and-hint-generators-reach-their-paths`. The hint path classifier reads
the target of `(snapshot-hint before)`, nil when there is no hint, and
`(snapshot-focus before)`. A new
guard asserts that the generators reach both hint paths: an adopt that honours
a hint (`:beside`) and an adopt where the hint lapses (`:unfocused`).

`ignore-errors` around `evaluate` is removed from both properties (RV-022
F-9). An evaluation error now fails the trial. FiveAM does not print a
for-all trial's input on an unexpected error, so `evaluate-naming-input`
re-signals the error with the input, and
`an-evaluation-error-names-the-trial-input` tests that.

**Halt rule.** Pointing the properties at the real WM may show other
differences. A property can fail because the real code does something the
property did not expect, beyond the two differences named above. Then the
phase stops and asks the user. It does not change the WM or loosen the
property inside this slice (scope, Risks).

<!-- doctrine:section sec-09 -->
## Verification

The existing suites are the behaviour-preservation gate. A test changes only
where a finding targets it or a rename reaches it.

### Gates, after every phase

- The unit suite (`orrery/tests`) and the integration suite
  (`orrery/integration`) are green.
- The build has zero compiler warnings in all three systems (POL-001). The
  layer check passes (`scripts/lint.lisp`).
- `facade-exports-public-api` passes against the edited `*facade-exports*`.
  The facade changes are the two policy names and `rule-traits-reserve`.

### Gates, at the end of the slice

- This search for the old names finds nothing. It matches whole symbols, not
  substrings:

  ```
  grep -rnE '(^|[^-a-z*])(\*entry-position\*|:entry-position|\*new-window-position\*|side-order|move-window|placed-ring-strips|placed-tab-bars|step-run|run-state)([^-a-z*]|$)' src t
  ```

  Today it hits only those old names. It does not hit `remove-window`,
  `tree-remove-windows`, `cell-remove-windows`, `side-ordered`, or
  `t/chrome-headless.lisp`'s local helper `entry-position`, none of which is
  renamed. `entry-anchor`'s keyword parameter `entry-position` becomes
  `entry-policy`, so the `:entry-position` keyword goes from every caller.
- The default-perturbation runs (§ Test independence,
  `scripts/perturb-defaults.lisp`) are all green.
- No file under `t/` defines a function, macro or variable that another file
  uses, except `t/fixtures/`, `t/tree-literal.lisp` and `t/named-trees.lisp`.
  For the integration files only, `t/headless.lisp` is support code too. The
  check loads each unit test file alone after the fixtures, and each
  integration file alone after the fixtures and `t/headless.lisp`. That finds
  any helper still reached by load order.
- Each new helper's branches are reached by an existing test: `fresh-child`,
  `insert-at`, `insert-beside` (both arms), `enter-container`, `vacate`,
  `recent-child`, `focused-window`, and the chrome key readers. The check is a
  mutation probe: break each arm and see a test fail. As in earlier slices,
  this is agent-verified evidence, not a shipped test.

### Key test cases

These tests are new or rewritten. Everything else moves or keeps its body.

- `desired-chrome-is-the-strips-then-the-bars`: a literal ordered key list.
- `run-steps-keeps-a-hint-for-one-adopt-and-until-its-target-leaves`: on the
  test WM, with the real focus fallback.
- The new hint-path guard, in `group-and-hint-generators-reach-their-paths`:
  both hint paths are reached.
- The `policy-position` hint tests: values built with `hint`, including
  `(hint nil :bottom)` with nothing focused, which must still be ignored.
- `tab-labels-name-windows-and-the-active-descendant-of-containers`: read
  through `tab-texts`.
- `cell-defaults` in `t/cell.lisp`: with `*rules*` bound to a literal list
  whose first rule is not `master-stack`, a new cell's root takes that rule.
- The `clamp-transfer` tests and the edge-move properties in
  `t/properties.lisp`: each binds `*minimum-share*` through
  `with-minimum-share` and derives its expectations from the bound floor.

### Coverage

Every finding and rider maps to its change. The audit checks each row.

| item | change | where |
|---|---|---|
| RV-022 F-1 | each test binds the policy, rule list or keymap it reads; default-pinning tests deleted | § Test independence |
| RV-022 F-2 | properties step a test WM through real entry points (DEC-071, DEC-075) | § Properties drive the real WM |
| RV-022 F-3 | directional focus moves to `neighbour.lisp` (DEC-068) | § Model module shape |
| RV-022 F-4 | side vocabulary in `side.lisp`; `side-order` becomes `side-direction` (DEC-066); `*sides*` is a fixture (DEC-076) | § Model module shape |
| RV-022 F-5 | tree / container position names (DEC-063); policy names (DEC-065); `group-children` names (DEC-078) | § Tree-edit naming and decomposition; § Placement policies and the insertion hint |
| RV-022 F-6 | handler-name, slot read-back and duplicated `resolve-position` tests deleted | § Test fixtures |
| RV-022 F-7 | `t/fixtures/` module (DEC-072); one `handler-answer`; `*sides*` used | § Test fixtures |
| RV-022 F-8 | `unfocused-hint-is-ignored` and its generator deleted | § Properties drive the real WM |
| RV-022 F-9 | `ignore-errors` around `evaluate` removed | § Properties drive the real WM |
| RV-022 F-10 | `fresh-child`, `insert-at`, `insert-beside`, `enter-container`, `vacate` (inq-9) | § Tree-edit naming and decomposition |
| RV-022 F-11 | `cell-hint` moves to the WM test hooks | § Placement policies and the insertion hint |
| RV-022 F-12 | the hint is a model value `(hint target side)` (DEC-070) | § Placement policies and the insertion hint |
| RV-022 F-13 | one private `focused-window`; `focused-target` is `(or (focused-window) :root)` | § Surface and layering tidy |
| RV-022 F-14 | `move-window` becomes `reorder-window` (inq-7) | § Tree-edit naming and decomposition |
| RV-022 F-15 | `tree-move-has-sixteen-worked-cases` deleted | § Test fixtures |
| RV-029 F-1 | `*minimum-share*` tests bind the floor and derive their expectations; the pin test deleted | § Test independence |
| RV-029 F-2 | `with-saved-values` and `with-zero-style` in the fixtures; `run-suite` stops setting `*style*` | § Test independence |
| RV-029 F-3 | the copy of the root keymap and its test deleted; the comment fixed | § Test independence |
| RV-029 F-4 | cross-file helpers move to `t/fixtures/` | § Test fixtures |
| RV-029 F-5 | one helper each for cancel keys, the switcher, rule lists, request tables and the Super bit; the tab-bar-style item is waived by the user: `chrome-test-style` stays separate (DEC-082) | § Test fixtures |
| RV-029 F-6 | item count, magic offset (now `bar-tab-steps`), setf-absence test and trait-by-trait equality dropped | § Test fixtures |
| RV-029 F-7 | chrome wrappers dropped; `placed-*` renamed; `tab-label` unexported | § Surface and layering tidy |
| RV-029 F-8 | model-owned key constructors and readers; the WM applier uses the readers | § Surface and layering tidy |
| RV-029 F-9 | `rule-traits-reserve` in the facade and `*facade-exports*` | § Surface and layering tidy |
| RV-029 F-10 | `enter-keymap` / `leave-keymap` defined in `commands.lisp`; symbols stay in `orrery.wm` | § Surface and layering tidy |
| RV-029 F-11 | one private constant `+switch-window-keymap+` | § Surface and layering tidy |
| IMP-036 | the rule applied to every shipped default; perturbation runs | § Test independence |
| CHR-006 | `recent-child` (DEC-065) | § Model module shape |
| CHR-010 | closes without a helper: the shared step is `neighbour` (inq-9) | § Tree-edit naming and decomposition |

Only one item is waived: the tab-bar-style part of RV-029 F-5 (DEC-082). RV-029 F-12 went to CHR-014 and is out of scope.

### Reconcile, not this slice

These records name code this slice renames or moves. They are updated at
reconcile through a REV, not edited here: SPEC-002 (Structure, Tree edits,
Verification, Terms), DEC-024, DEC-025 (hint mechanism wording), DEC-027 (an
amendment note for the new home), DEC-031 (a note that the properties use the
test WM), DEC-042 (key readers) and DEC-047.

<!-- doctrine:section sec-10 -->
## Code impact

Paths and what changes in each. These are the slice's design-target
selectors.

| path | change |
|---|---|
| `orrery.asd` | `model`: add `side` after `rule` and `neighbour` after `plan`. `orrery/tests`: order `package`, `tree-literal`, `named-trees`, then the `fixtures` module (replacing `fixtures`), then the test files; add `neighbour` after `direction` |
| `src/packages.lisp` | model: a "sides" group; `hint`, `hint-target`, `hint-side`; the chrome key readers; drop `ring-strips`, `tab-bars`, `tab-label` and `resolve-position`; add `bar-tab-steps` to the test hooks. wm: `*new-window-policy*`; `cell-hint` to the test hooks. commands and facade: `*entry-policy*`, `*new-window-policy*`, `rule-traits-reserve`. Facade docstring: the fresh-image line |
| `src/model/side.lisp` (new) | `axis-step`, `side-direction`, `side-rule`, `side-ordered` |
| `src/model/neighbour.lisp` (new) | `side-span` … `plan-neighbour`, moved unchanged |
| `src/model/rule.lisp` | loses `axis-step` |
| `src/model/tree.lisp` | renames (DEC-063, DEC-078); `reorder-window`; `fresh-child`, `insert-at`, `insert-beside`; `tree-insert` dispatches; the `hint` struct; `policy-position` reads it; loses `side-rule`, `side-ordered` |
| `src/model/direction.lisp` | loses `side-order` and directional focus; `enter-container`, `vacate`; `entry-anchor` takes `:entry-policy` and calls `recent-child`; `toward`'s parameter |
| `src/model/plan.lisp` | `recent-child`; `active-child` calls it |
| `src/model/chrome.lisp` | key constructors and readers (no edge reader); wrappers deleted; `placed-*` renamed |
| `src/wm/cell.lisp` | `*new-window-policy*`; `set-hint` builds a hint; `cell-remove-windows` reads `hint-target` |
| `src/wm/wm.lisp` | `adopt-window` reads `*new-window-policy*`; local `tree-position` |
| `src/wm/chrome.lisp` | three sites use the key readers |
| `src/wm/mode.lisp` | loses `enter-keymap`, `leave-keymap` |
| `src/commands/commands.lisp` | `*entry-policy*`; `focused-window`; `enter-keymap`, `leave-keymap`; `+switch-window-keymap+` |
| `t/fixtures/` (new; replaces `t/fixtures.lisp`) | `globals`, `sides`, `wm`, `styles`, `plans`, `keymaps`, `requests`, `rules`, `answers` |
| `t/neighbour.lisp` (new) | the `directional-focus` suite, moved from `t/direction.lisp` |
| `t/package.lisp` | `run-suite` stops setting `*style*` |
| `t/properties.lisp` | the test-WM runner and snapshots; generators; deleted property; no `ignore-errors`; the edge-move properties bind `*minimum-share*` through `with-minimum-share` |
| `t/direction.lisp`, `t/rules.lisp`, `t/tree.lisp`, `t/plan.lisp`, `t/chrome.lisp`, `t/paint.lisp`, `t/cell.lisp`, `t/commands.lisp`, `t/keymap.lisp`, `t/mode.lisp`, `t/seat.lisp`, `t/layer-shell.lisp`, `t/session.lisp`, `t/layers.lisp`, `t/tree-literal.lisp` | helpers move out to the fixtures; renames; independence and shape fixes |
| `t/headless.lisp`, `t/modes.lisp`, `t/chrome-headless.lisp`, `t/bindings.lisp`, `t/arrangement.lisp` | the save macros move out; `with-orrery` supplies the zero style (`:style`); one switcher fixture; `chrome-test-style`'s docstring says why it differs (DEC-082); the comment fix |
| `t/chrome-applier.lisp` | key reads through `chrome-key-kind`; the ordinal raise test |
| `scripts/perturb-defaults.lisp` (new) | the default-perturbation driver (§ Checking the rule) |
| `justfile` | `style-independence` runs the driver's style row |
| `README.md` | the user-facing mentions of the two policy variables renamed |

`t/shutdown.lisp` already binds its own key inside `with-saved-root-keymap`
(§ The rule, applied), so it does not change. The sweep in § Test
independence may reach other `t/` files. Those are covered by the `t/**`
scope selector.

