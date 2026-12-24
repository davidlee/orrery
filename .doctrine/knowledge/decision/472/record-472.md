# DEC-472: A fallback keyboard window is recorded in the seat's focus history

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-24 (SL-054 drafting, user ruling "Behind"): the fallback window joins the
history last, behind the windows the seat has focused, not in front of them. So a window
that went out of sight gets the keyboard back when it is shown again, as it does today when
the seat remembers another window: with only the float f remembered, hiding the floats gives
the keyboard to a tile, and showing them gives it back to f (probed). The cost, accepted:
when the older window was minimised, the switcher offers it before the fallback window.
