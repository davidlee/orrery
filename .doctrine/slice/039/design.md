<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

A layout rule reads settings, its **params**, from the container it lays out:
`master-stack` reads the master's share of the width (`:ratio`), a scrolling
strip (`run-h`) the width of a column. A param the container does not store
takes a default, and today each default is a literal in the code that reads it,
such as `(getf params :ratio 1/2)`. Config can set a param on one container at a
time, but cannot say what every master-stack starts with. Nor can it say which
rule a new context starts with, except by reordering `*rules*`, the list that
`cycle-rule` steps through.

After this slice config can say both:

```lisp
(setf (rule-default 'master-stack :left-max) 1) ; one column left of the master
(setf *default-rule* 'run-h)                    ; new contexts scroll
```

A value stored on a container still wins over a default. As shipped, every
layout is what it is today.

### Four words

- The **stored entry** is what a container keeps for its current rule: a plist,
  one per rule that has used the container (DEC-206).
- The **defaults** of a rule are its plist in one table, `*rule-defaults*`.
- **Style-derived params** are those a rule takes from the style through its
  `:style-params` trait, such as a bar's height.
- The **params in effect** are the three laid over each other: stored entry,
  then style-derived, then defaults. The first that has the key wins, and a
  stored nil counts as having it.

### How a param reaches its reader

The diagram shows who composes params and who writes them.

```mermaid
flowchart LR
  config["config: rule-default"] --> table["*rule-defaults*"]
  style["style"] --> compose
  table --> compose["params-in-effect"]
  stored["stored entry (in the tree)"] --> compose
  compose -->|with style| evaluator["rule call, camera, reserve"]
  compose -->|"rule-params, no style"| decisions["handlers, resize, motion"]
  decisions -->|"one change"| writer["container-with-param"]
  writer --> stored
```

One function composes. The evaluator, which has the style, passes it in; the
direction, resize and motion code has no style and reads no style-derived param,
so it asks for the rest through `rule-params`. A rule function itself is handed
its params and never consults the table, as REQ-034 requires. Nothing leads from
the composed params back to the stored entry: a writer names one change, and
that alone is stored (§ Writing and clearing a param).

### Where the boundary sits

| layer | owns |
|---|---|
| model, `rule-defaults.lisp` (new) | the table, its shipped value and its accessors |
| model, `tree.lisp` | the stored entry, the composition, the writers |
| WM, `cell.lisp` | `*default-rule*`, beside `*rules*` |
| commands | the `tree` query, which goes on reporting the stored entry (DEC-505) |

### Decided by the drafter

The inquiry's rulings are DEC-501 to DEC-507. Three points came up in drafting
and are decided here, for the reader to accept or refuse:

1. A rule derived from a built-in takes that rule's defaults explicitly, in one
   line beside its traits (§ The defaults table).
2. A reserve function is handed the params in effect, style included, as the
   rule is (§ The defaults table).
3. A changed default does not make a plan stale (§ When a change shows).

### Out of scope

Checking a param's name, type or range, and listing a rule's params (IMP-055);
defaults per context (IMP-108); moving style-derived params into the table.

<!-- doctrine:section sec-2 -->
## The defaults table

### The table

`src/model/rule-defaults.lisp` is new and compiles after `rule.lisp`, before
`tree.lisp`, which reads it.

```lisp
(defvar *rule-defaults*
  '((master-stack :ratio 1/2 :left-max 0)
    (run-h :width 1/2 :margin 32 :duration 180 :easing :cubic-out
           :column-rule share-v)
    (accordion :duration 220 :easing :expo-in-out))
  "What each rule's params are where its container stores none: an alist of rule
symbol to params plist.")

(defun rule-defaults (rule)
  "The default params of RULE, a plist; empty when it has none. The table's own
list: read it, never modify it."
  (rest (assoc rule *rule-defaults*)))

(defun (setf rule-defaults) (defaults rule)
  "Give RULE the params plist DEFAULTS in place of all it had."
  (let ((defaults (exact-params defaults)))
    (setf *rule-defaults*
          (acons rule defaults (remove rule *rule-defaults* :key #'first)))
    defaults))

(defun (setf rule-default) (value rule key)
  "Make VALUE the default of RULE's param KEY, its other defaults kept."
  (setf (rule-defaults rule) (params-with (rule-defaults rule) key value))
  value)
```

