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

Left for after the look, to be promoted or re-sliced:

- saving and restoring it (restart-state format 9, and the live file's conversion)
- `group-*` between two floats (R1)
- dragging a window to swap it, and dragging by the tab bar (R6)
- moving a whole float between contexts, to a pad or to the pin
- the revisions of ADR-004 and ADR-005, which land with the promoted code
- embeds (`IDE-024`)
