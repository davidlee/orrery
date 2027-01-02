# ISS-105: A restart while a display is not identified can take the keyboard out of a pad until it is

Found while fixing ISS-103, by running. Low priority: it is rare, and the keyboard comes back.

1. DP-2, the display used last, has nothing on it and is away. The keyboard is in the pad on DP-1.
2. An output is announced and not identified. DP-2 returns, then goes again before that output is identified. Nothing is hosted
   until each output is identified (`homeless-monitors`), so DP-2 has no host.
3. orrery restarts.

Without step 3 the keyboard stays in the pad throughout. With it, no window has the keyboard until the output is identified;
`settle-primary-seat` then puts it back in the pad. By reading: with a window in DP-1's base by then, the base would get it.

Cause: whether the pad gets the keyboard back is read from the display `focused-among` picks with none connected. That is DP-2, used last and
without a host, so the pad on DP-1 does not count (`src/wm/restore.lisp`, `:pad-keyboard-p`).

The display property test (`t/display-properties.lisp`) still reports this, as "its file makes another after a restart".
ISS-103's exemption does not cover it: the seat's cell is on the focused monitor here.

To run it: in `t/displacement.lisp`, take `(keyboard-in-a-pad-wm)`, then `(announce wm "DP-3")`, `(plug wm "DP-2")`,
`(unplug wm "DP-2")`. The last one fails.