- **One home (DEC-502).** It is a variable, so a test rebinds it with `let`, and
  a `defvar`, so reloading orrery keeps what config set.
- **Never modified in place.** Each setter builds a new list and stores it whole.
  The shipped literal is safe, a `let` binding does not leak, and a reader on
  another thread sees the old table or the new one, never a part.
- **Read-only to its readers.** `rule-defaults` answers the table's own list, as
  `container-params` does the tree's. The setters are the only way to change it:
  a `(setf (getf ...))` on what it answers would modify the shipped literal.
- **Exact numbers, and a copy.** `exact-params` answers a fresh list with each
  float made a rational, as `tree-set-param` does for a stored value, since
  layout is exact. Two rules therefore never share a list, even when one was
  given the other's defaults.
- **Not checked.** A default nobody can use fails as the same stored value does
  today. A bad `:duration` or `:easing` means no motion and a warning (DEC-342).

`rule-defaults`, its setter and `(setf rule-default)` are exported through
`orrery`. The variable is exported from the model only, for tests and the
perturbation script.

### Composing the params

```lisp
;; tree.lisp
(defun stored-rule-params (container)
  "The entry CONTAINER stores for its current rule, without defaults.")

(defun params-in-effect (container style-params)
  "CONTAINER's stored entry over STYLE-PARAMS, those over its rule's defaults."
  (params-over (stored-rule-params container)
               (params-over style-params
                            (rule-defaults (container-rule container)))))

(defun rule-params (container)
  "The params of CONTAINER's current rule, its defaults included. What the rule
derives from the style is not here: only the evaluator has the style."
  (params-in-effect container '()))
```

`params-over` moves from `plan.lisp` to `lists.lisp`, beside `params-with`,
since `tree.lisp` compiles earlier. `stored-rule-params` is today's `rule-params`
under a name that says what it leaves out. It is exported from the model, for
the `tree` query and the tests' tree printer, and not from `orrery`: config that
wants every stored entry has `container-params`.

In `plan.lisp`, `rule-call-params` becomes `params-in-effect` with what the
rule's `:style-params` trait answers, and the bars put on a rule without
`:collapses` use `params-in-effect` with `bar-params`.

**Reserves.** A reserve function cuts a tab bar's space from a container before
its rule is called. It is handed the stored entry and the style, and
`tab-reserve` picks `:bar-height` from them itself. Handing it `rule-params`
would let a configured `:bar-height` default beat the style there, and lose to it
everywhere else. So `container-reserve` passes `rule-call-params`, `tabbed`
declares `:style-params 'bar-params`, and `tab-reserve` reads its height from the
params alone. A test that calls `tab-reserve` directly passes it a height; that
the style wins over a default is tested where the params are composed.

### The fallbacks go

Every literal fallback for a key in the table is removed: in `master-ratio`,
`run-width`, `run-margin`, `run-duration`, `run-easing`, the four reads of
`:left-max`, and `fold-after`, whose accordion defaults were passed to the
strip's readers as an optional argument (DEC-506). That argument goes. Fallbacks
for style-derived keys, such as `:open-min`, stay.

`invalid-motion-params` then checks an accordion against its own defaults, not
the strip's, because it is given params that already hold them.

`run-column-rule` reads `:column-rule` and answers `share-v` for nil and for a
root-only rule. `*column-rule*` is removed (DEC-503).

### Rules derived from a built-in

Config may derive a rule: a function that calls `master-stack` or `run-h`, with
that rule's traits. Its containers name the new rule, so the built-in's defaults
do not apply to them, and the literal that stood in until now is gone. It takes
them as it takes the traits:

```lisp
(setf (rule-traits 'thirds) (rule-traits 'run-h)
      (rule-defaults 'thirds) (rule-defaults 'run-h)
      (rule-default 'thirds :width) 1/3)
```

This copies the defaults of that moment. Without the second line such a rule
fails when it, or the camera, does arithmetic on a missing param; the failure is
contained to its cell and reported. The user's config has no such rule today.
Inheriting defaults by some trait of the rule was considered and refused: it
would need a rule about which built-in a rule resembles.

