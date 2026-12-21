<!-- doctrine:section sec-1 -->
## What changes: one path, two answers to a neighbour

Two commands act on a window W and a side. **Move** (Super+Shift+arrows) takes
W past whatever is next to it. **Join** (Super+Shift+Alt+arrows, or
Super+Ctrl+arrows) puts W together with it. DEC-413 holds the whole table; in a
row, a column or a strip it comes to this:

```
 (share-h a (share-v b c) d)

 a, move right    (share-h (share-v b c) a d)      takes the column's place
 a, join right    (share-h (share-v b c a) d)      goes in, at the bottom
 b, either, left  (share-h a b c d)                leaves; the column of one goes

 (share-h a b d)

 a, move right    (share-h b a d)                  swaps
 a, join right    (share-h (share-v b a) d)        stacks, W second
```

Today a move that meets an open container enters it (DEC-024), except in an
`accordion`. That exception becomes the rule for move, and entering becomes
join's alone (DEC-400).

### Where the two differ

`tree-move` already does everything the two commands share. It asks the step
handler of W's container; with no answer it climbs to an ancestor that has a
place; with none it wraps the root or says why not. Move and join differ at one
point only: a step that **names a sibling**, S.

This flowchart shows that point among the shared steps:

```mermaid
flowchart TD
  start[W, side] --> step{step handler of<br/>W's container P}
  step -- ":replace: P reordered" --> done[normalise]
  step -- "names a sibling S" --> meet{{meet S}}
  step -- nil --> climb{an ancestor has a<br/>place on that side?}
  meet -- "move" --> pass[W passes S]
  meet -- "join" --> kind{what is S?}
  kind -- "minimised, or an embed" --> pass
  kind -- "open container" --> enter[W enters S]
  kind -- "window, P shows one<br/>child at a time" --> pass
  kind -- "window, otherwise" --> stack[W and S stacked]
  climb -- yes --> beside[W beside the subtree it left]
  climb -- no --> wrap[wrap the root, or a stop]
  pass --> done
  enter --> done
  stack --> done
  beside --> done
  wrap --> done
```

`:replace` is how a master-stack answers two steps of a window in a side column:
the hop to the other column, and a step past a minimised neighbour, wherever in
the column that is. It names no sibling, so it is the same for both commands.
(Where a master-stack shows only one column, a step past a minimised neighbour
names it, and "minimised" in the chart applies.) "P shows one child at a time" is the `stacked-p` trait;
in practice it means `tabbed`, since `overlay` no longer steps at all.

### The functions

All in `src/model/direction.lisp`, pure, and still blind to style (ADR-003):

```lisp
(defun tree-travel (tree window side meet &rest inputs &key (wrap t) &allow-other-keys))
;; today's TREE-MOVE body. Where a step names a sibling it calls
;;   (funcall meet lineage child answer side inputs) -> the new root
;; LINEAGE is (P . above) and ANSWER the step's (:before S), (:after S) or (:swap S).
;; Returns (values tree stop), the stops as today.

(defun tree-move (tree window side &rest inputs))  ; TREE-TRAVEL with PASS-SIBLING
(defun tree-join (tree window side &rest inputs))  ; TREE-TRAVEL with JOIN-SIBLING

(defun pass-sibling (lineage child answer side inputs))
;; CHILD moves among P's children by ANSWER, keeping its weight and width.

(defun join-sibling (lineage child answer side inputs))
;; The diamond "what is S?" above: PASS-SIBLING, or enter, or stack.
```

- `take-step` goes: `pass-sibling` is its move-among-siblings half, and entering
  is half of `join-sibling`. `step-result` goes with it, into `tree-travel`.
- `meet` is a function and not a `:mode` keyword, so the shared path holds no
  test of which command runs. It always answers a new root and cannot decline.
  `tree-travel` and `meet` are internal: neither is exported from `orrery` nor
  an extension point (DEC-223). Config changes movement through a rule's
  handlers and the commands, as today.
- `meet` takes the lineage and not only P. A stack may have to be merged into
  P's parent, which P alone cannot do.
- Handlers do not change their contract: they still never ask whether a sibling
  is a container (REQ-035). `join-sibling` asks, as `take-step` does today.

### Two handlers change

- **`accordion-step` goes**, and `accordion` takes the default step. A step to
  a neighbour now passes it in every rule, so the exception has nothing left to
  say (ISS-060). An accordion ignores weights, so it shows no difference
  between swapping two children and moving one past the other.
