# IMP-163: Camera placement: centre the focused column, with auto-centre as a policy

RFC-006 priority 3. Today the camera only follows: when the focused tile
leaves the viewport it lands `:margin` pixels inside the crossed edge, then
`camera-within` keeps the strip's ends flush with the viewport edge
(`camera-following`, `camera-within` in `src/model/camera.lisp`; DEC-218
and its amendments). There is no centring: a focused column beside a wide
empty stretch still sits at the edge.

## Proposes

- a camera placement policy: edge-follow (today), centre, and/or auto-centre;
- decide where the policy lives: per-context, style, or a root param.

## Open

- Whether centring may show space beyond the strip's ends; today
  `camera-within` forbids it ("columns that fit never scroll").
- How centring interacts with the scrolling affordance (IMP-161).
- Whether centring is animated (IMP-103; IDE-035).
