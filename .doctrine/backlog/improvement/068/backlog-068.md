# IMP-068: Mouse wheel over a tab bar cycles the active tab in its group

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-012 design sufficiency review (user, 2026-12-06).

Wheel over a tab bar steps the active tab in that group, as many tabbed UIs do.

River's WM protocol has no axis bindings (IMP-064), and a plain
`pointer_binding` cannot serve (a wheel is an axis event, not a button;
evidence in IMP-064 and IDE-033), so this cannot be a binding. Possible route,
unverified: tab bars are orrery's own shell surfaces
(src/wm/chrome.lisp), so orrery as their Wayland client could bind wl_seat and
receive wl_pointer axis events on them directly. orrery binds no wl_seat
today. Check whether river gives WM shell surfaces pointer focus before
designing. Shares the bar hit test with IMP-067.
