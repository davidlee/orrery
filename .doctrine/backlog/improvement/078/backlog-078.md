# IMP-078: Urgent focus — blocked on river

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). Every classic WM can jump to a
window that asks for attention: xmonad's `focusUrgent`, i3's
`[urgent=latest] focus`, dwm's urgent tags. orrery has nothing, and cannot
have it yet.

**Blocker (verified 2026-12-06).** `river-window-management-v1` (river 0.6.0-dev,
the version this repository builds against) carries no window-level urgency —
no event, no request. Grepping `river_window_v1` for `urgent` finds nothing.
Urgency exists only in `river-workspace-v1` (enum value 2 on a workspace
output), a protocol orrery does not bind, and it is workspace-granular, which
does not match orrery's context model (a context is not a river workspace —
orrery does not create river workspaces at all).

So this needs either a river protocol addition, or adopting
`river-workspace-v1` and deciding what an "urgent workspace" means for a
tree-of-contexts WM. Neither is navigation work. Parked.

Related: IMP-064 (also blocked on river: no axis bindings for the WM).
