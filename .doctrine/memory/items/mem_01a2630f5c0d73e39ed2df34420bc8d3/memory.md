# Border model

Built by ISS-035. Governed by DEC-249 and SPEC-002, "Boxes, borders and gaps".

From outside in, for one tile:

    tile -> half gap + reserved bands -> box -> container lines -> inner border -> client

- **Box:** what a bar and its window share, and what rings frame. `inset-tile`
  gives it, `box-outset` undoes it. `client-in-tile` and `client-box` do the
  same for the client, so they include the inner border and container lines.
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
- `container-frames` draws the outer border for a bar that titles a container,
  not a window, such as the outer rows of nested tabs.
- The **root** container has no border.
- **Container border:** inside the edge of the container's box
  (`container-entry-outline`), under its bars. It moves no tile or bar. A window
  gives up a line on each side its box shares with the container's
  (`lines-within`), kept in `placement-lines`. Lines of nested containers stack.
- **Accordion:** the trait `:child-insets` gives up the gap and reserved rings
  once, at the accordion's edge, so its strips and open child abut in one box.
- **Nested gap:** the children of a nested container are inset by
  `nested-style`, not the plan's style; `item-style` gives the one for an item.
  Their boxes still fill the container's box (`content-tile`). Nothing under a
  bar takes a gap share at its top (`tile-below`).

Traps:

- Anything comparing edges must allow for the overlap (`overlap-allowance`;
  boxes share borders inside a gapped layout too). `plan-neighbour`,
  `bar-drop` and the reserve check each broke, or would have, at gap 0.
- Adding a slot to the `style` or `placement` struct needs an orrery restart. Do not reload
  it in the live session.
- Test with the pixel helpers in `t/chrome.lisp` (`row-colours`,
  `bordered-plan`), and extend the property
  `bordered-clients-lie-clear-of-bars-and-of-each-other`: it found the two
  faults the examples missed.
