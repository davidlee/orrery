SL-036 inq-12. `minimise` acts on what the seat's selection covers, as other commands do: the selected container, each item of a selected run, or else the focused window. The root cannot be minimised, having no slot to hold a bar; that is refused with a message.

`restore-last` restores and focuses the window most recently used among those suppressed by minimisation in the current context, as FOCUS-WINDOW would (DEC-328): a minimised container around it reopens too. Pressed again, it restores the next. It is a way back for windows minimised under overlay, which have no bar. A minimised window with no focus history, such as one whose client asked to start minimised (DEC-336), comes after those that have one, in tree order.

This replaces the single toggle command the scope named: a minimised window never has the focus, so a toggle on the focused window could not restore. No keys are bound in src (PRD-003).

Widened 2026-12-20, agreed with the user (IMP-200): `restore-last` reads every shown layer, not the current context alone. It takes the most recently used among the suppressed windows of the current context, the shown pins and the shown pad, by the seat's whole focus history. Hidden pins and a hidden pad are passed over and stay hidden; the context's hidden floats still count and are shown. The reason is `minimise-tier` (IMP-199), which can minimise every pin with one key and leaves the keyboard in the base, so reading the keyboard's layer alone would not reach them. Accepted cost: a pin minimised on purpose can come up in any context. `detach-minimised` still acts on the current context alone.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

`restore-last` acts on the focused output only: it restores no window on another and takes no keyboard there
(the user's ruling of 2026-12-31). `detach-minimised` still acts on the current context alone, in the focused
output's cell of it (RV-329 F-18).
