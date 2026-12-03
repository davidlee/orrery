# QUE-006: Is a symmetric resize needed beside the edge move?

SL-003 resizes by moving one named edge: weight shifts between the two
children adjoining it (CON-001's first application). The user deferred
(2026-12-04) whether a second operation is also needed: grow or shrink a
window on one axis by moving both of its edges evenly, so that all its
siblings give way.

Decide after using edge moves in a real session. If wanted, it is one more
pure edit beside `tree-move-edge`, and `tree-set-weight` already exists.
