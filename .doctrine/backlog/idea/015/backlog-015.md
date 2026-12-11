# IDE-015: Scratchpads: named sets of hidden windows toggled over the current context

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-06 from the user's umbriel binds (`apps.toml`): three
user-serviceable pads (main, secondary, tertiary: toggle, send the focused
window, restore it) and per-app pads (signal, spotify, 1password, discord,
fastmail…) whose window rules send a matching app there.

A pad is a set of windows hidden until toggled, then shown floating over the
current context, wherever the user is. Questions: is a pad a context shown as
an overlay (ADR-005's contexts × outputs), or its own kind? Floating geometry
(IMP-053). Assigning apps to pads needs window rules (IMP-033).

## Note, 2026-12-08 (RFC-003 Outcome)

Answer pencilled in to "is a pad a context shown as an overlay, or its own
kind?": a context outside the sequence, shown through its floats only, in the
display's one pad slot. Mechanism: IMP-114.

## Note, 2026-12-11 (scoped)

`SL-030` carries the mechanism (the pad slot and REQ-017's acceptance), with
`SL-029` before it for the seam and the pinned tier. `DEC-252` settles what a pad
*is*: a context in every structural respect — id, name, cell, floating layer,
memberships, saved state — stored outside the workspace sequence rather than
flagged inside it. `DEC-253` settles what focus does when a pad window is
focused and the workspace switches.

Still this item's own, beyond the three slices: the per-app pads whose windows
arrive by rule (`IMP-033`), and a pad holding a group (`IMP-093`).
