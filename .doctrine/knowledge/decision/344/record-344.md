SL-036 inq-11. Extends DEC-333 from floats to tiles; DEC-333's float gestures, drags included, stand. A double-click on a window's own title bar minimises it, whether the window is a tile, an accordion's open child or a float. One click on a minimised window's bar restores and focuses it. Tabs of a shared tab bar and the bars of containers do not respond to double-click.

Restoring a tile moves the layout, so the second press of a habitual double-click lands on whatever is then under the pointer. After a click has restored a window, orrery ignores further presses on bars within the double-click interval, so that press neither restores nor minimises a neighbour. Orrery cannot withhold a press from a client's own surface, so it can reach an application; this is accepted.
## Note, 2026-12-18 (SL-036 reconcile, RV-246 F-6)

The user ruled at audit (2026-12-18) that the interval is a variable, `orrery:*double-click-interval*`, in milliseconds, 300 by default, and not a constant of 220. It sets both the double-click and the time presses are ignored after a restore.


## Note, 2026-12-23 (IMP-224)

The clause "Tabs of a shared tab bar and the bars of containers do not
respond to double-click" is replaced by DEC-433, by the user's ruling: a
container's own title bar and each tab take double-click and click-to-restore
as a window's title bar does. Folded strips are unchanged.
