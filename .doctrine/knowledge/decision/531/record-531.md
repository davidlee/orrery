# DEC-531: What outputs do where no other rule says: six defaults

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


1. **Every connected output is held.** A context switch is refused with the message "All outputs
   held". The holds, the focus and the shared context (DEC-525) stay as they are.
   `carry-to-context` is refused too, and moves nothing; `move-to-context` still works.
2. **A window sent to a held output** joins the context that output shows. It leaves the cell it was
   sent from, and its memberships in other cells stay, as with `move-to-context`.
3. **Moved, for DEC-518**, means moved by the user, by a command or a drag. A window that a second
   unplug moves again still returns to the output it first came from.
4. **Orrery's messages**, and panels and launchers that name no output, show on the focused output.
5. **The bar** has one list of contexts for all outputs, as now, and marks the current one.
6. **An output with no windows** can be focused, and new windows open there.
