# IMP-209: Move a floating container to another context, so a selected run can be sent to a pad as one

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Follow-on from IMP-208 (send picker), split off 2026-12-21 at the user's
request.

## Why

A pad draws floats only (DEC-257), so a run reaches a pad as a floating
container. Floating a selected run as one container works today
(`toggle-selection-floating`). Moving a floating container to another context
does not: `move-items` (`src/commands/commands.lisp`) refuses with "a floating
container cannot change context yet". IMP-093 lists "a floating container in a
pad or on a pin" as left to do.

## Scope

1. Move a floating container, with its box, from one context to another (WM
   membership): lifts the refusal in `move-items` for every context, not only
   pads.
2. Send a tiled run or container to a pad: float it as one container in its
   source, then move it (1).
3. IMP-208's send picker: a pad row sends the selection, not just the focused
   window (a one-line change there).
4. DEC-351's consequence ("a container or a run is still refused a move to
   another context") is superseded or amended; its choice (a one-window send
   from inside a floating container leaves the container) may stand.

Likely slice-sized: membership, boxes, a DEC change.
