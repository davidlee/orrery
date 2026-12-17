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

## Ruled 2026-12-17 (user): the window remembers its last box

Each floating entry has its own box. When an entry goes, its window remembers
the box it had, and the window's next float anywhere starts from it. Without a
remembered box the window lifts in place, as now (DEC-184).

This answers "Seeding" above. "Pinned windows" needs no exception: a pin is one
occurrence with one box. "Hot-plug graft" stays with `IMP-004`. This item now
comes before `IMP-093`, so that a box never has two homes.

## Sketch (agreed by the user, 2026-12-17)

```
today      window.floating-box  <- every cell reads and writes it
proposed   entry.box            <- read and edited while it floats
           window.floating-box  <- written when the entry goes; read by the next float
```

1. **`child` gains a `box`**, nil for a tile, as `width` is nil outside a strip.
   `child-with` keeps it. A container's entry can hold one too, which is what
   `IMP-093` needs, but `add-floating` still refuses containers here.
2. **`floating-box` reads and writes the entry in the cell it is given.** It
   takes the cell already (DEC-180), so `write-float-box` and the commands above
   it do not change. The window's slot is renamed for what it now is, the
   remembered box.
3. **A float is made with its box.** `float-window` takes the box, and
   `add-floating` takes a child that holds one. Setting the box and then
   floating, two steps in `toggle-floating-in-context` and
   `admit-claimed-window`, become one.
4. **Leaving is the one place that remembers:** `unfloat-window` and
   `cell-remove-windows`, the two ways an entry goes.
5. **`move-to-context` carries the box**, since it moves the entry's child. So a
   pin or a pad keeps the box it was sent with.
6. **Restart state:** a floating entry saves its box beside its weight and
   marks, and the window's facts keep the remembered one. The format version
   goes up. The live arrangement is kept by a one-off conversion that copies
   each window's box to its entries, as SL-036 does for its own change
   (DEC-325).

Tests, by behaviour:

- A window floating in two contexts is moved in one; the other stays put.
- Tiling a float and floating it again returns it to the same box.
- A window's first float in a second context starts from its last box.
- A float keeps its box when moved to a context, pinned, or sent to a pad, and
  when it is unpinned as a float.
- Both boxes of a window floating in two contexts survive a restart.

Canon owed when it lands: `REQ-016`'s fourth criterion, `ADR-005`'s "one
exception, for now" on the box, and notes on `DEC-180` and `QUE-004`.

Start after `SL-036` lands: both change `child`'s users and the restart format.
`CHR-045` holds SL-036's conversion of the live state file, a pattern for this one.

Written by reading the code while SL-036 was at phase 7 of 11, and nothing was
run. Check each function named here against the code as it lands.

## Built, 2026-12-17 (`739f7952`)

Started on the user's word with SL-036 not yet closed: its code had landed on `main`.

As sketched, but for two things:

- **There was a third way an entry goes.** `remove-context` drops a whole cell and calls
  neither `unfloat-window` nor `cell-remove-windows`. So the remembering is in
  `edit-floating`, the only writer of the floating list, and `remove-context` empties the
  cell's floats through it (`cell-remove-floats`). `move-to-context` needed no change.
- **`(setf floating-box)` does nothing for a window that does not float in the cell**, as
  `edit-marks` does. A tile has no box there.

What follows from the ruling: while a window's only float so far is still up, the window
remembers nothing, so its first float in a second context lifts its tile in place.

The format is 8. `CHR-046` has the conversion of the live file, rehearsed, for the first
promotion. `REV-042` has the canon, approved by the user and applied on 2026-12-17. `IMP-180` is what this leaves
to simplify.

| run | result |
|---|---|
| gate | 22601 checks, 0 failed; lint 0 |
| integration | passed, 11.1 s |
| `just perturb` (POL-002) | pass |

The unit suite takes 9.8 s against its 5 s budget, and so does the parent commit's today.
New tests: `t/float-boxes.lisp`.
