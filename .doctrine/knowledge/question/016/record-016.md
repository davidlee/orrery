# QUE-016: A pad's floats and the current context's own floats shown together: allowed, default, and how is each told apart?

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Today the display shows one cell: its tree below, its floats above. Under
IMP-114 a pad and the pinned context are shown through their floats only, so
three float groups can share one output: the current context's, the pad's and
the pinned context's.

Open:

- May the current context's own floats and a pad's floats be shown at the same
  time? Is that the default, or does showing a pad hide the current context's
  floats?
- `toggle-floating` acts on the context that holds the focused item (IMP-113's
  refinement), so the per-window half is answered. What is not: if both groups
  are shown, what a command that names no window means — "hide this context's
  floats", as opposed to floating the focused one.
- How are the groups told apart on screen? A ring style, a shadow, an offset,
  or nothing (a pad's floats simply sit higher). A pad float that looks exactly
  like a current-context float is a window the user cannot see they have
  mis-sent.
- Is the pinned layer a third group, or a pad that is always open? The user's
  test in IMP-114 — what survives a workspace switch is pinned — says what
  survives, not what is distinguishable while it is shown.

Partly settled (user, 2026-12-10): every overlay layer — own floats, pinned,
pad — is a (context, visible) pair with a bindable visibility toggle
(IMP-127, widened from own floats alone); the pad draws above the pinned layer
(RFC-003 §2.4), so a pad can cover a pin; a pad steals focus when it is shown;
a workspace switch with a pinned window focused keeps focus in the pinned
layer. Still open: whether own floats and a pad's floats are shown together by
default, and how the groups are told apart on screen.

Shapes: IMP-114 (the mechanism), IMP-127 (the visibility command).

## Note, 2026-12-11

The first question is answered: a pad's floats and the current context's own
floats are shown together, and that is the default (`DEC-254`). The rule behind
it is the tier order — every visible tier draws its floats, and a pad that
suppressed another tier's would be the only one that hides.

Still open: how the groups are told apart on screen (a ring style, a shadow, an
offset, or nothing beyond stacking), and what a floating command that names no
window means when two float groups are shown. Both are `SL-030`'s follow-ups.
