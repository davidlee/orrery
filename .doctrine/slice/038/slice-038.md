# Floating containers, as a prototype

A prototype run (`PROTOTYPE.md`) for `IMP-093`. The design (`design.md`) and the plan
(`plan.md`) are written by hand: no design run, no phase sheets, no criteria ids.

## User Impact

A selected container floats as one thing, laid out in its box. The tree commands work
inside it as they do in the tiles.

## Context

What each command does is already ruled: `.doctrine/rfc/003/rfc-003-command-targets.md`,
R1 to R7. Two questions are open, and this run exists to answer them:

1. Does selection work across the boundary between a float's tree and its box?
2. How does a floating container look: borders, bars, shadow, stacking, folding?

## Scope & Objectives

Float and unfloat a container, draw it, stack it, and make the tree commands act in it.
New windows follow the focus into it (R2). One window left becomes a plain float (R7).

## Non-Goals

Delivered beyond the first scope, by the user's rulings: saving and restoring (format 9,
which reads 8 unconverted, DEC-353); a split plain float takes the next window (DEC-349);
a selected run or root floats as one (DEC-350, DEC-347); a resize drag moves inner edges
(DEC-355); a window sent to an overlay leaves its container (DEC-351). Corrected at
reconcile (RV-247 F-4).

Still not goals, owned by `IMP-093`:

- `group-*` between two floats (R1)
- dragging a window to swap it, dragging by the tab bar, and a title-bar press inside a
  container (R6, DEC-352)
- moving a whole float between contexts, to a pad or to the pin
- embeds (`IDE-024`)
