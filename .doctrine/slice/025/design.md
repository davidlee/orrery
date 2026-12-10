<!-- doctrine:section sec-01 -->
## Design problem and boundary

### What changes

`current-cell` answers three questions at once, and today they have one answer
because one context is shown at a time:

| question | who asks | today's answer |
|---|---|---|
| which cell is this pass for? | `arrange`, `render`, `wm-desired-chrome`, `plan-inputs`, `fresh-plan` | the current context's cell |
| which cell holds this window, as shown? | commands on a window, a click, a strip press | the current context's cell |
| which context does the sequence act on? | context switching, new-window admission | `current-context` — never `current-cell` |

The third row never asked `current-cell`: that code asks `current-context` and
takes `context-cell` where it needs a cell. So the split is two ways, not three.

This slice names the two apart:

- `presented-cell (wm)` — the cell the coming pass is for. It replaces
  `current-cell` everywhere, with the same body.
- `showing-cell (window wm)` — the presented cell that holds WINDOW, or NIL.
  New.

`current-cell` is retired: in `src/`, in `t/` and in the user's config, by
mechanical rename, with no alias left behind.

No behaviour changes, with one exception this slice introduces on purpose: a
command that resolves a cell and finds none does nothing, where today it
would act on a cell that does not hold its subject. Only `edit-float-box`
can be reached that way — its `WINDOW` argument need not be in the
presented cell, and today it writes that window's float box from the
presented cell's area and style — and after the guard it writes nothing.
With one context presented, `showing-cell` answers `presented-cell` for
every window of the current context, and NIL for every other window.

### The counts in this design are a snapshot

Every number here — symbol occurrences, uses, the split between the two names,
occurrences in `t/`, prose mentions — was counted from the tree on 2026-12-10
and will drift. None of them carries a conclusion: each site's classification
rests on the reason given beside it, not on the tally. A later edit that adds or
removes a site reopens that row, not the design, and nobody should spend a phase
reconciling a stale count.

### Why now

The two questions stop agreeing when a second context is on screen: a pad or
the pinned layer (IMP-114), or a context embedded in another's tree (IDE-024).
A focused pad window is then held by a cell other than the one whose tiles lie
under it, and RFC-003 §2.1 already requires a click to record
`(showing-cell . window)` rather than the base cell. Naming the two apart while
they still agree means the later work supplies one thing — what `showing-cell`
walks — instead of re-deciding, site by site, which cell shows a window.

That is true of the sites that ask the resolver. The sites that keep reading
`presented-cell` are not one question either, and *The site-by-site table* says
which question each of them asks.

### The three cell facts

Three facts about cells coexist after this slice. Two of them already exist.

```mermaid
flowchart LR
  A["arrange / render / chrome"] --> PC["presented-cell<br/>the cell this pass is for"]
  A -->|render writes| RC["wm-rendered-cell<br/>the cell the last render drew"]
  D["drag-start-site"] --> PC
  D --> RC
  F["focused-window"] -->|focus history| PC
  K["click-focus"] --> SC["showing-cell (window)<br/>the presented cell holding it, or NIL"]
  R["press-strip"] --> PC
  C["commands on a window"] --> SC
  S["commands on the selection or :root"] --> PC
```

`presented-cell` changes the moment a command switches context, before anything
is drawn. `wm-rendered-cell` is written only by `render` and lags: between a
context switch and the next render the two differ, and `drag-start-site` refuses
to start a drag in that window. `showing-cell` is a question about a window, and
answers from what is presented now — never from the stored plan, which lags a
drain (DEC-032) and records no cell, and never from a search over cells, which
is ambiguous while one window may be a member of two contexts.

### Where the boundary sits

In scope: the two names; the resolver and its NIL contract; every
`current-cell` site under `src/` classified and renamed, together with the reads
that take the presented cell by default rather than by name; `t/` and the config
renamed with the symbol; two-cell behaviour tests for the resolver.

Out of scope, unchanged: a second shown context of any kind; floating
containers (IMP-093); the selection naming its container by id (IMP-058, which
runs next); several outputs (IMP-004); a stop from `move-to-context` (IMP-122).
`focused-window` keeps reading the presented cell's focus history — it is the
root of the subject chain, and IMP-114 makes it read across the shown stack.

