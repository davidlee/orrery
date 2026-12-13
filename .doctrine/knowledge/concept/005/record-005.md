From the SL-008 design inquiry (user, 2026-12-05). Elaborates IDE-004's 'design selection, swap cursor and insertion hint together'.

A *selection* is a marker on a cell's layout, held outside the tree and naming a window (DEC-023). Every kind has:

- the selection's window (the window it names; "anchor" is a group's anchor in PRD-002);
- a resolver against the current tree (what the selection stands for now);
- a validity check made at read time, never by hooks (DEC-019, DEC-058);
- a policy for a failed check: void (fall back), repair (fall back to a default), or consume (one shot);
- a drawn marker.

Kinds differ by owner, cardinality, what they resolve to and policy:

| axis | transient target (SL-008) | ambient selection (monocle zoom/swap; IDE-002) | insertion hint (DEC-025) |
|---|---|---|---|
| owner | seat | a layout scope: a container's subtree, possibly spanning composed containers (IDE-003: a monocle master plus stack containers) | cell |
| cardinality | 0..1 now; may grow to a set (IDE-007; collect into a container or move to a context, IMP-003) | exactly 1 while its scope exists | 0..1 |
| resolves to | the window or an ancestor container | a window within its scope | a window and a side |
| failed check | void | repair | void |
| consumed by acting | no (SL-008 inq-3) | no | yes |
| drawn | while above the window | always, or while relevant | not yet |

Open: whether a multi-window selection is one selection with n members or n selections (QUE raised in SL-008 inq-11).



Note 2026-12-05 (SL-008 reconcile, RV-041 F-8; user reply "agreed"): the insertion hint's writer-side clear (cell-remove-windows clearing a hint whose target is removed) is redundant under its read-time check (the target must be the focused window); it departs from the shape's no-writer-reset rule. IMP-048 can drop it.



Note 2026-12-14 (SL-031 reconcile, RV-155 F-7; user reply "yes"): the seat selection (the transient target) stores the item it stands for beside its window (DEC-275). Its validity check compares the window with the seat's focus (DEC-069, DEC-083). Its resolver returns the stored item, the window or an ancestor container, while the check holds.
