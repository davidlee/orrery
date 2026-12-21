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
The one addition is that a window leaving a container in a master-stack's side
column stays in that column (DEC-413 detail 5). The sections on join and on
master-stack give that rule, and how W is placed, sized and stacked.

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
keeps `:entry-policy`, now `:last` by default.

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
It is called in three places:

| Edit | Before → after |
|---|---|
| P loses a child to a join (`join-sibling`) | `:left-max 2`, `a b \| m \| c d`; a joins b → `:left-max 1`, `[b a] \| m \| c d` |
| W enters a master-stack | `:left-max 2`, `a b \| m \| c`; w joins → `:left-max 3`, `m a b \| w \| c` |
| W leaves a container of a side column, up or down (`climb-beside`) | `:left-max 1`, `[b a] \| m \| c d`; a leaves down → `:left-max 2`, `b a \| m \| c d` |

`master-stack-refit` needs two repairs for this.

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
| only a right column was shown | 1 if `:left-max` allows it, for the old master alone; else 0 |
| no side column was shown | `:left-max` is left alone |

"Shown" matters. A side column that holds only minimised windows is not shown,
and its bars are drawn in the other one. With `:left-max 2` and
`m | [b] [c] d e`, b and c minimised, everything is drawn on the right although
b and c are dealt left. W entering gives `m | W | [b] [c] d e` with
`:left-max 1`, so the bars stay where they were seen.

The last row keeps a setting that is waiting for more windows: a lone master
with `:left-max :all` keeps it.

One case cannot be kept: if an edit takes the last *open* window out of a side
column, its remaining bars are drawn in the other column, as today.

**Leaving** refits only when W is placed next to the container it left. A window
leaving the *master's* container goes to the top of a side column by
`column-top`, as shipped. The refit runs after an emptied container is dropped,
or that container would be counted.

`:left-max` then follows the number of items on the left now, and is not a
lasting limit.
A step that must keep the only side column on the right stores 0, so a limit
set earlier is lost: with `:left-max 2` and `m | [x y]`, y leaving down gives
`:left-max 0`.

### Evidence

A throwaway prototype of sections 1 and 2 gave every result shown here, and the
rows of DEC-413's table that act on a single window's tree, with embeds and
minimised windows as neighbours. Multi-window selections, refusals and leaving
an embed were not in it.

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
(defun run-column-rule (params))         ; :column-rule in PARAMS, else *COLUMN-RULE*

;; src/model/tree.lisp
(defun beside-rule (container default))  ; CONTAINER's cross-rule, else DEFAULT
```

A trait is better than testing for `run-h`, or for `root-only-p`, in shared code.
The strip states the fact about itself, and a vertical strip could state its own.

The model reads the setting where it makes the container, so no command passes
it in and none can forget to. `*column-rule*` is that slot's only fallback. When
SL-039's table of rule defaults exists, the default moves there and the variable
goes.

**A root-only rule falls back to `share-v`** (DEC-413 detail 3): a strip cannot
stand inside a strip. `run-column-rule` does this, so every caller gets it. It is
silent, because the column is made when a window arrives, long after the
setting was typed.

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
making the default's columns. So params get the form that container rules
already have, a pair of names, under a tag:

```lisp
(:run-h (:column-rule (:rule "ORRERY.MODEL" "TABBED")))
```

`encode-param-entry` writes a symbol that has a home package this way; keywords,
`t` and `nil` stay as they are. `tree-from-saved` turns the tagged form back into
a symbol with the `resolve-rule` it already has. When that finds no such rule,
because the config no longer defines it, the param is dropped with a note and the
strip follows `*column-rule*`. Files saved before this read as they do now.

### The drop hint

While a window is dragged, `hint-box` applies the drop to a copy and draws where
the window lands. If the column rule shows one child at a time, a window dropped
on an edge may land as a hidden tab, and the hint would vanish. A drop on a title
bar already has this case and draws the whole group instead. The same answer
applies whenever the container the window landed in is `stacked-p`.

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
                                        ; today's MOVE-SELECTION, likewise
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
one item, and is settled at the other end. Three cases, from the prototype:

```
 (share-h a b s d)        [a b] join right   → (share-h (share-v s (share-h a b)) d)
 (run-h a b s d)          [a b] join right   → (run-h (share-v s (a 1/2) (b 1/2)) d)
 (master-stack m a b e | c d)
                          [a b] join down    → e and (share-v a b), side by side
```

They keep their arrangement, except from a strip, which cannot be nested: there
they join as separate windows, sharing one window's weight.

Settling needs two changes.

**The refit must survive it.** `release-run` puts back the params that the
container had before the gathering, unless the windows are still directly in it.
After a join they can be one level deeper, in the new stack. In the third case
above that restores `:left-max 3` over the correct 1, and c and d cross to the
left. The params should be put back only when the windows have left that container
altogether, at any depth.

**A column should stay a column.** `settle-run` gives the selection its old
container's rule. Two windows one above the other in a master-stack's column
would become a master-stack of their own, side by side. The model already knows
the answer: `run-rule` gives the rule that keeps a run arranged as it is, here
`share-v`. `settle-run` should ask it. Plain move settles through the same
function, so this also changes a move of several windows out of a master-stack.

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