### Decisions this design rests on

- **DEC-244** — two names; `current-cell` retired everywhere; existing tests
  renamed, not altered.
- **DEC-245** — `showing-cell` reads the presented cells' membership by
  `cell-holds-window-p`; NIL when none holds the window; NIL means the command
  does nothing; the higher layer wins when several cells are presented, which is
  IMP-114's stack to supply.
- **DEC-246** — `wm-rendered-cell` stays a fact of its own, with its one writer
  and its one reader.
- **DEC-247** — a wrong classification is caught by two-cell behaviour tests and
  the census; the table is a record, not a gate.
- **DEC-248** — the sites whose subject is not a window ask `presented-cell`; the
  container question belongs to IMP-058.


<!-- doctrine:section sec-02 -->
## The two names

### `presented-cell`

```lisp
(defun presented-cell (&optional (wm *wm*))
  "The cell the coming pass is for: the cell of WM's current context. Not the
cell that shows a given window — that is SHOWING-CELL — and not the cell the
last render drew — that is WM-RENDERED-CELL. On the WM thread only."
  (context-cell (current-context wm)))
```

`src/wm/context.lisp`, where `current-cell` stands today, with the same body and
the same `check-wm-thread` guard, which it inherits through `current-context`.
The old docstring — "the only way code finds a cell to show" — is a claim this
slice withdraws: `showing-cell` is a second way, asked a different question.
The one other place that asserts it, the `contexts` slot's documentation in
`src/wm/wm.lisp:129`, is rewritten with the rename; it would otherwise become
false.

Exported from `orrery.wm` and `orrery` (`src/packages.lisp:262`, `:516`) in
place of `current-cell`.

### `showing-cell`

```lisp
(defun showing-cell (window &optional (wm *wm*))
  "The presented cell that holds WINDOW — a leaf of its tree or an entry of its
floating list — or NIL when no presented cell holds it. Reads what is presented
now: never the stored plan, which lags a drain and records no cell, and never a
search over cells, which is ambiguous while one window may be a member of two
contexts. A NIL window answers NIL. NIL means the caller does nothing. When
several cells are presented the higher layer wins (RFC-003 §2.4); the stack that
decides it is IMP-114's, and the single PRESENTED-CELL read becomes a walk over
it then. Called on another thread while the WM runs, it signals the error
PRESENTED-CELL raises — the same guard, taken before the membership test — and
names CALL-IN-WM."
  (let ((cell (presented-cell wm)))
    (when (cell-holds-window-p cell window) cell)))
```

Beside `presented-cell`, exported from the same two packages.

`window-cells` (`src/wm/context.lisp:118`) already answers which cells hold
a window, most recently used first. It is not the resolver: its first
element is another context's cell whenever the presented one does not hold
the window, and the NIL answer is the contract.

**What it costs.** One membership walk of the presented cell per resolve: its
floating list, then its tree, by `cell-holds-window-p` (`src/wm/cell.lisp:168`),
which keeps its own explicit pending list and never recurses. A command that
resolves a subject passes that cell on: the two helpers that also need it,
`focused-neighbour` and `float-focused-p`, take it as an argument.
`click-focus` already called that predicate by hand and loses nothing. One
command resolves twice, and keeps doing so: `group` resolves the focus's cell
for `focused-neighbour` and again inside `edit-focused-window`, which takes no
cell and is not widened for one caller. `swap-last` reads the presented cell's
history for `previous-window` — which window *this context* showed last — and
then lets `edit-focused-window` resolve the cell that *shows* the focus. Two
different questions: with one context presented their answers coincide, and that
coincidence is what the split exists to retire, not evidence that they are one.

`cell-holds-window-p` is documented safe in `publish-state` and in manage's
cleanup, because its pending list is explicit (`src/wm/cell.lisp:168-176`), and
the resolver inherits that safety: it adds one walk of the presented cell per
call and nothing else. The docstring therefore carries no caution, only the
WM-thread note.

**Thread.** On the WM thread only: `presented-cell` runs `check-wm-thread`
through `current-context`. Commands run in the mailbox drain; `click-focus` is
posted to it from a press, or reached from the manage sequence's press handling.

