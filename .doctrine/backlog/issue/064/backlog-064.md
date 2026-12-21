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
