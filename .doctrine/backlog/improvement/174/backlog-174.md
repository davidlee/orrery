# IMP-174: A window switch whose previewed window moves into a hidden tier goes on or ends, depending on the command

A window switch is pending and previews a window, and a command moves that
window into another tier, which the command then shows. What happens to the
switch depends on the command and on whether the tier was hidden:

| destination tier | `pin`, `unpin`, `move-window` | `toggle-floating` |
|---|---|---|
| shown | the switch stays on the window | the switch stays on the window |
| hidden | the switch goes on and previews the next window; a commit raises that one | the switch ends; the keyboard goes to the last focused window |

The cause in the hidden case: the move drops a window that no shown cell holds
(`forget-occurrences`) before the second call shows the tier.

The primary seat reaches this only from the control socket or the REPL, as the
switcher's keymap eats other keys. A second seat's preview is reached by the
first seat's key.

Seen in SL-035 (RV-218 F-1). Its design gives no rule for this case: section 3
rules on the tier setter's own write, section 4 on the commands without naming
the preview. The user ruled on 2026-12-16 to leave it as it is. The choice to
make here: end the switch in each case, or keep the preview on the window.
IMP-172 is the neighbouring gap, in stepping; consider the two together.

## Probed 2026-12-24 (SL-054)

The table above is out of date: `toggle-floating` now ends the switch whether the
floats are shown or hidden. `pin` behaves as the table says.
