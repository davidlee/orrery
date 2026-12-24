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
