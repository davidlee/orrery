# IMP-032: Tab stepping: next-tab and previous-tab commands that step the active child of the nearest tabbed or overlay container

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised in SL-005 design (inq-bar-content, user, 2026-12-04): stepping between
tabs is "a different bindable action than the standard movement direction
handlers", which stay the same for `tabbed` as for `overlay` (DEC-039).

What exists: `focus-next` / `focus-previous` walk every window of the tree
depth first. Among leaf tabs they do move tab to tab, but they descend into a
tab that holds a container and leave the tabbed container at its ends.

Wanted: two commands that change the active child of the nearest `tabbed` or
`overlay` ancestor of the focused window, wrapping, and focus that child's
active descendant. Not in SL-005, which draws chrome and adds no tree or focus
commands.

## Note (2026-12-21, SL-044 reconcile, RV-269 F-2)

DEC-392 supersedes "stay the same for `tabbed` as for `overlay` (DEC-039)".
Super+Shift+arrows now follow tabbed's tab bar. Stepping the active tab is
still a separate action, and these commands are still wanted.
