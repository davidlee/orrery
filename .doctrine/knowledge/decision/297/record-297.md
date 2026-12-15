# DEC-297: The publish-point snapshot also holds title, app id and the real keyboard focus; the saver skips a change to nothing it saves

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-16 (SL-033 reconcile, RV-199; user agreed): the window in the snapshot's keyboard fact does not come from `keyboard-focus`, as the choice says. It is the window river last gave the primary seat's keyboard (the seat's `keyboard-window`). `keyboard-focus` still gives the context, unless orrery wants another window. SPEC-006 § Which window has the keyboard has the rule.