A rule that is called directly, as a test may, must likewise be given all its
params.

<!-- doctrine:section sec-3 -->
## Writing and clearing a param

Until now a writer took the whole entry, changed one key and stored the whole
entry back. With `rule-params` holding the defaults, that would store every
default, and the container would stop following them. So no writer handles an
entry any more (DEC-504).

### The two writers

```lisp
;; tree.lisp
(defun container-with-param (container key value)
  "CONTAINER with VALUE stored as param KEY of its current rule, and nothing
else changed. CONTAINER itself when it stores that already.")

(defun container-without-param (container key)
  "CONTAINER with no param KEY stored for its current rule, so that the default
applies. CONTAINER itself when it stores none.")
```

Both change `stored-rule-params` and store the result through one internal
function, today's `container-with-rule-params` renamed `container-with-entry`.
`container-with-param` replaces the old name in the model's exports and in
`orrery`'s. It makes a float a rational, so that every writer does.

A value equal to the default is still stored: it says that this container stays
as it is when the default changes.

### The tree edits

| edit | does |
|---|---|
| `tree-set-param tree target key value` | as today, now by `container-with-param` |
| `tree-clear-param tree target key` | new: by `container-without-param`; answers the same tree when nothing was stored |

Both are exported through `orrery`. Clearing is the way back to a default for
every param, and for a style-derived one the way back to the style. Nothing else
means "use the default": a stored nil is a value like any other. For `:widths`
and `:centre-fitting` it means off, and for `:column-rule` it now means
`share-v` (DEC-503).

### The writers in the rules

| writer | file | stores |
|---|---|---|
| `with-left-count` | `builtin-rules.lisp` | `:left-max` |
| `master-stack-mirror` | `direction.lisp` | `:left-max` |
| `move-divider` | `resize.lisp` | `:ratio` |
| `hop-answer`, `bar-pass-answer` | `direction.lisp` | `:left-max`, through a step answer |

`with-left-count` and `move-divider` compare against the params in effect and
store nothing when the container already shows the count or the ratio asked for.
A container that never needed an override therefore keeps following the default.

### The step answer

A step handler may answer that its container's children are reordered. DEC-205
gave that answer a whole entry; it now carries changes:

```lisp
(:replace CHILDREN)                      ; reordered, params untouched
(:replace CHILDREN :left-max 2)          ; reordered, one param stored
```

`replaced-parent` applies each change with `container-with-param`. An answer with
no change was an error until now and is the ordinary case from here on.

A handler written for the old answer must not pass unnoticed. Its nil entry, or
its plist in one piece, leaves an odd number of elements after CHILDREN, which a
loop over pairs would store as a param named nil or named by a list. So
`replaced-parent` signals an error unless the changes come in pairs, as it does
when a handler loses or duplicates a child. Orrery's two handlers are the only
ones known; SPEC-002 and the facade's documentation state the new form for any
other.

### The `tree` query

`tree-items` in `queries.lisp` reads `stored-rule-params`, so the query's
`params` field and its printed line stay as they are (DEC-505). They show what a
container overrides, which is what `tree-clear-param` can clear.

### Saved state

The restart file holds stored entries, read from the tree, so no default is
saved and the format does not change. An override equal to the default is saved
as any other.

<!-- doctrine:section sec-4 -->
## The default rule

### New contexts

```lisp
;; cell.lisp, beside *rules*
(defvar *default-rule* 'master-stack
  "The rule a new cell's root container takes. Any rule will do, one that is
root-only included.")
```

`make-cell` reads it in place of `(first *rules*)`, which covers the first
context, every later one, the pinned context and the pads, as today. `*rules*`
is then the cycle and nothing else, and `*default-rule*` need not be in it.
There is no fallback from one to the other: a config that reordered `*rules*` to
choose the first rule must set `*default-rule*`. The user's does not reorder it.

Like `*rules*`, the variable is trusted config and is not checked.

