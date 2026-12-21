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

`:replace` is how a master-stack answers a hop to its other column, and how it
passes a minimised window at a column's end. It names no sibling, so it is the
same for both commands. "P shows one child at a time" is the `stacked-p` trait;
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
- `meet` is a function and not a `:mode` keyword. The shared path then holds no
  test of which command runs, and a config can pass its own.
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

