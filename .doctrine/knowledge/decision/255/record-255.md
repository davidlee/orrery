IMP-122 audited `MOVE-TO-CONTEXT`'s four non-move outcomes and found the fourth
(the destination already holds the window) silent, which is the worst shape for
the outcome it takes: the window leaves the source and arrives nowhere new, so
it can leave the screen.

Detach-only is the *right* outcome for the case that matters most: unpinning a
window the current context already holds should leave the pinned layer, and the
window should stay where it is shown. Refusing it would leave the pin in place
with no other command to clear it. So the ruling is that the behaviour stands
and the account changes: the function reports that it detached rather than
moved.

The stop shape is `tree-move`'s since ISS-029 — nil when it did the thing, else
the stage that stopped it and what it lacked — with the detach case naming
itself, since it did something, just not the thing asked.