**What NIL means.** The command does nothing. The membership test lives only in
the resolver: each site that asks resolves once and stops on NIL with one
`when`, and no site that asks re-tests membership — see *Guards and callers*.

### What does not change

- `focused-window` (`src/commands/commands.lisp:30`) keeps reading
  `(seat-focus (current-seat) (presented-cell))`. It *defines* which window is
  focused, by asking the presented cell's history; it does not ask which cell
  shows a window. IMP-114 makes it read across the shown stack, and the command
  sites then resolve through `showing-cell` without further change.
- `wm-rendered-cell` keeps its slot, its single writer in `render` and its
  single reader in `drag-start-site`.
- `context-cell`, `current-context` and the context sequence are untouched.


<!-- doctrine:section sec-03 -->
## The site-by-site table

### How to read it

A site asks `showing-cell` when it resolves a window it is about to act on —
focus it, edit it, zoom it, float it, or ask which layer it is in. It asks
`presented-cell` when it reads the cell itself: the plan the pass evaluates, a
seat's focus history in the cell, whether a drawn cell is still the presented
one, or a subject that is not a window (DEC-248).

31 uses: **10 ask `showing-cell`, 21 ask `presented-cell`.** The definition, two
package exports and one docstring example are renamed in place and are not uses.

Those ten are the renamed sites. One command that names no `current-cell` today
gains a resolver call: `group` (`src/commands/commands.lisp:559`) passes a cell
to `focused-neighbour`, which after this slice takes one, so it resolves the
focus's cell and stops on NIL like the rest. Eleven sites ask the resolver after
this slice, ten of them renames.

`showing-cell` is always asked of a window the site already has — the focused
window, or a `WINDOW` argument. Where a site finds its subject *in* a cell's
history (`focus-last`, `swap-last`, `focus-other-layer`), the history it must
read is the focus's cell's, so it asks `showing-cell` of the focused window.
With no focus that cell's history is empty and the command already does nothing.

### The presented rows are not one question

The `question` column names what each row is really asking. The resolver's rows
all ask one thing, `window`. The presented rows ask six:

- **pass** — the cell the coming pass is for, or that a cell-level write is
  made to. Under IMP-114 these rows will most likely take a cell argument, the
  shape `focused-neighbour` gets now.
- **shown?** — is this cell still the presented one? These are the staleness
  guards; IMP-114 turns them into "is this cell still shown?".
- **switcher** — the cell whose occurrences a mode lists. Which cell that should
  be when several contexts are shown is IMP-114's question, and it may not
  follow the shown stack at all.
- **history** — a seat's focus history in the presented cell.
- **subject** — a subject that is not a window (DEC-248): a selection's tree, or
  `:root`.
- **collision** — a site whose subjects can disagree, so that no one question
  fits it. The table records today's answer and IMP-114 settles it; *The one
  collision* says why.

So the later work changes one answer for the eleven resolver sites, and revisits
the presented ones by question rather than by name.

### `src/commands/commands.lisp` — 21 uses

| site | asks | question | why |
|---|---|---|---|
| `:30` `focused-window` | presented | history | defines the focus from the presented cell's history; the root of every subject chain, not a question about a window |
| `:36` `float-focused-p` | showing (focused window) | window | is the focus a float *in the cell that shows it*? |
| `:44` `edit-focused-window` | showing (focused window) | window | edits the tree of the cell that shows the window it edits |
| `:70` `focus-in-layer-order` | showing (focused window) | window | reads the layers of the cell that shows the focus, to find its neighbour |
| `:125` `focus-last` | showing (focused window) | window | reads the focus's cell's history for the previous window, and takes the focus in that cell |
| `:137` `swap-last` | showing (focused window) | window | the same history read; the edit goes through `edit-focused-window`, which resolves the same cell |
| `:163` `switch-window` | presented | switcher | lists one cell's occurrences to start a mode; names no window |
| `:195` `focus-other-layer` | showing (focused window) | window | reads the focus's cell's history and layers to choose a target, and takes the focus there |
| `:214` `toggle-zoom` | showing (focused window) | window | edits the marks of the window's occurrence in the cell that shows it |
| `:245`, `:246` `change-selection` | presented | subject | the selection is evaluated against a tree, and the seat's focus in that cell comes with it (DEC-248) |
| `:268` `focus-sibling` | presented | subject | the selection's tree (DEC-248) |
| `:300` `edit-through-seat-selection` | presented | subject | the selection's tree (DEC-248) |
| `:345` `edit-command-container` | presented | subject | `:root` names a cell's root, not a window (DEC-248) |
| `:351` `edit-command-container-knowing-root` | presented | subject | reads that root before the edit (DEC-248) |
| `:431` `edit-float-box` | showing (`WINDOW`) | window | writes the float box of `WINDOW` in the cell that shows it |
| `:527` `focus` | showing (focused window) | window | takes the focus, in the cell that shows the focus, on the neighbour that cell's plan gives |
| `:544` `move` | presented | history | the seat's focus history in the presented cell judges the move; the selection's tree it edits is DEC-248's subject |
| `:557` `split` | presented | pass | the hint is read from the cell the entering window lands in (`entry-position`, `src/wm/context.lisp:235`); a new window lands in the current context, so a hint written to any other cell is never read |
| `:795` `item-to-adjacent` | presented | subject | the selection's tree and history (DEC-248) |
| `:817` `carry-item` | presented | collision | its item comes from `item-to-adjacent` and its move's source context is `(current-context)`; see *The one collision* |