**A default set in the init file** (added 2026-12-26 by user ruling, after
PHASE-05). The first context and the pinned one are made when the WM starts, held,
before the init file loads, so `make-cell` alone gives them the value from before
it. When the hold is released (`release-restore`, on the WM thread, before any
window is adopted and before a saved state is applied), a root nothing has touched
since it was made takes the `*default-rule*` of that moment. A root the init file
gave a rule or params keeps them. A saved state that is applied replaces these
roots as it always did; one that fails leaves them with the new default. After the
release nothing follows the variable: a later change affects only contexts made
after it.

The step is contained: a default that is no rule is reported and does not delay a
restore. One that names no function reaches these roots as it reaches any new one, and
their windows are not laid out until the rule is set. A context made during the hold,
by the init file or as the trailing one, keeps the default of its making, so an init
file sets the default before it names a context. (Added at reconcile, RV-316 F-3.)

### A saved rule that no longer exists

At a restart a container whose saved rule cannot be found takes the default rule
(DEC-194), at any depth. `resolve-rule` with no names answers `*default-rule*`.
With `run-h` as the default, that would put a strip inside another layout, which
every command refuses. The rebuild therefore looks at where the container is
(DEC-507):

```mermaid
flowchart TD
  start["container whose saved rule does not resolve"] --> root{"root of a context?"}
  root -->|yes| default["*default-rule*"]
  root -->|"no: nested, or a float"| only{"is the default root-only?"}
  only -->|no| default
  only -->|yes| share["the share along its axis: share-h for run-h"]
  default --> note["the note names the rule taken"]
  share --> note
```

A floating container counts as below the root: no float may have a root-only
rule either.

`tree.lisp` makes the same substitution today inside `run-rule`, for windows
that leave a strip together. It becomes a function both call:

```lisp
;; rule.lisp
(defun nestable-rule (rule)
  "RULE, or, when it is root-only, the share along its axis: what a container
below a root may have in its place.")
```

In the model, `tree-from-saved` is called for a context's root by the WM and for
everything below it by `item-from-saved`. The latter says so with a keyword,
`:nested-p t`, which `rule-from-saved` uses to choose the rule **before** it
writes the note, so that the note names the rule the container really has. The
container's params are kept, one entry per rule as saved.

`run-column-rule` keeps its own answer, `share-v`: a column's children stand one
above the other, across the strip's axis and not along it.

### When a change shows

A changed default, like a changed `*style*`, takes effect at the next manage
sequence, one pass of the window manager's thread over its state, because
`arrange` plans every shown cell again in each one. At the REPL, `(refresh)`
asks for one. A hidden context is planned when it is next shown. A new
`*default-rule*` affects only contexts made after it, and a new `:column-rule`
only columns made after it.

A plan is a value, and a drag asks whether the stored one is still current
before it acts on it (`plan-current-p`). That test does not look at the
defaults, and presses, resizes and releases are handled **before** `arrange`. So
when config is evaluated during a drag or just before a press, one pass can
combine the geometry on screen with the new defaults:

| input | what can happen |
|---|---|
| a press that starts a drag | the window is the one shown under the pointer; which edge it owns is decided by the new columns, so the grab may take another edge or none |
| a running resize | each step is worked out again from the tree at the grab, so the edge can jump once, as a column without a width of its own starts from the new `:width` |
| the release of a carried tile | the drop goes where the hint showed it, and the same pass lays the result out by the new defaults |

Each result is a valid tree that the user could have made by hand, and the next
input sees the new layout. Preventing it means storing the table on every plan.
That is not worth its cost for config evaluated in the middle of a drag, so the
plan carries nothing more.

<!-- doctrine:section sec-5 -->
## Tests and the perturbation run

Tests set what they read (STD-001): a test that needs a default binds
`*rule-defaults*` to a table of its own, and one that makes a context binds
`*default-rule*`. The shared bindings live in `t/fixtures/` (STD-003):
`with-manage-rules` binds `*default-rule*` too, and a new `with-rule-defaults`
binds the table. All of it is pure except where the table below says otherwise.

### A default acts as the same value stored

The slice's main risk is a decision that still has a default of its own, or a
missed reader. The perturbation run does not find these: it names tests that
read a shipped default, not code. One table-driven test does, by comparison. For
each decision below, under a table of unusual values:

