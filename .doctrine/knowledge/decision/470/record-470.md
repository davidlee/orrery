# DEC-470: A swap or resize press on a floating container's bar acts on the float, never on the tile beneath

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-24 (SL-054 inquiry, user ruling "A"): the choice for a swap press stands,
and its reason is corrected. A swap press on a folded strip nested in a float takes the
whole float because a swap press anywhere else in that float, on a window, a title or a tab,
does. It does not match a plain press: a plain drag on a nested strip takes that folded group
alone (`bar-carried-item`; probed), and stays the way to pull the group out. The two agree
only on the bar of a float minimised to it, where both take the whole float.

Amended 2026-12-24 (SL-054 inquiry, user ruling "A"): a resize press on a folded strip in
an open float picks its edges from the float's own outline, at the pointer, and moves the
float's box, never a divider inside it. The pressed window's rect cannot serve: windows in a
folded group have zero height, so at a strip along the bottom the present rule
(`grow-edges`) picks a top edge (probed).
