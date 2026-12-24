# ISS-041: Focus the focused window, then switch to an empty context in one sequence: orrery sends no clear_focus

Found by Codex in SL-033's checkpoint review (RV-186 F-1, second trace). Inferred
from source, river's side included: not tried in a live session. It predates SL-033.

**The trace.**

1. Window B is focused, and river was sent it. The seat's `sent-focus` is B.
2. One manage sequence runs two mailbox items. The first is `take-focus` on B, for
   example a click on it. `forget-sent-focus` sets `sent-focus` to NIL, so that B
   would be sent again. The second switches to a context with no window.
3. `send-focus` (`src/wm/seat.lisp`) compares the focus it wants, now NIL, with
   `sent-focus`, also NIL. They are equal, so it sends nothing. No later sequence
   sends anything either, until some window is focused.

Committing the switcher (`leave-mode`, `src/wm/mode.lisp`) forgets the sent focus too.

**What river does.** In `manageFinish` (`river/Seat.zig:1116-1152`), with no request
and no layer surface, the branch at lines 1126-1133 leaves the focus as it is. So B, which is
no longer shown, probably still gets what the user types.

**Cause.** NIL in `sent-focus` means two things: "river was asked for no window" and
"send whatever is wanted". `:restored`, set after a restore, does not have this
fault.

**Likely repair.** Give "send again" a value that no focus equals, as `:restored` is. It also
makes `focus_none` with an empty context send a `clear_focus`, which is harmless. SL-033 did not
do it, since its design keeps what river is sent unchanged.

Until then SL-033's `focus` event says B has the keyboard, in the context that holds
it: that is what river was last asked for.

**Seen on river, 2026-12-24 (SL-054).** Before the fix, an integration test that refocuses the window and switches to an
empty context in one sequence showed the hidden window getting the typed text. The inference about river's side holds. Fixed
in SL-054 PHASE-01; the test is `a-refocused-window-loses-the-keyboard-to-an-empty-context` (`t/context-headless.lisp`).
