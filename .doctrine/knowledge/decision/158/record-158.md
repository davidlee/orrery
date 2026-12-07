Decided in SL-014 design (inq-1; user assent 2026-12-06). Refines DEC-073 for movement: DEC-073's level-0 rule (a selected window stands for its container) is right for set-rule and cycle-rule but would make move-left with no selection move the whole pane. Movement therefore reads outlined-container, which is nil at level 0.



## Note (2026-12-08, SL-018 reconcile, RV-086 F-4; user reply "agreed")

SL-018 extends the same resolver to the adjacent-context move and carry commands (DEC-212); the root still moves nothing. For the selection after the item leaves the cell, see DEC-214.
