# ISS-064: Moving a selection that includes the master past a minimised window inside its master-stack sends a right-column window left

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found while checking SL-046 F-9 (RV-272), 2026-12-21. Shipped behaviour, present
before that slice and not changed by it.

`(master-stack (:left-max 3) (:minimised p) q r s)` shows r left of the master q
and s right. Select q, r and s, and move up. The selection steps past p, inside
the same master-stack, and is spread out again there:

    (master-stack (:left-max :all) q r s (:minimised p))

r and s are now both on the left; s should have stayed on the right.

Likely cause (inferred, not traced further): when the gathered selection is
spread, `master-stack-refit` compares against the tree in which the selection was
one item, the master. It sends everything spread out of the master left if there
is a left column, and no longer knows that s was on the right.

A random check in `.doctrine/state/sl-046/kept-master-proto.lisp` counts such
cases as "never left".

## Reproduction (2026-12-28, headless)

It goes wrong both ways, and without the master as well (a run that spans both columns):

```
r p̶ | q | s    q r s, up     ->  r s p̶ | q |        s goes left
r | q | s p̶    q r s, down   ->  | q | p̶ r s        r goes right
```

Over every master-stack of 3 to 5 children, any of them minimised, `:left-max` 0 to 3, `:all` and
`:auto`, every run of two or more and every side (2640 moves): 130 put an open window in the
wrong column when the run passed only bars.

Cause, confirmed: `tree-unwrap-spread` refits against the tree in which the run is one item,
so the run's own columns are lost.

## Fix (agreed and built 2026-12-28)

1. When the run passed only bars, so that the open children stand in the order they had,
   `settle-run` has the spread refitted from the container the run left, not from the
   gathered one.
2. `kept-left-count` counts to the last *open* child kept left, then over the bars after it
   that were left too. A bar that was passed no longer stretches the left column.

Prototyped in memory: all 130 are put right, none of the 2640 gets worse, and the unit suite
shows no new failure. In 4 more moves a bar, not a window, is dealt differently.

Left as it is: 18 moves in which the run passes an open window. The run then lands in one
column, as a gathered run does.

As built, the choice in step 1 is `tree-unwrap-spread`'s (`passed-only-bars-p`), so that
`swap-next` and `swap-previous` of a selection, which spread through `unwrap-run`, are put
right too. Tests: `a-run-that-passes-a-bar-in-its-master-stack-keeps-every-window-in-its-column`
(`t/selection.lisp`) and the property
`a-run-that-passes-only-bars-moves-no-open-window-to-another-column` (`t/properties.lisp`).
