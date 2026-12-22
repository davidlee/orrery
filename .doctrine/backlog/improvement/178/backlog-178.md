# IMP-178: An arrival at an emptied master's place becomes the master

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

Resolved as done. Evidence: `master-stack-beside` now uses `nothing-open-without-p`, which returns true when nothing is left or only a bar remains, and falls through to `(list :after master)` when the master's group vanishes (`src/model/direction.lisp:191-215`) [read]. Test `the-last-open-window-to-leave-the-masters-group-becomes-the-master` covers leaving a vanishing master group (`t/direction.lisp:1496-1497,1532`) [read].

Found in the review of SL-036 PHASE-04. The cause is older than that slice, and needs no minimised window.

In a `master-stack`, when a window leaves the master's group sideways and the group then holds nothing, the group goes too, and the
order of the children decides who is the master. Nobody told the beside handler that its master is about to vanish, so it puts the
window beyond the left column, and a window of that column, which nobody moved, becomes the master.

Example: `(master-stack (:left-max 1) (accordion () x) c d)`, `x` sent `:right`, gives `c x d`: `c` is the master. `x c d` would keep
`x` there, as when the last open window leaves a group whose other members are minimised.

`master-stack-beside` already receives the child that leaves (`:leaving`), and `minimised-without-p` answers the case where the rest of
the group is a bar. The same test could answer true when nothing is left.