- the tree **without** the param, and the same tree with the table's value
  **stored**, give the same outcome: the same placements for a rule or camera,
  the same children, columns and effective params for an edit;
- after an edit, the first tree stores the key the edit changes and no other;
- an edit that changes no param stores nothing: a window that passes a bar while
  the columns stay as they are, and a left count or a ratio that is already the
  one asked for. A default changed afterwards is then followed.

| param | decisions |
|---|---|
| `:left-max` | the rule; a move to a column's top or bottom, past a bar, and into the other column; a join beside the master; the mirror; the refit when items enter, leave, are grouped or spread; `left-max-adjusted`; the vertical edge move; `weight-sharers`; an edge facing the master; the edge of a run across columns; a refit past a column of bars |
| `:ratio` | the rule; the divider's move |
| `:width` | the rule; the camera's extent; the camera that centres; an edge move; `tree-cycle-column-width` |
| `:margin` | the camera |
| `:column-rule` | a window put above or below a column; a join in a strip |
| `:duration`, `:easing` | the slide of a strip; the fold of an accordion |

The second and third bullets are DEC-504's evidence.

### The other behaviours

| behaviour | cases |
|---|---|
| order of the three sources | stored over style over default, with each absent in turn; a stored nil wins; the same order for the rule, for bars on a rule without `:collapses`, and for a tab bar's reserve |
| changing a default | the next plan follows it; a container that stores the param does not move; a rule's other defaults are kept; an earlier value of the table, and a list handed to a setter, are unchanged; a float becomes a rational |
| overrides | a stored value equal to the default survives a changed default, and a save and restore; once cleared, the container follows the new default |
| clearing | only the key named goes; the other params and other rules' entries stay; the same tree when nothing was stored |
| step answers | reordered with no change keeps the params; with a change stores it and keeps the rest; a lost or repeated child is an error, and so is an answer in the old form, with a nil or a plist in one piece |
| the column rule, with `tabbed` as the default | an absent `:column-rule` gives `tabbed`; a stored nil gives `share-v`; a stored rule that no longer exists at a restart is dropped, so the strip then gives `tabbed` |
| derived rule | with the built-in's traits and defaults copied it lays out as the built-in; a later change to the built-in's default does not reach it |
| the `tree` query | reports stored params only |
| default rule | the first context and a new one take it, `run-h` included, whatever `*rules*` holds |
| restore, with `run-h` as the default | an unresolved root takes `run-h`; a nested one and a floating one take `share-h`; each note names the rule taken; with `tabbed` as the default all take `tabbed` |
| bad motion defaults | no motion and one warning, for a strip and for an accordion, each judged by its own defaults |

### Tests that change

- Tests that only pin a shipped default go, such as `run-width` or `run-easing`
  of an empty plist (STD-002).
- Tests that call a rule function or a reader directly pass all the params it
  reads.
- Tests that bind `*rules*` to choose a root's rule bind `*default-rule*`. Those
  that bind it for the cycle stay.
- Tests that bind `*column-rule*` bind the table.
- The tree printer in `t/tree-literal.lisp` prints `stored-rule-params`, so tree
  literals keep showing what is stored.
- The step-answer tests and the hop's property test follow the new answer.

River tests change only in what they bind; none is added. Everything here shows
in a plan or a tree (STD-005).

### The perturbation run

`scripts/perturb-defaults.lisp` changes every shipped default and runs both
suites (POL-002). The rows:

| row | sets |
|---|---|
| `rule-defaults-master-stack` | `:ratio` 3/7, `:left-max` 1 |
| `rule-defaults-run-h` | `:width` 2/7, `:margin` 17, `:duration` 70, `:easing` `:linear`, `:column-rule` `tabbed` |
| `rule-defaults-accordion` | `:duration` 130, `:easing` `:cubic-in-out` |
| `default-rule` | `share-v` |
| `rules` (kept) | the list reversed; now the cycle only |

The `column-rule` row goes. The three rows set the same variable, one after the
other. Each builds a new table from the one before it, so each also works alone,
as `just perturb NAME`.

