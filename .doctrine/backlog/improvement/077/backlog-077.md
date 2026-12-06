# IMP-077: Move a container, with every window in it, to another context

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). `move-window` and
`move-to-{next,previous}-context` move one window between contexts. There is no
way to send a whole pane — a `share-v` stack, a `master-stack` with its
master and stack — to another context in one action. i3 has this: "focus
parent" then `move container to workspace`.

Not cheap, unlike IMP-076, because the unit of context membership is a
*window*: `window-contexts` and the cell tree hold windows, and a container is
tree structure local to a cell. Four candidate shapes, none of them a local
edit:

- the selection's windows move individually, losing the structure (cheap, and
  probably wrong);
- the subtree is grafted into the destination cell's tree (needs a rule to
  attach to, and container identity across cells — IMP-058, IMP-059);
- the arrangement is copied and the windows re-attached (structure kept, ids
  duplicated);
- contexts grow a notion of a pane (IDE-003).

Depends on IMP-076 for the selection verb, and on the question of whether
container identity is per-cell or per-window-manager (ADR-005, DEC-090).

Related: IMP-074 (move a window to a context named by designator), IMP-025
(closing removes from every cell first), IDE-003.
