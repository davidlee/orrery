# ISS-054: Tiling a pin or a pad's window that the context holds minimised loses the pin and leaves it minimised

Found by SL-036's second checkpoint (RV-243 F-7, Codex; reproduced there). It needs a window held twice: open as a pin or in
the shown pad, and minimised in the current context.

With the keyboard on that pin, `toggle-floating` (DEC-278: tile it in the current context and focus it) moves it with
`transfer-window`. The context holds the window already, so the pin is detached and the context's own occurrence keeps its mark.
`take-focus` then refuses a minimised window. Result today: the pin is gone, the window is a bar in the context, and the keyboard is
on another window. `restore-last` brings the window back, but not as a pin.

SL-036's design does not say what should happen: a window that is *moved in* lands open, but this one does not arrive. For the user
to decide:

1. Open it in the context, as the command's promise to focus the tile needs: `restore-item` before the focus.
2. Refuse, and leave pin and mark as they are.
3. Leave it as it is today.

Attaching such a window from an overlay (`attach-window`) leaves both as they were, and loses nothing.

## Resolved (2026-12-18)

The user chose option 1 at SL-036's audit. `move-to-context`, when the destination
already holds the window, opens that occurrence (`restore-item`) as an arrival
opens: so `toggle-floating` and `move-window` alike (RV-246 F-9). Tests:
`tiling-an-overlays-window-opens-its-minimised-occurrence-here` (commands), for a
pad and the pins; `a-window-moved-to-a-context-that-holds-it-minimised-opens-there`
(context).