- **`overlay` gets a step handler that answers nil on every side** (DEC-401).
  W then climbs, or wraps the root. The default step reads an axis-less rule's
  child order as places, which an overlay does not have.

### What stays

Leaving is as shipped: the climb, the root wrap, and the refusal by a strip.
The one addition is that when a window leaves a container inside a master-stack,
the other windows there keep their columns (DEC-413 detail 5). The next section
gives that rule, and how W is placed, sized and stacked.

Directional focus, `group`, and the bar and hop answers of master-stack do not
change.

<!-- doctrine:section sec-2 -->
## Join in detail: where W lands, and at what size

`join-sibling` puts W into a container in S's child. When S is an open
container, that is S itself. When S is a window, it is a new container made
around S. Everything after that is shared:

```
 S is a container    S             ─┐
                                    ├─ W inserted ─ put in the slot ─ refit P
 S is a window       (rule S)      ─┘
```

### Landing

An existing container places W by its entry handler, as today. The answers
change (DEC-403, DEC-404):

| W enters | Lands |
|---|---|
| along the container's axis, or along a tab bar | at the near end (as today) |
| across the axis | where `*entry-policy*` says: `:last`, the new default, or `:after-recent` |
| `tabbed` from above or below; any rule with no axis | after the most recently focused open child |
| `master-stack`, from any side | first: W is the master |

`:last` means after the last *open* child, so W lands above any minimised
windows at the bottom of a column.

`entry-predecessor` has two callers today, and the policy should govern only
one. So its history half becomes a function of its own:

```lisp
(defun recent-open-child (children history))
;; the open child holding the latest window of HISTORY, else the first open one
```

`master-step` calls it directly, so the master always swaps with the most recent
window of the column it faces. `tabbed-entry` calls it across the bar, and
`default-entry` for a rule with no axis. `entry-predecessor` stays exported and
keeps `:entry-policy`. Both its own default and the variable's become `:last`.

`master-stack-entry` becomes `:first`. `column-top` stays, for
`master-stack-beside`.

In a **new** stack W always goes second, whatever the side and the policy
(DEC-406).

### The rule of a new stack

It runs across the direction of travel: `share-v` for left and right, `share-h`
for up and down. In a strip it is the column rule, which its own section covers.

### Size

- W enters an existing container at weight 1 with no width (DEC-405).
- In a new stack both windows start at weight 1, so half each (DEC-413 detail 1).
- **S's child keeps its own weight and width in P, whether W goes in or the two
  are stacked.** W's old share goes to all of P's children in proportion.

```
 (share-h a b d), a third each        a joins right
   → (share-h (share-v b a) d)        half each
```

`group` differs: it gives the group the sum of both weights, so here d would
keep its third. For join, S's weight alone has two advantages. Joining a window
and joining a column resize their neighbours alike. And no weight builds up in
a master that ignores it, so join does not add to ISS-063.

### The slot

The new or entered container takes the **earlier of W's and S's slots** in P's
child order, and the other slot goes.

In a row, a column or a strip the two slots are adjacent, so this is simply
where S was. In a master-stack the master is the first open child, so whenever
W or S is the master, the result is the master. That gives DEC-407's pair and
DEC-413 detail 4 without `join-sibling` knowing about masters.

### Merging a stack into its parent

A new stack is merged when it would replace P inside a container of its own
rule. That is when all of these hold: W and S are P's only children, P is not
the root, P is `transparent-p` (it collapses around one child), and P's parent
has the stack's rule.

```
 (share-v (a 2) (share-h b c))        b joins right
   → (share-v (a 2) (c 1/2) (b 1/2))  c and b share the row they had
```

`tree-unwrap-spread` does this, so a keeps its height.

Only a new stack is merged. If W enters an existing column whose row then
collapses, a `share-v` can end up inside a `share-v`, as it can today: the user
made that column, and it stays one.

### Master-stack keeps the other windows in place

A master-stack deals its first `:left-max` stack children to the left column, so
an edit that changes their number can push an uninvolved window across. The
existing `rule-refitted` adjusts `:left-max` to prevent that (DEC-413 detail 5).
It is called when any of these happens inside a master-stack:

