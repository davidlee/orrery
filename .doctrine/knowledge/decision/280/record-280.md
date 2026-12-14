Decided 2026-12-14 in the ISS-038 discussion. User replies: "agreed in principle" (rename the group sense, not the selection's), then "incumbent is ok, and distinct enough to be sed-friendly. lock it".

What the group member does (evidence, `src/model/tree.lisp` `tree-group` and `group-children`; tech spec-002 § weights):

1. Its slot is where the group goes: its container, at its index. The group child replaces it there.
2. Members already in its container keep their weights, and the group takes their sum.
3. `already-grouped-p` tests its container.
4. It must be one of the members (`tree-group` signals an error otherwise).

Points 2 and 3 follow from point 1. The member is the insertion point named by its occupant, and the occupant becomes a member. *Incumbent* names that: the item currently holding the place the group takes.

| term | meaning |
|---|---|
| incumbent (of a group) | The member whose slot a group is inserted into. The group takes its place in its container; it becomes one of the group's members. |
| anchor (of a seat selection) | The item a seat selection stores (DEC-275), the fixed end of its run (DEC-251). |

A run's anchor becomes the incumbent of the temporary group `edit-run` gathers (`tree-gather`).
