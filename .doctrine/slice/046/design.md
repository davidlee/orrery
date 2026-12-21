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

Two conditions keep the refit from doing harm:

- **Entering** refits only when the master-stack has a left column. With none,
  no window can cross, and a refit would overwrite a setting that is waiting for
  more windows: a lone master with `:left-max :all` would lose it.
- **Leaving** refits only when W is placed next to the container it left. A
  window leaving the *master's* container goes to the top of a side column by
  `column-top`, as shipped. The refit runs after an emptied container is
  dropped, or that container would be counted.

`:left-max` is then the number of windows on the left now, not a lasting limit.
A step that must keep the only side column on the right stores 0, so a limit
set earlier is lost: with `:left-max 2` and `m | [x y]`, y leaving down gives
`:left-max 0`.

### Evidence

A throwaway prototype of sections 1 and 2 gave every result shown here, and the
rows of DEC-413's table that act on a single window's tree. Embeds, multi-window
selections, refusals and the column rule were not in it.