### `src/wm/wm.lisp` — 5 uses

| site | asks | question | why |
|---|---|---|---|
| `:503` `plan-inputs` | presented | pass | the default cell of the pass's plan inputs |
| `:559` `fresh-plan` | presented | pass | the default cell of a fresh evaluation |
| `:572` `arrange` | presented | pass | the cell this pass arranges |
| `:637` `wm-desired-chrome` | presented | pass | the cell this pass draws chrome for |
| `:660` `render` | presented | pass | the cell this pass renders; it also records it as the drawn cell |

### `src/wm/seat.lisp` — 3 uses

| site | asks | question | why |
|---|---|---|---|
| `:104` `click-focus` | showing (`WINDOW`) | window | already a hand-written resolver: it tests `cell-holds-window-p` and refuses otherwise. It becomes the resolver's first caller |
| `:136` `press-strip` | presented | shown? | a staleness guard: is the strip's cell still the presented one? |
| `:233` `send-focus` | presented | pass | reads each seat's focus in the cell the pass is for |

### `src/wm/drag.lisp` — 2 uses

| site | asks | question | why |
|---|---|---|---|
| `:20` `drag-live-in-p` | presented | shown? | the drag's cell must still be the presented one — the same staleness guard |
| `:55` `drag-start-site` | presented | shown? | the same guard, beside the drawn-cell comparison: the presented cell must be the one `render` last drew |

### Not uses

`src/wm/context.lisp:54` is the definition, renamed in place with its body
unchanged. `src/packages.lisp:262` and `:516` are the two exports, in
`orrery.wm` and `orrery`. `src/packages.lisp:581` is a docstring example.

### Reads that take the presented cell by default

The rows above count the symbol. Six more sites read the presented cell by
default rather than by name, through the default cell of `plan-inputs` or
`fresh-plan`; `arrange` is in both tables, since it names the cell for `replan`
and takes the default for the inputs. They are recorded here so that the phase
landing the rename sees them; none changes behaviour while one context is
presented.

| site | reads | what it would read under a pad |
|---|---|---|
| `write-float-box` (`src/wm/wm.lisp:517`) | `(plan-inputs wm)` | the presented cell's area and style while writing `CELL`'s box — reached through `edit-float-box`, by `nudge-float` and by a move drag |
| `arrange` (`src/wm/wm.lisp:572`) | `(current-cell wm)` for `replan`, `(plan-inputs wm)` for the inputs | the same cell twice today; the two decouple the moment a pass plans a cell that is not the presented one |
| `drag-live-in-p` (`src/wm/drag.lisp:21`) | `(plan-inputs wm)` | the presented cell's inputs, for a drag whose own cell is `drag-cell` |
| `drag-start-site` (`src/wm/drag.lisp:58`) | `(plan-inputs wm)` | the same |
| `drag-finish` (`src/wm/drag.lisp:184`) | `(fresh-plan)` | the presented cell's plan, compared against the drag's own — consistent only because `drag-live-in-p` has already pinned `drag-cell` to the presented one |
| `focused-neighbour` (`src/commands/commands.lisp:520`) | `(fresh-plan)` | the presented cell's plan, for a neighbour the caller wants from the cell that shows the focus — this slice gives the helper its cell, so this defaulted read goes with it |