| Edit | Before → after |
|---|---|
| P loses a child to a join (`join-sibling`) | `:left-max 2`, `a b \| m \| c d`; a joins b → `:left-max 1`, `[b a] \| m \| c d` |
| W enters a master-stack | `:left-max 2`, `a b \| m \| c`; w joins → `:left-max 3`, `m a b \| w \| c` |
| W leaves a container of a side column, up or down (`climb-beside`) | `:left-max 1`, `[b a] \| m \| c d`; a leaves down → `:left-max 2`, `b a \| m \| c d` |
| W leaves the master's container, left or right (`climb-beside`) | `:left-max 1`, `c \| [a b] \| d`; a leaves left → `:left-max 2`, `a c \| b \| d` |

`master-stack-refit` needs three repairs for this.

**It must count embeds.** It finds the left column again by the *windows* its
children hold, and an embed holds none. So a joining b in `a b E | m | c d`,
with E an embed, would send E to the right. It should compare **leaves**, windows
and embeds both (`tree-leaves`). The same fault exists today when a
multi-window selection is gathered next to an embed.

**It must know a newcomer.** When the new master holds nothing that was in the
container before, W has just entered, and the old master has joined the stack.
The old master is then involved and the others are not:

| Before W entered | Left count after |
|---|---|
| a left column was shown | what was dealt left, plus the old master |
| only a right column was shown | 1 if `:left-max` allows it and the old master is first in the stack, so that it goes left alone; else 0 |
| no side column was shown | `:left-max` is left alone |

"Shown" matters. A side column that holds only minimised windows is not shown,
and its bars are drawn in the other one. With `:left-max 2` and
`m | [b] [c] d e`, b and c minimised, everything is drawn on the right although
b and c are dealt left. W entering gives `m | W | [b] [c] d e` with
`:left-max 1`, so the bars stay where they were seen. The old master is not
first when minimised windows stand before it: in `[b] a c`, with a the master, W
entering gives `W | [b] a c` with `:left-max 0`. A count of 1 would deal
only the bar to the left. It would still be drawn on the right, but would open on
the left when restored.

The last row keeps a setting that is waiting for more windows: a lone master
with `:left-max :all` keeps it.

One case cannot be kept: if an edit takes the last *open* window out of a side
column, its remaining bars are drawn in the other column, as today.

**It must know a window leaving the master.** From the master's container W goes
to the top of the column on the side it leaves by, and the other windows stay
where they were shown:

```
 c | [a b] | d , :left-max 1       a leaves left    a c | b | d , :left-max 2
                          today, for comparison     a | b | c d , :left-max 1
                                   a leaves right   c | b | a d , :left-max 1
```

Two things are needed. `master-stack-beside`, which is already told who is
`:leaving`, finds the top of the column from the columns *shown*, and not from
what `:left-max` would allow. The refit is told the side W left by, since it
cannot see it in the result, and sets the left count:

| W left by | Left count after |
|---|---|
| the right | as many as were shown left |
| the left | as many as were shown left, plus W, and any bars that come before W (below) |
| either, and only bars stay behind | W is the master, as shipped; the bars it left count as one more on the left if a left column was shown, else 0 |

If no left column was shown and minimised windows stand before the master, W
leaving left takes them along: the left column is the front of the child order,
and they come before W. Only bars change side then.

When W leaves the master's container empty, W is the master itself, and the left
count shown stays.

The refit runs after an emptied container is dropped, or that container would be
counted. A `refit` handler is called with `:exit` and the side when an item leaves,
so it must accept keys.

**Leaving the master-stack altogether** changes nothing here: its `:left-max`
stays, as when a window in it closes. The windows that remain are dealt again, so
one can change sides: with `:left-max 2` and `a b | m | c`, c leaving right gives
`a | m | b`. The same goes for a multi-window selection.

`:left-max` is changed only when the count shown would otherwise be wrong. It
then holds the number of items on the left now, or `:all` when that is the whole
stack, and an earlier limit is lost. A
limit the stack has not reached stays as it was.
A step that must keep the only side column on the right stores 0, so a limit
set earlier is lost: with `:left-max 2` and `m | [x y]`, y leaving down gives
`:left-max 0`.

### Evidence

Throwaway prototypes of sections 1 and 2 gave every result shown here, and the
rows of DEC-413's table that act on a single window's tree, with embeds and
minimised windows as neighbours. Multi-window selections, refusals and leaving
an embed were not in them. On 9,000 random trees where a window leaves the
master's container, no other open window changed sides.

