# ISS-100: A second seat's move-to-output takes its keyboard along

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-14. It needs two seats and two displays.

With the primary seat on display A and a second seat on B, `move-to-output next` by the second leaves its keyboard on A, where
it should stay on B. `arrival-focused-p`, and the like test in `move-float-to-cell` (src/wm/membership.lisp), ask for the
presented cell of the focused monitor, which is the primary seat's.
