# IMP-067: Click a tab in a tab bar to activate its window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-012 design sufficiency review (user, 2026-12-06).

Tab bars are orrery's chrome: river shell surfaces orrery creates
(src/wm/chrome.lisp). A click on one arrives as
`river_window_manager_v1.shell_surface_interaction`, which DEC-115 keeps a
no-op, so clicking a tab does not activate its window.

Needs: map the interaction's shell surface to its bar (chrome key, bar-key of
the container id), hit-test the tab under the pointer (the bar's tab rects in
the stored plan, as DEC-128 reads the plan for pointer input), and an edit that
makes that child the container's active child, then focus it via take-focus
(DEC-129). Open: where the pointer was within the bar; the interaction event
carries no coordinates, so the seat's pointer position (DEC-120) supplies it.
