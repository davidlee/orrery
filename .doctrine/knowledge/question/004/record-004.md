# QUE-004: Is a floating window's box stored per window or per cell membership?

A floating window has a stored box, in fractions of the usable area, on a
layer above the tree (ADR-004 §7). Where that box is stored is open.

- *Per window*: umbriel's choice (`docs/GLIVER-VS-ARGEN.md` §5.12.1). One
  remembered box everywhere, so a window floats back to the same place in
  every context.
- *Per cell membership*: lets a window float in one context and tile in
  another, with separate boxes, since a membership is already independent
  (ADR-005).

It turns on ADR-005's split of per-window state (title, floating default)
from per-membership state (position, weight), where getting one wrong is a
quiet bug. It affects REQ-016.

## Answer (2026-12-03)

Per window. A floating window has one box, wherever it is shown.

- It simplifies *pinned* windows: windows shown in every context keep one
  place.
- The author does not use floating as a primary layout, so conflicts between
  arrangements are not a driver.

Pinned windows are not yet a requirement in PRD-001; this answer only keeps
them cheap.

## Note (2026-12-07)

The answer stands for v1: SL-016 ships one box per window (DEC-180). The
user's stated direction is one box per occurrence (RFC-001's third thesis),
recorded in REQ-016 by REV-018 and held as IMP-094. The pinned-window reason
above is one of IMP-094's open points.

## Note (2026-12-17)

No longer the answer: IMP-094 gave each occurrence its own box, by the user's ruling. The
window remembers the box of its last float that went, for its next one. The reason about
pinned windows fell away with RFC-003: a pin is one occurrence, in the pinned context, with
one box.
