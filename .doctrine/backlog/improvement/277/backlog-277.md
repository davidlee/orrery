# IMP-277: focus by direction goes to the display beside the window when displays are stacked

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by SL-058 PHASE-14; the user put it in the backlog on 2027-01-01. It needs three displays.

With a tall display on the left and two stacked at its right, `focus-right` from a window at the bottom of the tall one goes to
the display nearest the middle of the edge, or to the one used last when they are equally near. It should go to the display
beside the window. SL-058's design asks only for "the monitor next to one on a given side"; level counts among windows only.

A move by direction picks its display in the same way (`monitor-towards`), and should follow the same rule.
