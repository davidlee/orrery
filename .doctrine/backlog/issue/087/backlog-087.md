# ISS-087: Directional focus leaves the row for a nearer window above, with a neighbour beside it

Directional focus can pass over the window directly beside the focused one and go
diagonally to a window in another row, because that window's centre is nearer.

## Evidence

Found with the grid prototype (IMP-256), ten windows in a 1200x600 area, `plan-neighbour`
called on the evaluated plan. The top rows have four cells each, the last row two:

```
+-----+-----+-----+-----+
|  a  |  b  |  c  |  d  |
+-----+-----+-----+-----+
|  e  |  f  |  g  |  h  |
+-----+-----+-----+-----+
|     i     |     j     |
+-----------+-----------+
```

| from | side | goes to | expected |
|---|---|---|---|
| j | left | f | i |
| i | right | g | j |

From `j`, the centre of `i` is 600 away and that of `f` about 492 (450 across, 200 up).

## Cause

`step-towards` (`src/model/neighbour.lisp`) takes the strict candidates, those wholly past the
origin's edge, and picks the nearest by centre distance. It gives no preference to one that
overlaps the origin across the direction of travel. This is the algorithm DEC-018 decided, so
the fix amends that decision.

By inference, not checked: any layout with wide cells under narrow ones can show it, and
turned on its side, tall cells beside short ones for up and down.

## Fix (agreed and built 2026-12-28)

Among the strict candidates, prefer those whose extent across the direction overlaps the
origin's; use the others only when none does. `plan-neighbour` and `reach-step` both step
through `step-towards`, so both would change.

Out of scope: left from `i` and right from `j`, where nothing is beside the window, go to the
row above by DEC-018's diagonal fallback.

As built: `beside-p` in `src/model/neighbour.lisp`, read by `step-towards`. Touching at an edge
is not overlap. DEC-018 is amended; REV-069 carries REQ-014 and SPEC-002. Tests:
`plan-neighbour-prefers-what-lies-beside-to-a-nearer-diagonal`, both ways round, and
`plan-neighbour-goes-diagonally-when-nothing-lies-beside` (`t/neighbour.lisp`).