<!-- doctrine:section sec-3 -->
## The column rule: what a strip makes its columns of

In a scrolling strip, a window put above, below or together with another makes a
column. Today the rule of that column depends only on the side, so it is always
`share-v`. The column rule makes it a choice, held by the strip (DEC-410):

```
 (run-h (:column-rule tabbed) a b)     split a, down     → (run-h (tabbed a n) b)
                                       a joins b         → (run-h (tabbed b a))
 (run-h a b)                           split a, down     → (run-h (share-v a n) b)
```

### Where it is decided

A rule may say what the containers made beside its children are. That is one new
trait, `cross-rule`: the name of a function from the rule's params to a rule, or
nil. Only `run-h` declares it.

```lisp
;; src/model/builtin-rules.lisp
(defvar *column-rule* 'share-v)          ; the default, exported from orrery
(defun run-column-rule (params))         ; PARAMS' :column-rule unless nil, else *COLUMN-RULE*

;; src/model/tree.lisp
(defun beside-rule (container default))  ; CONTAINER's cross-rule, else DEFAULT
```

A trait is better than testing for `run-h`, or for `root-only-p`, in shared code.
The strip states the fact about itself, and a vertical strip could state its own.
Its reader, `rule-traits-cross-rule`, is exported from `orrery` like the others
(DEC-292).

The model reads the setting where it makes the container, so no command passes
it in and none can forget to. `*column-rule*` is that slot's only fallback. When
SL-039's table of rule defaults exists, the default moves there and the variable
goes.

**A root-only rule falls back to `share-v`** (DEC-413 detail 3): a strip cannot
stand inside a strip. `run-column-rule` does this, so every caller gets it. It is
silent, because the column is made when a window arrives, long after the
setting was typed. A param of nil means unset, so it follows the variable. Any
other symbol is trusted to name a rule, as those in `*rules*` are.

### Who asks

| A container is made by | Through | Its rule in a strip |
|---|---|---|
| join, stacking two windows | `join-sibling` | the column rule |
| whatever arrives on a pending `split` up or down: a new window, a paste, items sent from another context | `insert-beside` | the column rule |
| a drop on the top or bottom edge of a window, or on the band of a whole column | `insert-beside` | the column rule |
| a window leaving an embed up or down | `insert-beside` | the column rule |
| `group` | `tree-group` | its own argument, by side as today (DEC-411) |
| a drop on a title or tab bar | `tree-joined` | `tabbed`, as today |
| wrapping the root | `wrap-root` | none: a strip refuses to be wrapped |

There are two call sites. `insert-beside` asks for
`(beside-rule container (side-rule side))`. `join-sibling` asks with the rule
across the direction of travel as its default. Outside a strip both defaults
stand, so nothing changes there.

So the policy is about the place, not the command: whatever puts something above
or below a child of the strip makes a column by the column rule. That child may
be a column already. Dropping w on the top band of `(share-v b c)`, in a strip
whose column rule is `tabbed`, gives `(tabbed w (share-v b c))`.

Only the strip itself is asked. In a column *inside* a strip, splitting right
gives a `share-h`, as today.

### Setting it

- For every strip: `(setf *column-rule* 'tabbed)` in the config.
- For one strip: the root's `:column-rule` param, which wins. It is stored with
  the root, so it survives a change of rule and back, and a restart (below). No
  command sets it yet, as with the strip's other params; it is set from the REPL.

A change affects columns made afterwards. Existing columns keep their rule.

### Saving a rule as a param

The restart state keeps only plain data, and leaves out a param whose value is a
symbol such as `tabbed`, with a note. A strip set to `tabbed` would come back
making the default's columns. So a param may also be a **saved rule**: the two
names a container's rule is saved by, under a tag, in a dotted list.

```lisp
(:run-h (:column-rule (:rule "ORRERY.MODEL" . "TABBED")))
```

The dot is what tells it apart. Plain data allows only proper lists, so no param
that can be saved today has this shape, and a custom param that happens to hold
the list `(:rule "ORRERY.MODEL" "TABBED")` still comes back as that list.

- `encode-param-entry` writes a symbol that has a home package this way.
  Keywords, `t` and `nil` stay as they are. Only a param's whole value is
  treated so, not a symbol inside a list.
