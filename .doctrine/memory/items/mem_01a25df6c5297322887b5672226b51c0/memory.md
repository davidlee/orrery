The tempting reading of `move-float-to-context` (RFC-003) is that `src/` needs a
new function to put a window into another context's floating layer. It does not.

`move-window-to-context` (`src/wm/membership.lisp`) already carries the layer it is
handed: a float arrives as a float, a tile as a tile. What is missing for an
overlay transfer is only the first half — a *tiled* window has to be floating
before it moves, or it arrives as a tile that a floats-only overlay never draws.

`toggle-floating-in-context` already does that half, and already takes
a named context: it floats the window in that context's cell, "lifted in place
from its rule plan when it has no box yet". So the composition is:

```lisp
(defcommand pin ()
  (let ((window (focused-window))
        (cell (presented-cell)))
    (unless (floating-entry (cell-floating cell) window)
      (toggle-floating-in-context *wm* (current-seat) window (current-context)))
    (move-window-to-context *wm* (current-seat) window (pinned-context *wm*) cell)))
```

Because the box is lifted from the tiled geometry, the window does not jump on
the way out; it just stops being tiled.

Consequences:

- The transfer is policy, so it lives in `~/.config/orrery/init.lisp` (PRD-003).
  `IMP-114` ships the state (pinned context, pad slot, non-sequence flag) and
  the resolvers a config command needs — no key bindings, no transfer command.
- `IMP-122`'s floats-only refusal at the *data boundary* still matters: a
  command that forgets to float should fail loudly rather than hide a window.
  Refusal is the floor; the composition is policy.
- Does not apply to `toggle-floating` inside an open overlay, which is a
  different question (RFC-003 §2.2: eject to the current context, or refuse —
  try both in the config).