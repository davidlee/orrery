# DEC-531: What outputs do where no other rule says: six defaults

1. **Every connected output is held.** A context switch is refused with the message "All outputs
   held". The holds, the focus and the shared context (DEC-525) stay as they are.
   `carry-to-context` is refused too, and moves nothing; `move-to-context` still works.
2. **A window sent to a held output** joins the context that output shows. It leaves the cell it was
   sent from, and its memberships in other cells stay, as with `move-to-context`.
3. **Moved, for DEC-518**, means taken by the user out of the group the unplug made: into another
   container, between tiled and floating, to another output or context, or detached. Reordering or
   resizing inside the group is not a move, and nor is what a second unplug does: such a window still
   returns to the output it first came from. (User, 2026-12-31, after first agreeing to "by a command
   or a drag".)
4. **Orrery's messages**, and panels and launchers that name no output, show on the focused output.
5. **The bar** has one list of contexts for all outputs, as now, and marks the current one.
6. **An output with no windows** can be focused, and new windows open there.



## Amended 2026-12-31 (RV-325 F-3 and F-9; user reply "ok sure")

Rule 3 is replaced. **Moved, for DEC-518**, means sent by the user to another output or context, or detached. A window moved within the layout of the output that has it, floated or tiled there, has not moved in this sense, and returns to its old place. Why: orrery then only has to note, for each window, which absent outputs it belongs to, and no command that rearranges a layout has to report what it did. The cost, accepted: a replug undoes a rearrangement the user made within that layout. What a second unplug does is still not a move.