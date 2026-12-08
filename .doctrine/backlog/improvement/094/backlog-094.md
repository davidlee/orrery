# IMP-094: Per-occurrence floating boxes: the box moves from the window to the floating entry

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The user's stated direction, 2026-12-07 (SL-016 design inquiry, after RFC-001):
a floating box is an attribute of the occurrence, not of the window, so a
window can float in different places in different contexts. SL-016 ships one
box per window (QUE-004, DEC-180) and keeps this change small: every read and
write goes through `floating-box (cell window)` and its setf. REV-018 states
the direction in REQ-016.

The change (DEC-180's consequences): add a box to the floating entry, change
the two accessor bodies, and decide what seeds a new occurrence's box.

Open points:

- Seeding: does a window's first float in a cell start from its box in another
  cell, or lift in place (DEC-184)?
- Pinned windows shown in every context (IDE-017): QUE-004's reason for one box
  per window. Decide whether a pinned window is the one case that keeps one
  box.
- Hot-plug graft (IMP-004): two cells that merge can then hold different boxes
  for one window. Needs a rule.
- Floating containers (IMP-093) need a box on the entry in any case; do the
  two together if both are wanted.

## Note, 2026-12-08 (RFC-003 Outcome)

The pinned-window open point changes shape: a pinned window is held by one
pinned context per display (IMP-114), not shown in every context, so it has
one occurrence and one box there.