Removing the defaults, so that the compiler runs the census instead of this
table, touches about ten call sites and changes no behaviour. It is not part of
this slice; IMP-114 owns the pass sites, and the removal belongs with it.

### The one collision: `carry-item`

`carry-item` (`:817`) is the one site whose subjects can disagree. Its item
comes from `item-to-adjacent` (presented); the move's source context is
`(current-context)` (`move-item`, `:804`); the guard it carried asked which cell
showed the focus. Under a pad the three differ: the resolver would answer about
the pad while the item has left the base context, so the guard would say "still
held" and leave the focus behind. The row therefore asks `presented-cell`, which
is what its neighbours ask and which follows the focus when the item leaves.

`carry-item`'s own membership test stays as it is: `(cell-holds-window-p
source-cell focus)` (`:819`) is asked of `presented-cell` and decides whether
the focus follows the item out of the context it left. It is a membership test,
not a resolver guard — `carry-item` does not ask the resolver — so the rename
does not touch it, and deleting it would stop the focus following a carried
item.

The scope says a site that fits neither meaning is reported, not judged. This is
that report: `presented-cell` is the table's answer today, and IMP-114 settles
what the command should do once a pad exists.

### Two cells in one command

`move`, `focus-sibling` and `move-edge` ask `float-focused-p` — the focus's
cell — and then act through the selection, which DEC-248 keeps on
`presented-cell`. With one presented context the two agree. Under a pad they
would not; that divergence is IMP-058's and IMP-114's to settle.
`float-focused-p`'s optional cell is how a caller that has already resolved
passes its own answer down.



<!-- doctrine:section sec-04 -->
## Guards and callers

### Resolve once, stop on NIL

`showing-cell` answers NIL when no presented cell holds the window, and a NIL
cell must never reach `cell-holds-window-p`, `cell-tree`, `cell-floating`,
`edit-tree`, `edit-marks`, `write-float-box` or `take-focus`. On all but one of
them a NIL cell is a type error, not a refusal. The exception is worse:
`write-float-box` reads its area and style from `(plan-inputs wm)`, and
`floating-box` and its setter declare the cell ignored (`src/wm/wm.lisp:31-40`),
so a NIL cell completes silently and writes the window's box from the presented
cell's area and style. Eleven sites ask the resolver after this slice — the ten
renamed ones and `group`, which gains the call — and each resolves once. Ten
stop on NIL; the eleventh, `float-focused-p`, answers NIL instead of refusing.
The membership test lives only in the resolver: the stop is one `when` at the
site, not a second test.

| site | on a NIL cell |
|---|---|
| `float-focused-p` (`:36`) | answers NIL — no float focus — and the caller takes its tile path against the presented cell |
| `edit-focused-window` (`:44`) | no edit |
| `focus-in-layer-order` (`:70`) | no focus change |
| `focus-last` (`:125`) | no focus change |
| `swap-last` (`:137`) | no edit |
| `focus-other-layer` (`:195`) | no focus change |
| `toggle-zoom` (`:214`) | no marks change |
| `edit-float-box` (`:431`) | no write |
| `focus` (`:527`) | no focus change |
| `group` (`:559`) | no grouping: no neighbour is read and no container is made |
| `click-focus` (`src/wm/seat.lisp:104`) | no focus change, and no `user-focus` |

`click-focus` already wrote this by hand:

```lisp
(let ((cell (current-cell)))
  (when (and (not (seat-removed-p seat)) (cell-holds-window-p cell window))
    (user-focus seat cell window)))