- The check of a read file accepts a saved rule as a param's value, beside plain
  data.
- `tree-from-saved` turns it back into a symbol with the `resolve-rule` it
  already has. When that finds no such rule, because the config no longer defines
  it, the param is dropped with a note and the strip follows `*column-rule*`.

This is a new saved shape, so the restart format goes from 11 to 12. Formats 8 to
11 are still read, and as they are now: every body of format 11 is one of
format 12 with no saved rule in its params.

### The drop hint

While a window is dragged, the drop is applied to a copy of the tree, and
`hint-box` answers where the window lands in it. If the column rule shows one child at a time, a window dropped
on an edge may land as a hidden tab, and the hint would vanish. A drop on a title
bar already has this case and draws the whole group instead. The same answer
applies whenever the window has no box of its own there and the container it
landed in is `stacked-p`. A window hidden for another reason, as by a fullscreen
one, still has no hint.

<!-- doctrine:section sec-4 -->
## The commands, the keys and the config

### One command body

`move` already handles everything around the tree edit: a whole float, a whole
embed, a selection inside an embed, a multi-window selection, and refusals. Join
needs the same handling (DEC-408, DEC-409), so the body takes the edit as an
argument:

```lisp
;; src/commands/commands.lisp
(defun travel (side edit))              ; today's MOVE body, with EDIT for TREE-MOVE
(defun move (side) (travel side #'tree-move))
(defun join (side) (travel side #'tree-join))
(define-side-commands join (side) ...)  ; join-left, -right, -up, -down

;; src/model/direction.lisp
(defun travel-selection (selection tree focus history side edit &rest inputs))
                                        ; MOVE-SELECTION renamed, with EDIT for TREE-MOVE
```

| What is selected | Join does |
|---|---|
| a window, or an outlined container | joins as one item |
| several windows | joins as one item, see below |
| a whole float | what move does: its box moves, as it has no neighbours |
| a whole embed | joins its neighbours, as a window would |
| a window inside an embed | joins there; at the embed's edge it is attached beside the embed, and its home keeps it |

A strip refuses a join out of its top or bottom with the message a move gets.

`join` and its four commands are exported beside `move` and its four.

### Several windows at once

A multi-window selection is gathered into one temporary container, travels as
one item, and is settled at the other end. Four cases, from the prototype:

```
 (share-h a b s d)        [a b] join right   → (share-h (share-v s (share-h a b)) d)
 (share-h a b (share-h x y) d)
                          [a b] join right   → (share-h (share-h (share-h a b) x y) d)
 (run-h a b s d)          [a b] join right   → (run-h (share-v s (a 1/2) (b 1/2)) d)
 (master-stack m a b e | c d)
                          [a b] join down    → e and (share-v a b), side by side
```

They stay together as one item and keep their arrangement, except from a strip,
which cannot be nested: there they join as separate windows, sharing one window's
weight.

Settling needs four changes. Plain move settles through the same function, so
the last two reach it too.

**The refit must survive it.** `release-run` puts back the params that the
container had before the gathering, unless the windows are still directly in it.
After a join they can be one level deeper, in the new stack. In the third case
above that restores `:left-max 3` over the correct 1, and c and d cross to the
left. The params should be put back only when the windows have left that container
altogether, at any depth.

**One item stays one item.** Today `settle-run` spreads the selection wherever
its new parent has its old container's rule. That is right when it never left,
and when it left for an outer container of that rule. It is wrong when it
*entered* one, as in the second case above. An entered container was a sibling:
it stood in the old container before the edit. That is the test:

| The selection's parent now | Settled |
|---|---|
| any, and the old rule is root-only (a strip) | spread |
| has the old rule, and was not a sibling | spread, as today |
| has the old rule, and was a sibling | kept as one item |
| has another rule | kept as one item, as today |

The second row covers the old container itself, an ancestor, and a new root.

**A column should stay a column.** A kept selection gets its old container's
rule. Two windows one above the other in a master-stack's column would become a
master-stack of their own, side by side. The model already knows the answer:
`run-rule` gives the rule that keeps a run arranged as it is, here `share-v`.
`settle-run` should ask it.

