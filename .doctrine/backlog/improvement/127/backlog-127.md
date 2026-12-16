# IMP-127: Each overlay layer has a bindable visibility toggle

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-10 by the user in the RFC-003 review, and widened the same day:
not the current context's own floating layer alone, but the pinned layer and the
pad layer too. Each overlay layer is a pair — the context whose floats it shows,
and a flag saying whether it is drawn (RFC-003 §2.4). This item makes the flag
settable, saved and queryable.

The title is narrower than the item: it was raised for own floats and widened
after the layer order was settled.

Today the only way to clear a floating layer is to unfloat each window, which
changes membership rather than visibility, and there is no equivalent at all for
the pinned context or for whichever context sits in the pad slot.

## What it needs

- **A flag per layer**, saved: the current context's own floats, the pinned
  context, the pad slot. `IMP-114` carries the flag in the composed plan's
  inputs and writes it always-true; this item makes it settable and persisted.
- Whether the own-floats flag belongs to the context or to the cell is not
  forced: a context has one cell (`DEC-093`) until `IMP-004`.
- `placement-visible-p` gains a third outcome — present but not shown — so one
  answer serves render, hit test, raise order, drags, the selection outline and
  the `:through` mode.
- **Commands, keys and queries.** One parameterised command, or three thin ones
  (`IMP-129` argues for setters). The control socket wants the query as well
  (`IMP-081`, `IMP-083`).
- **Focus.** A hidden layer holds none: hiding the layer that holds focus falls
  back within the context, or to its focused tile — the same rule as a pad
  closing (`RSK-001`'s class).
- **Hiding is not closing.** The pad slot keeps its context, the pinned context
  stays pinned, and re-showing needs no re-selection; `show-pad` sets the flag
  true.
- **Who writes the flag** (user, 2026-12-10): pinning sets it, because a pin
  that is not visible is not a pin; putting a window on a pad does not, because
  a pad is often a stash. The toggles here are for the case where the layer is
  already the one you want, and for putting it away without emptying it.
- `REQ-038`'s completeness and `PRD-001`'s reachability: a window in a hidden
  layer is neither an orphan nor shown. Reuse `IMP-114`'s wording — the argument
  is inherited, not copied.

## Sequencing

After `IMP-114`, which builds the stack whose layers this hides. `QUE-016`'s
defaults (coexistence, how the groups are told apart) shape the keys, not the
mechanism.

## Open

- One toggle for a whole layer, or one per floating group (a floating container
  is a group under `IMP-093`).
- Whether the flag is saved per layer or per (layer, output) once `IMP-004` gives
  a context a cell per output.

## Note, 2026-12-11 (sequenced third)

The user asked for a hotkey each for own floats, pins and the pad. That is this
item, and it is the third slice in the chain: `SL-029` (the seam and the pinned
tier, no flag) then `SL-030` (the pad slot, the flag carried always true) then
this one, which makes the flag settable, persisted and bindable.

`DEC-254` fixes the default it settles on: every visible tier draws its floats
and a pad does not suppress the current context's own. `QUE-016`'s remaining
half — how a pad's floats are told apart on screen — is the companion question
here, since hiding and telling apart are the same surface.

## Outcome (2026-12-16)

Delivered by SL-035; RV-222 has the evidence. What differs from the text above:

- A hidden tier is left out of the display, not marked in the plan, so `placement-visible-p` has no third outcome (DEC-315).
- The flag of own floats and of the pins belongs to the context; the pad's stays with the pad position (DEC-317).
- The commands take the tier. Three that name one tier each stand in until a key can bind arguments (DEC-320, IMP-019).

Still open elsewhere: a flag for each output (IMP-004), telling the groups apart (QUE-016), and events for a show or a hide
(IMP-159).
