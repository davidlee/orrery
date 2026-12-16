# IMP-172: A running window switch passes over a window whose tier was hidden after it began

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A window switch freezes its candidates when it begins. When a tier is hidden
during the switch, its windows stay among them. A step onto one previews
nothing: the keyboard goes to the window it would have without the switch, and a
commit there raises nothing. The next step goes on as usual. A pad hidden during
a switch does the same today.

Seen in SL-035 (RV-215 F-7) and reproduced by Codex at that slice's checkpoint
(RV-216). Codex advised fixing it at once. It was left for later because it does
no harm, it is older than SL-035, and the design speaks of the previewed window
only.

Suggested fix: `step-switch` in `src/wm/mode.lisp` passes over a candidate that
has no `showing-cell`, in the direction of the step, for one circuit at most.
With none left, the switch stays where it is, uncommitted. Hiding the previewed
window still ends the switch.
