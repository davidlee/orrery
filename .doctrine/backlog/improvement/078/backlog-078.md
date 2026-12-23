# IMP-078: Urgent focus — blocked on river

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in the navigation survey (2026-12-06). Every classic WM can jump to a
window that asks for attention: xmonad's `focusUrgent`, i3's
`[urgent=latest] focus`, dwm's urgent tags. orrery has nothing, and cannot
have it yet.

**Blocker (verified 2026-12-06; lifted by SL-052, see Update below).** `river-window-management-v1` (river 0.6.0-dev,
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

## Update 2026-12-24: unblocked by SL-052

SL-052 adds a river fork extension, `river_activation_v1`, that forwards
every xdg-activation request for a window to the WM as
`activation_requested(window, token)`. On Wayland that request is how an app
asks for attention: without input rights it cannot take focus, and
compositors that support urgency (sway, Hyprland) mark the window as
demanding attention instead. A token orrery did not mint (orrery's own are
SL-052's spawn claims) is therefore this item's signal. Not built: X11
`WM_HINTS` urgency through Xwayland, which needs its own forwarding; and a
flag saying whether the token came from a recent seat input (wlroots exposes
`seat` and `serial` on the token), to be added in a later protocol version
if this item's policy needs it.