**A master-stack should keep its params and its sides.** A selection that
includes the master does stay a master-stack, but the temporary container has no
params. Its `:left-max` and `:ratio` are lost, and a window left of the master
crosses to the right. So the kept container takes its old container's params
along with the rule, and is then refitted from the old container
(`rule-refitted`). Every kept selection takes them, whatever its rule: a
`share-v` that came from a master-stack carries `:left-max` and `:ratio` unseen until
its rule changes back.

The refit is needed because a finite `:left-max` always leaves one stack window
on the right. Below, a is the only stack window taken along, so a copied
`:left-max 1` would send it there; the refit makes it `:all`.

A selection's new stack is merged into the container above as a window's is
(section 2), and the selection stays one item there:

```
 (share-v q (share-h a b c))      [a b] join right
   → (share-v q (c 1/2) ((share-h a b) 1/2))
```

`settle-run` does not call `run-container`, which floats a selection in much the
same way, because that clears the windows' widths.

```
 (share-h (master-stack (:left-max 1 :ratio 2/3) m a b) c d)
   [m a] move or join down → (share-v (share-h b c d)
                                      (master-stack (:left-max :all :ratio 2/3) m a))
```

### Keys and defaults

- The root keymap gains `join-left`, `join-right`, `join-up` and `join-down`,
  each on Super+Shift+Alt+arrow and Super+Ctrl+arrow (DEC-412).
- `*entry-policy*` becomes `:last` by default. It now governs join only, as move
  no longer enters anything, and its docstring says so.

### The user's config

`~/.config/orrery/join.lisp` defines its own `join` commands and `*column-rule*`,
and replaces `insert-beside` and several rule traits. The config package uses
`orrery`, so once `orrery` exports the same names, that file would overwrite the
shipped commands. It must go before the new build is started.

- delete `join.lisp`, and its `load` line in `init.lisp`
- delete the four `join-*` rows in `bindings.lisp`, which the defaults replace

This happens at the end of the slice, after the user has agreed to switch.

<!-- doctrine:section sec-5 -->
## Verification and code impact

### Where each thing is tested

Nearly everything here is a pure function of a tree, so nearly every test is a
row in a table: a tree, a window, a side, and the tree expected. The WM tests
only show what no tree function decides. No river test is added, as nothing here
depends on river (STD-005).

| Level | File | Shows |
|---|---|---|
| tree edits | `t/direction.lisp` | DEC-413's table, landing, size, slot, merge, refit, column rule |
| random trees | `t/properties.lisp` | the four invariants below |
| several windows | `t/selection.lisp` | settling |
| column creation | `t/tree.lisp`, `t/drop.lisp`, `t/pending-split.lisp` | `insert-beside`'s callers, the drop hint |
| restart | `t/restart-state.lisp` | rule-valued params |
| commands | `t/commands.lisp`, `t/embeds.lisp` | wiring, embeds, floats, refusals, the seat's history |

Every test that reads `*column-rule*` or `*entry-policy*` binds it, or passes the
input itself (STD-001).

### Key cases

**Move and join, one tree.** Each row of DEC-413's table is checked for both
commands on the same tree, so a row states where they differ. The rows use
rules by trait, not only by name: a row, a column, tabs, an overlay, an
accordion, a master-stack and a strip.

**Master-stack columns.** These assert the columns *shown*, from
`master-stack-columns`. Leaf order would not reveal a window that changed sides.

- an embed in the left column keeps its side when a window joins there
- a window entering as master, once for each row of section 2's newcomer table
- a master-stack showing one side column leaves its minimised windows drawn on
  that side when a window enters
- a window that joins a neighbour and then leaves it, up or down, is back in the
  column it started in, and so are the others
- a joined pair with the master is the master; so is an existing container that
  the master joins
- a window leaving the master's container, by each side, with and without a left
  column shown: it tops that column, and no other open window changes sides
- a window leaving the master-stack altogether leaves `:left-max` as it was

**Several windows.** These trees must carry container ids. `release-run` finds
the old container by id, so on a tree without ids, as `tree-of` builds, the
params test passes even when the code is wrong.

| Selection | Expect |
|---|---|
| in a master-stack's column, joins down | the others keep their columns; the selection is a `share-v` |
| `(share-h a b (share-h x y) d)`, `[a b]` joins right | one item inside the inner row |
| the same, moves right | passes the inner row, `a` and `b` loose |
| leaves for an outer container of its old rule, by either command | spreads there, as today |
| master and one stack window from the left column, `:ratio 2/3`, with `:left-max` 1 and with `:all` | the kept master-stack has the ratio, and the stack window is still on the left |
| from a strip, joins a window or a column | separate windows sharing one weight |
| windows with widths, kept | the widths stay on the windows |