```

It becomes `(let ((cell (showing-cell window))) (when (and cell (not (seat-removed-p seat))) (user-focus seat cell window)))`, and the hand-written membership test goes: `showing-cell` is that test. The other ten resolve a cell; nine stop when it is NIL, and `float-focused-p` answers NIL to its caller.

`float-focused-p`'s row is the one that does not refuse. A NIL answer means that
no presented cell holds the focus, which it reports as "no float focus", and a
caller that passed no cell then takes its tile path against the presented cell —
the divergence *Two cells in one command* records for `move`, `focus-sibling` and
`move-edge`.
With one context presented the NIL answer cannot arise (DEC-095), and under a
pad the answer belongs to IMP-114. The row says what the caller does rather than
claiming a refusal it does not make.

The three history sites are guarded like the rest. `focus-last` and `swap-last`
would survive a NIL cell by accident — `history-in` (`src/model/focus-history.lisp:27`)
compares cells with `equal`, and no occurrence ever carries a NIL one, so the
read yields `'()`. `focus-other-layer` would not survive at all: it dereferences
`cell-tree` and `cell-floating` at once. A uniform guard costs one `when` and
removes the argument that a site is safe because of an accident elsewhere.

`split` and `carry-item` are no longer here: they ask `presented-cell`, which
never answers NIL, so neither carries a resolver guard. `carry-item` keeps the
membership test it already had, asked of `presented-cell`; it is not a guard and
the rename does not touch it. Its collision is recorded in *The site-by-site
table*.

Nothing refuses out loud. A command that cannot resolve its cell is silent, as
an edit naming an absent window is today (REQ-036).

### The two helpers that take the cell

`focused-neighbour` (`src/commands/commands.lisp:516`) reads `(fresh-plan)`,
whose default cell is the presented one. `focus` and `group` both resolve a cell
and must read *that* cell's plan, so `focused-neighbour` takes the cell as an
argument and passes it to `fresh-plan`. Today the two cells are the same and no
behaviour changes; under a second shown context the neighbour comes from the
cell that shows the focus.

`float-focused-p` (`:36`) resolves the focus's cell itself, so a caller that has
already resolved one walks the cell twice: `edit-focused-window` did, and `group`
through it. It takes an optional cell, used when the caller passes one — after
this slice, `edit-focused-window` alone. Its six other callers — `change-selection`
(`:241`), `focus-sibling` (`:265`), `edit-through-seat-selection` (`:298`),
`move-edge` (`:456`), `move` (`:539`) and `split` (`:554`) — call it with no cell,
and it resolves. The five that read the presented cell themselves do so for the
tree or the history their tile path needs, which is not the cell the float test
asks about, so they do not pass it down. *Two cells in one command* records the
divergence for `move`, `focus-sibling` and `move-edge`.

### Why the resolver is asked, not the plan

A command runs in the mailbox drain, before the pass that draws. The stored plan
predates the command, records no cell, and lags a drain (DEC-032), so it cannot
answer "which cell shows this window". Membership can: `cell-holds-window-p`
reads the cell's tree and floating list as they are now, and a cell holds a
window at most once (invariant 1), so the answer is total within a cell.

DEC-095 already promises that every entry's window is a member of its cell,
tiled or floating, so a window handed out by `focused-window` is a member of the
cell whose history yielded it: for the focused-window sites the NIL answer
cannot arise today. It
arises for a window argument from elsewhere — `edit-float-box`'s `WINDOW` — and
for every site once a second context is shown. The guards above are what make
that case silent instead of fatal.



<!-- doctrine:section sec-05 -->
## Verification

### What is new, and what is only renamed

The suite is the proof that nothing changed: the symbol's occurrences in `t/`
change spelling, and no assertion changes with them. The slice's closure
criterion is that the suite passes with no existing test altered beyond the
rename.

Three kinds of test come with the slice.

### The resolver's two-cell tests

New. `t/context.lisp` already builds two contexts holding one window, so the
fixtures exist.

| test | states |
|---|---|
| `showing-cell` of a tiled window of the presented context | answers the presented cell |
| `showing-cell` of a floating window of the presented context | answers the presented cell — the floating list counts as membership |
| `showing-cell` of a window held only by a context that is **not** presented | answers NIL |
| `showing-cell` of a window held by both, one of them presented | answers the presented cell |
| `showing-cell` of NIL | answers NIL |
| `presented-cell` in every case above | still the current context's cell — the two names are not the same question |

### The two guards that are testable today

A guard is reachable now only where the site takes a window that need not be in
the presented cell: a `WINDOW` argument, or a click. The other nine sites ask
about the focused window, which DEC-095 makes a member of the cell whose history
yielded it, so their NIL branch cannot be exercised while one context is shown.

