Amends `DEC-255`, whose ruling stands: the destination that already holds the window stays detach-only, and the function says so.

`DEC-255` borrowed `TREE-MOVE`'s stop shape for the saying, and that is the part this record replaces. `TREE-MOVE` is pure, so its failures have nowhere else to go and `nil` can mean the thing was done. `MOVE-TO-CONTEXT` is effectful and refuses by signalling a `refusal`, as every other operation does, so a stop value here would be a second channel for one category and a misuse of it for another: `:DETACHED` names something that happened, not something that stopped.

The account is therefore an outcome, and it is always answered. The one way a caller can go wrong is treating any true value as an arrival, since `:UNCHANGED` is true and means nothing moved. The docstring says so, and `t/context.lisp` asserts all three outcomes and the nil of a refusal.

Its second half, refusing a tiled window bound for a context that draws only floats, is not this item's: the context it asks about does not exist until `SL-029` builds overlays, and `SL-029` already has the shared check that the other three operations placing a tile use. It lands there as the fourth.