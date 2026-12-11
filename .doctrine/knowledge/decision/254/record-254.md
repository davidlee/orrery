QUE-016 asked three things. This answers the first: the current context's own
floats and a pad's floats are shown together, and that is the default.

The rule behind it is the tier order itself (RFC-003 §2.4): every visible tier
draws its floats. A pad that suppressed the current context's floats would be
the only tier that hides another, and it would make the pad a mode rather than a
layer.

Still open in QUE-016: how the groups are told apart on screen (a ring, a
shadow, an offset, or nothing beyond stacking), and what a floating command that
names no window means when two float groups are shown.