| test | states |
|---|---|
| `click-focus` on a window another context holds | no focus change, no `user-focus`, history unchanged |
| `edit-float-box` on a window another context holds | no write: the window's own floating box, read through `floating-box` on the presented cell, is `equalp` to the box it had before; the presented cell's tree and floating list come back `eq`; the seat's focus and the cell's hint are unchanged |

The first is not new. `t/seat.lisp` already carries
`a-click-on-a-window-of-another-cell-changes-nothing`, which builds two contexts
and clicks a window of the other one. It becomes the regression anchor for the
refactor: `click-focus` stops testing membership by hand and asks the resolver,
and that test must stay green without being altered. The second is new; its
fixture holds the window only by the unpresented context, and the phase shows
the assertion failing with the guard removed before it lands.

### The census

A pre-closure check, not a test: `current-cell` returns nothing from `src/`, from
`t/`, from `README.md`, from `SPEC-001`, or from the user's config — every
document the file table commits to. That is DEC-244's retirement, checked by
hand and recorded in the phase notes. The six reads that take the presented cell
by default are recorded in *The site-by-site table*, not swept: the check is
about the symbol, and it says nothing about them.

### What no test can catch

With one presented context every name answers the same cell, so a site filed
under the wrong name passes every test in this slice — and so does a read that
takes the presented cell by default where it should not. DEC-247 accepts that:
the table is a record, not a gate. CHR-032 re-audits the classification once a
second context is shown, which is when the difference becomes visible.

### Gates

- **POL-001** — orrery's own code compiles with zero warnings.
- **POL-002** — the default-perturbation run ends green.
- **STD-001** — no test reads the user's config; the config's one occurrence is
  renamed by hand, outside the suite.
- **STD-002** — the tests above state behaviour, not shape: what a command
  does, not which symbol it names.
- **STD-003** — any new fixture goes in `t/fixtures/`, one helper per idea; this
  slice expects none beyond what the suite already has.


<!-- doctrine:section sec-06 -->
## Code and governance impact

### Files the design commits to

No new file. `showing-cell` joins `presented-cell` in `src/wm/context.lisp`.

| path | what changes |
|---|---|
| `src/wm/context.lisp` | `current-cell` → `presented-cell`, body unchanged; `showing-cell` added beside it; both docstrings |
| `src/commands/commands.lisp` | 21 sites: 9 become `showing-cell`, 12 stay on `presented-cell`; ten guards, nine at renamed sites and one new at `group`; `focused-neighbour` and `float-focused-p` take a cell |
| `src/wm/wm.lisp` | 5 renames — the pass's defaults and callers; the `contexts` slot's documentation at `:129`, which asserts the claim this slice withdraws, is rewritten with the rename |
| `src/wm/seat.lisp` | `click-focus` becomes a caller of the resolver; `press-strip` and `send-focus` rename |
| `src/wm/drag.lisp` | 2 renames — the staleness guards |
| `src/packages.lisp` | 2 exports renamed, 2 added for `showing-cell`, and 1 docstring example |
| `README.md` | 2 occurrences of the symbol (`:671`, `:699`), renamed with it |
| `.doctrine/spec/tech/001/spec-001.md` | 2 occurrences of the symbol (`:23`, `:104`), renamed with it through a spec revision (REV-026: `revision new` → `change add --action modify --target REQ-027` → `approve` → `apply`) landed beside the phase, not by it; `doctrine spec edit` edits only a requirement's descent/parent scalars and cannot rewrite prose |
| `.doctrine/requirement/027/requirement-027.toml` | one occurrence of the symbol (`:17`), renamed with it by the same revision |
| `scripts/perturb-defaults.lisp` | PHASE-05/EX-4 (`ISS-034`): every suite runs before the verdict, so POL-002's integration half is collectable |
| `t/` — 24 files | the symbol's occurrences change spelling; `t/context.lisp` and `t/commands.lisp` gain the resolver's two-cell tests and the `edit-float-box` refusal; `t/seat.lisp`'s existing refusal test is left as it is |
| `~/.config/orrery/init.lisp:29` | one occurrence and the docstring wording beside it. The phase that lands the rename makes the change and reports it; the config is the user's, and nothing else in it changes |