They run through `travel-selection`, not `tree-join` alone, since the settling is
what they test.

**Column rule.** In a strip whose param is `tabbed` while `*column-rule*` is
`share-v`, each caller of `insert-beside` makes a `tabbed`: a split and a new
window, a paste and sent items on a pending split, an edge drop, a drop on the
band of an existing column, and a window leaving an embed. Then the exceptions:

- without the param, or with a param of nil, the variable decides
- a rule made for the test that declares `cross-rule` decides for its own
  children, by a split and by a join: the trait is read, not the name `run-h`
- a root-only column rule gives `share-v`
- `group`, and a split inside a column, ignore the column rule
- a drop that lands as a hidden tab still has a hint

**Restart.**

- a strip whose param differs from `*column-rule*` is saved and restored, then
  makes a column: the param decides
- the saved rule no longer resolves: the param goes, with a note, and the
  variable decides
- an unrelated param holding `(:rule "ORRERY.MODEL" "TABBED")`, a plain list,
  comes back as that list
- a body of format 11 reads as it did

**Stops.** Join gives the same reasons as move for doing nothing. Each is an
expected value in the table, for both commands:

| Stop | Case |
|---|---|
| `(:no-subject)` | the window is not in the tree |
| `(:no-candidate)` | the only window of the tree |
| `(:inadmissible :along-axis …)` | the end of a root row, along it |
| `(:inadmissible :root-only …)` | out of the top of a strip |
| `(:edge)` | the end of the root, with `:wrap nil` |

**Commands.** `join-right` runs a join with the invoking seat's history and
`*entry-policy*`. A strip refuses a join out of its top with the message a move
gets. A window in an embed joins inside its home, and is attached beside the
embed at the edge. A whole embed joins its neighbour. A whole float's box moves.

### Invariants on random trees

1. Move and join keep every leaf, once each, and the result is normalised.
2. **Move never enters.** Every container that did not hold W holds the same
   leaves afterwards.
3. When a window in a master-stack's side column enters or stacks with another
   child of a side column, and both columns show before and after, every other
   open window is still in its column.
4. Where the step handler names no sibling, move and join give the same tree and
   the same stop.

The prototype held these on 20,000 random trees of single-window edits, except
that it has no stops to compare. Only 68 of the trees met the third, so its test
should generate master-stacks on purpose.

In `t/properties.lisp`, the random tree edits and the random selection edits each
gain a join beside the move. The properties that already hold for any sequence of
edits then cover join too.

### Shipped tests that change

Each change traces to a ruling. A test that shows entering is still wanted, so it
becomes a test of join; it is not deleted.

| Today's test | Becomes |
|---|---|
| `t/direction.lisp`: the rows and tests where a move enters a container | join rows; the move rows expect a swap (DEC-400) |
| `t/direction.lisp`: `overlay-moves-by-order-on-every-side` | leaves on every side (DEC-401) |
| `t/direction.lisp`: entering a master-stack, and the tests that entering it and going beside its master agree (`*entry-layouts*`, the kept cap, an arrival in the column it was sent to) | entering makes the newcomer master (DEC-403); the half about going beside the master stays |
| `t/direction.lisp`: `l \| m \| [r1 r2]`, m going right into the column | a join, with the result `l \| [r1 m r2]`: the container takes the master's place (DEC-413 detail 4), and m lands after r1, the recent window, under `:after-recent` |
| `t/direction.lisp`: the master's swap under `:entry-policy :last`, in the handler tests, the worked moves and `*column-moves*` | the swap ignores the policy (DEC-404) |
| `t/direction.lisp`: the steps and entry of a rule with no axis | `overlay` has no step (DEC-401), and a rule with no traits keeps the default one; entry is after the most recent child under either policy (DEC-403) |
| `t/direction.lisp`: calls that give no `:entry-policy` and expect `:after-recent` | they pass it |
| `t/direction.lisp`: `the-last-open-window-to-leave-the-masters-group-…` | the same order of children, with the `:left-max` that keeps the others in place (DEC-413 detail 5) |
| `t/selection.lisp`: runs entering a sibling container | `travel-selection` with `tree-join` |
| `t/selection.lisp`, `t/span-commands.lisp`: a run of a master-stack's column that leaves it | kept as a `share-v`, not a master-stack (DEC-408) |
| `t/commands.lisp`: `move-enters-a-container-…`, history of the invoking seat | the same with `join-right` |
| `t/commands.lisp`: a move between overlays shows the moved window | the window leaves its overlay |
| `t/restart-state.lisp`: the format number, the formats read | 12, and 8 to 12 |
| `t/restart-state.lisp`: `a-param-whose-value-is-a-non-keyword-symbol-is-left-out-and-noted` | the symbol has no home package; one that has is saved as a rule |
| `t/restart-state.lisp`: `what-a-floating-container-cannot-save-is-noted-as-in-the-tiles` | the param holds a symbol inside a list, which is still not saved |
| `t/tree.lisp`: the id, mark, width and minimised rows where a window moves into a container (`enter-container-keeps-each-containers-id` and others) | the same rows with `tree-join` |
| `t/layers.lisp`: the facade's exports | two more names |
| `t/properties.lisp`: `move-generator-includes-steps-enters-and-climbs` | moves must include steps and climbs, joins must include entering |

