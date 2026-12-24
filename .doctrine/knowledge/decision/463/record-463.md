# DEC-463: Every focus command ends a pending window switch, then moves the focus

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-24 (SL-054 inquiry, user ruling "B"): the command ends the switch
first, then measures from the committed focus, not from the previewed window. With tiles
a b c d, the focus on a and b previewed, `focus-next` goes to b. A command that then finds
no target has still ended the switch. `focus-sibling` already ends first, except while a
float is previewed, where it returns early and leaves the switch up; that exception goes,
and with it the test `a-sibling-step-while-the-switcher-previews-a-float-leaves-the-switch-pending`
changes.

Amended 2026-12-24 (SL-054 inquiry, user ruling "A"): this covers a pending gesture, a
window switch or a reach step, and not selection-mode, whose `:selecting` is a gesture too.
In selection-mode `focus-next`, `focus-previous`, `focus-last`, `focus-other-layer` and
directional focus move the focus and leave the mode up, as they did; the run becomes the
newly focused window. So these commands cannot simply call `end-gesture` or `user-focus`.
A click and `focus-sibling` still leave the mode. The consequence recorded above, that the
default keys reach this only through the control socket or a second seat, holds with this
limit: selection-mode falls through to the root focus keys.