The 24 test files, as the selector set records them: `t/arrangement.lisp`,
`t/bindings.lisp`, `t/cell.lisp`, `t/chrome-headless.lisp`, `t/chrome.lisp`,
`t/commands.lisp`, `t/context-headless.lisp`, `t/context.lisp`, `t/control.lisp`,
`t/drag-headless.lisp`, `t/drag-session.lisp`, `t/headless.lisp`,
`t/layer-shell.lisp`, `t/layers.lisp`, `t/modes-headless.lisp`,
`t/pointer-headless.lisp`, `t/properties.lisp`, `t/restart-headless.lisp`,
`t/restore.lisp`, `t/seat.lisp`, `t/zoom-headless.lisp`, `t/zoom.lisp`,
`t/fixtures/pointer.lisp`, `t/fixtures/wm.lisp`.

The symbol's occurrences in docstrings, comments and `README.md` are renamed
with it, because the rename is mechanical. Prose that says "the current cell"
without naming the symbol is updated where the phase meets it, without hunting
the rest down; **CHR-033** sweeps what is left — in `src/`, in `t/` and in prose
outside them — and is where the reclassified sites' docstrings get the reasoning
the table gives.

### Governance applied

- **ADR-002** — the WM thread owns all state. `showing-cell` reads it on that
  thread only, through `presented-cell`'s `check-wm-thread`, and adds no other
  entry point.
- **ADR-003** — pure decisions below, thin appliers above. The resolver is a
  read of stored state; no command gains a decision, and no protocol call moves.
- **ADR-004** — geometry is derived into a published plan. The resolver is
  defined by membership, never by plan geometry.
- **ADR-005** — contexts × outputs; a window may be held by several cells. This
  is why the resolver asks the presented cell's membership and never searches.
- **REQ-036** — an edit naming an absent window returns its input tree, and a
  NIL target is a type error. A NIL *cell* is not a valid edit target, so every
  caller of the resolver carries its own guard.
- **DEC-032** — the stored plan lags a drain and records no cell; the resolver
  never reads it.
- **DEC-095** — focus history is keyed `(cell . window)`, so a command's subject
  window is already a member of the cell whose history yielded it.
- **RFC-003 §2.1, §2.6, §3** — `click-focus` records `(showing-cell . window)`;
  command targets resolve the cell that holds the subject as shown; this slice
  is step 2 of the chain. Its "no behaviour change" is about the classification;
  the one refusal section 1 records is the exception.
- **SPEC-001** — the tech spec's account of the cell API names the symbol twice
  (`:23`, `:104`). Both are renamed with it, on the revision surface rather than
  in the phase: `.doctrine/**` is outside a worker's landing scope, so the path
  stays out of the selector set and the rename lands through a revision (REV-026)
  beside the phase. The spec is otherwise unchanged, because `showing-cell`'s
  contract is DEC-245's and not the spec's.
- **POL-001, POL-002, STD-001, STD-002, STD-003** — as *Verification* states.
- **PRD-003** — the config call is a prototype, not a consumer contract; it is
  renamed with the symbol and nothing more.

### Not decided here

- **IMP-058** (open, tagged next) — the selection naming its container by id.
  The DEC-248 sites ask `presented-cell` because of it; when the selection is
  keyed by container id, the cell holding that container becomes its question.
- **IMP-114** (open) — the shown stack. It supplies what `showing-cell` walks
  when several cells are presented, makes `focused-window` and `switch-window`
  read across the stack, turns the staleness guards into "is this cell still
  shown?", settles `carry-item` under a pad, and owns the pass sites — including
  whether the defaults of `plan-inputs` and `fresh-plan` go.
- **CHR-032** — re-audit the classification once a second context is shown.
- **CHR-033** (new) — sweep the stale prose this slice leaves, as *Files the
  design commits to* says.
- **IMP-093, IMP-004, IMP-122** — untouched, as the scope's non-goals say.

### Assumptions

- The counts are a snapshot of 2026-12-10 and nothing rests on them, as section
  1 says. A later edit that adds or removes a site reopens that row, not the
  design.
- The suite's two-contexts-one-window fixtures still build what the new tests
  need; if one has moved, the fixture is rebuilt under STD-003 rather than the
  tests reaching into `src/`.




