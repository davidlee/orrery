Decided in SL-004 design (inq-rule-direction, option A; user assent 2026-12-04).

Directional move asks a container two things: which sibling of child C lies in direction D (neighbour), and whether a new child placed beside C would lie in direction D (room). A rule answers through a direction handler trait, as it answers resize through move-edge.

- A rule that declares an axis needs no handler: the default derives the answer from the axis (share-h, share-v). User note: their answer may instead delegate to the geometric helper below; settle when the handler signature is designed.
- A rule that declares neither axis nor handler gets DEC-018's fallback, next/previous in order (overlay, and any rule defined at the REPL without metadata).
- master-stack writes its own handler and drops its :axis :horizontal declaration (user direction 2026-12-04: it has no single axis, and nothing reads the declaration).

Geometry (call the rule on the children in a nominal rect and compare rects, the test directional focus uses) is not the contract. It stays as (1) a helper a handler may delegate to, and (2) a test oracle: when a handler names S as the neighbour of C in direction D, S's rect lies in direction D of C's rect under the rule's own placement.

Rejected as the contract: deriving every answer by probing the rule's geometry (B). It cannot order overlay's children (tab order is not geometry), its nearest-centre choice is ambiguous for master-stack, and an aspect-dependent rule would need the real rect inside a tree edit.

Verification direction (user, 2026-12-04): this area warrants deliberate test design: a handful of carefully chosen, named fixture cases with helpers, blended with property-based tests. Carried into inq-verification.

The handler's signature, and what a move does at the end of an overlay's order, are settled in inq-directional-move.