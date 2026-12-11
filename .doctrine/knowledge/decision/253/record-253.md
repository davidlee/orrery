RFC-003 §7.1 recorded two resolutions and chose neither. This settles it.

The conflict is only apparent if "focus" and "the place focus is shown" are one
thing. They are not: DEC-095 stores the window and derives the place at read
time. So a workspace switch changes what is presented; it does not move focus
off a window that is still shown. When the window is in the open pad, that is
the pad's float, and the arrival context's tile for the same window stays hidden
by the fixed tier order.

The rejected resolution needs the derived place to win over elision for one
case, which is both a bigger rule and a worse one: focus would rest on an entry
the composed plan hides, and every consumer that asks "is the focused window
shown" would need the exception repeated.