The runner checks only that a variable changed as a whole, which one key would
satisfy. A row's form therefore compares its plist with the shipped entry, and
stops the run when a shipped key is missing from the row or keeps its value. A
key added later to a rule that has a row fails there; a rule new to the table needs a
row of its own.

<!-- doctrine:section sec-6 -->
## Code impact, documents and governance

### Source

| path | change |
|---|---|
| `src/model/rule-defaults.lisp` (new) | `*rule-defaults*`, `rule-defaults` and its setter, `(setf rule-default)` |
| `orrery.asd` | the new file, after `rule` |
| `src/model/lists.lisp` | `params-over`, moved from `plan.lisp`; `exact-params` |
| `src/model/rule.lisp` | `nestable-rule` |
| `src/model/tree.lisp` | `stored-rule-params`, `params-in-effect`, `rule-params`; `container-with-param`, `container-without-param`; `tree-clear-param`; `run-rule` by `nestable-rule` |
| `src/model/builtin-rules.lisp` | fallbacks removed; `*column-rule*` removed; `tabbed` gains `:style-params`; `with-left-count` |
| `src/model/plan.lisp` | `rule-call-params`, `container-reserve` and the bars by `params-in-effect` |
| `src/model/animation.lisp` | `fold-after` without its own defaults |
| `src/model/direction.lisp`, `src/model/resize.lisp` | writers name one change; the `:replace` answer |
| `src/model/restart-state.lisp` | the rule of a nested container |
| `src/wm/cell.lisp`, `src/wm/restore.lisp` | `*default-rule*` and its readers |
| `src/wm/context.lisp` | marks the first contexts, on a held WM, to take the default rule at the release |
| `src/commands/queries.lisp` | the `tree` query reads the stored entry |
| `src/packages.lisp` | exports; the facade's documentation of params |
| `scripts/perturb-defaults.lisp` | the rows |
| `t/` | § Tests and the perturbation run |

### What config sees

| added to `orrery` | removed from `orrery` |
|---|---|
| `rule-defaults` (readable and settable) | `*column-rule*` |
| `rule-default` (settable only) | `container-with-rule-params` |
| `*default-rule*` | |
| `tree-clear-param` | |
| `container-with-param` | |

`rule-params` keeps its name and now includes the defaults. The user's config
uses neither removed name and needs no change to load. Setting a default there
waits until the build that has it is promoted.

### Documents

- `docs/layout.md`: how to set a rule's default and the default rule; the "when
  unset" wording; the column rule, without the variable and without `nil` as a
  way back; clearing a param; defaults for a derived rule.
- `docs/architecture.md`: the new file, and `*default-rule*` in `cell.lisp`'s
  row.
- `docs/control-socket.md`: the `tree` query's `params` are the stored ones.

### Specs and decisions, at reconcile

| record | what changes |
|---|---|
| SPEC-002 (arrangement engine) | the params model and its three sources; the `:replace` answer; reserves handed the params in effect; `cross-rule`; `tree-clear-param`; the defaults of `accordion` and `run-h` come from the table |
| SPEC-004 (restart state) | the default rule is `*default-rule*`; the substitution below the root; an unresolved `:column-rule` then follows the default |
| SPEC-005 (extension API) | the facade table; `*rules*` as cycle only, in its prose and in REQ-062; the column rule's home |
| DEC-194 | the fallback at restore is `*default-rule*`, and below a root never a root-only rule; the note names the rule taken |
| DEC-205 | the answer carries changes, not an entry |
| DEC-206 | `rule-params` includes the defaults; `stored-rule-params` is the entry |
| DEC-221, DEC-330 | the settings stay params of the root; their defaults are now config's to change, with a perturbation row |
| DEC-294 | a new root's rule comes from `*default-rule*` |
| DEC-410 | the table holds the column rule's default |

Decisions are amended by a dated note in their body.

### What is left for others

- IMP-055 keeps the declaration, checking and listing of params. It can check
  the table against its declarations.
- IMP-108 (setups per context) starts from one global default rule.
- A style-derived param may be put in the table, but has no effect while the
  rule's `:style-params` trait supplies it: the style wins. `:widths` is not
  derived from the style, so a default for it works, and wins over
  `*column-width-presets*`.

