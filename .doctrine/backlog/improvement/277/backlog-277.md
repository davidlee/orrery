# IMP-277: focus by direction goes to the display beside the window when displays are stacked

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-14; the user put it in the backlog on 2027-01-01. It needs three displays.

With a tall display on the left and two stacked at its right, `focus-right` from a window at the bottom of the tall one goes to
the display nearest the middle of the edge, or to the one used last when they are equally near. It should go to the display
beside the window. SL-058's design asks only for "the monitor next to one on a given side"; level counts among windows only.

A move by direction picks its display in the same way (`monitor-towards`), and should follow the same rule.

## Sketch (agreed 2027-01-02)

`monitor-towards` takes the rect of what goes, and starts from the middle of its part of the edge crossed: the display
opposite that point, else the nearest, and on the seam of two, the one used last. The middle rather than any overlap, since a
window mostly beside a wide display would else go to a narrower one it only touches. `focus` gives the focused window's rect,
and `move` that of the whole selection.

`focus-output`, `move-to-output` and `carry-to-output` with a side do not use the window.

## Outcome

- Done as sketched. `edge-crossed`, taken out of `crossing`, is the one definition of the edge.
- The `-output` commands now measure from the middle of the edge, not of the display. That can differ only where the displays
  on that side differ in size or distance.
- For `move`, the place in a stack does not count in a layout of shares: the first press takes the window out of its stack and
  makes it as long as the edge, and the second crosses. So the rule shows in a move only where a tile crosses without that, as
  one going up or down from a strip.
