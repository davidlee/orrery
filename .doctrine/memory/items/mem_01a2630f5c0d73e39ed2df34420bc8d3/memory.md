# Border model

Built by ISS-035 as a prototype. SPEC-002 does not describe it yet.

From outside in, for one tile:

    tile -> half gap + reserved bands -> box -> inner border -> client

- **Box:** what a bar and its window share, and what rings frame. `inset-tile`
  gives it, `box-outset` undoes it. `client-in-tile` and `leaf-outset` do the
  same for the client, so they include the inner border.
- **Inner border** is inside the box, **outer border** and rings outside it
  (`outer-bands`). One surface per edge draws all of them
  (`window-ring-strips`).
- **Gap 0:** boxes overlap by the border (`seam-overlap`): each reaches back
  over the one before it, to the left and above. So `leaf-insets` can be
  negative, and `padded-area` gives up the same amount at the group's edge.
  Any reserved ring turns the overlap off.
- **Who wins a shared pixel** is mostly geometry: borders are cut by the bars
  and by the focused box (`ring-strips`). The container border is the
  exception, placed by `raise-operations`.
- An unreserved outer border is cut by every other box (`seam-covers`), so at
  gap 0 it shows only round the group.
- `container-frames` draws the outer border for boxes that belong to a
  container, not a window, such as the outer rows of nested tabs.
- The **root** container has no border.

Traps:

- Anything comparing edges must allow for the overlap. `plan-neighbour`,
  `bar-drop` and the reserve check each broke, or would have, at gap 0.
- Adding a slot to the `style` struct needs an orrery restart. Do not reload
  it in the live session.
- Test with the pixel helpers in `t/chrome.lisp` (`row-colours`,
  `bordered-plan`), and extend the property
  `bordered-clients-lie-clear-of-bars-and-of-each-other`: it found the two
  faults the examples missed.