`move-kind` in that last file calls a window that ends up deeper `:enter`. A root
wrap can do that too. It should ask instead whether the window's new container
was its sibling before.

`move-selection` is renamed, so its callers in the tests become
`travel-selection` with `tree-move`. In `t/span.lisp` nothing else should
change: its expected results stand. It checks that the selection survives a move
and the normalising after it, which no tree table shows. The same two cases, an
anchor that dissolves and one that is rebuilt, are added there for a join.

With the prototype in place of the shipped functions, 45 unit tests fail, and the
rows above explain all of them. The restart, hint and layer rows come on top, as
the prototype does not cover those. A flip that no row explains is a defect in
the change.

### Code impact

| File | Change |
|---|---|
| `src/model/direction.lisp` | `tree-travel`, `pass-sibling`, `join-sibling`, `tree-join`, `recent-open-child`; the refit in `climb-beside`; `travel-selection`, `settle-run`. `take-step`, `step-result` and `accordion-step` go |
| `src/model/tree.lisp` | `beside-rule`, asked by `insert-beside`; `rule-refitted` can pass on the side a window left by; `item-leaves` |
| `src/model/side.lisp` | `across-rule`, the default rule of a join's new stack |
| `src/model/rule.lisp` | the `cross-rule` trait |
| `src/model/builtin-rules.lisp` | `*column-rule*`, `run-column-rule`, the overlay's step, `master-stack-entry`, `master-step`, `master-stack-beside`, `master-stack-refit` |
| `src/model/selection.lisp` | `release-run` restores params only when the run has left its container altogether |
| `src/model/drop.lisp` | `hint-box` answers the group's box when the item lands hidden in a `stacked-p` container |
| `src/model/restart-state.lisp` | the rule-valued param, format 12 |
| `src/commands/commands.lisp` | `travel`, `join` and its four commands, the `*entry-policy*` default |
| `src/commands/keymaps.lisp` | eight bindings |
| `src/wm/drag.lisp`, `t/fixtures/drops.lisp` | one argument fewer to `hint-box` |
| `t/fixtures/rules.lisp` | `shown-layout`, the columns a master-stack shows |
| `src/packages.lisp` | exports: `tree-join`, and `travel-selection` for `move-selection`, from the model; `join`, its four commands, `*column-rule*` and `rule-traits-cross-rule` from `orrery` |
| `scripts/perturb-defaults.lisp` | `*entry-policy*` perturbs to `:after-recent`, as `:last` is now the default; a row for `*column-rule*`, to `tabbed` |
| `docs/keys.md` | the join row, the move row, and the paragraph on entering, which is now about join |
| `docs/layout.md` | the column rule, under scrolling strips |
| `docs/session.md` | the restart format, and those read |

If another slice has taken restart format 12 by then, this one takes the next
number.

### What closes the slice

The full gate and the perturbed run are green (POL-002), with no compiler or lint
warnings (POL-001). The user has tried the shipped commands with `join.lisp`
removed. The records and specs that this changes are revised at reconcile; the
slice notes list them. They are those that say a move enters a container;
SPEC-002 on the rule handlers; SPEC-004, which states the restart format and what
a param may hold; and SPEC-005, which lists the exports.

