# DEC-284: A pad that stops being drawn is a departure under DEC-263: seats pointed at it return to the base

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amended 2026-12-14 (user agreed, after Codex review relayed by the user): the pad-specific reset became one pointer rule and one preview rule run after every pad operation, by ownership in committed history rather than by what is drawn.

Note 2026-12-16 (SL-035 reconcile, RV-222 F-1): the two rules now run on every visibility write, whether it shows or hides the current context's floats, the pins or the pad, and not on pad operations alone. The bodies are unchanged; the names lost "pad": `with-departures`, `capture-departures`, `settle-departures`, `departed-cell-p`.


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-361, DEC-363): the preview rule discards any pending gesture, a switch or a reach step, whose candidate occurrence or its resolved cell changed or went. A step resolves only while its cell is shown and owns the window, so hiding that cell ends a previewing step. A step that does not resolve previews nothing, is not captured, and stays pending across the write; a switch is captured even unresolved, so a write ends it, as before.



Amended 2026-12-24 (SL-054 reconcile, RV-306 F-8; user agreed; DEC-363): the two rules also run on a move into or out of the pins, not on pad operations and visibility writes alone (`with-overlay-departures`).
