# Accordion fold animation: focus change folds and unfolds by mask, as a prototype

A prototype run (`PROTOTYPE.md`) in service of IMP-103. The design (`design.md`) and the
plan (`plan.md`) are written by hand: no design run, no phase sheets, no criteria ids.

**Outcome (2026-12-25): accepted by the user, promoted in place.** Audited on RV-309,
reconciled by REV-062.

## User Impact

When another child of an accordion opens, the open one folds up to its strip while the new
one unfolds. Before, the two changed places at once.

## Context

SL-037 made a scrolling strip slide, by drawing a frame plan and waking the WM for each
frame. IMP-103 asks for motion of single windows too. An accordion is the first case, since
river's clip box can hide part of a client without resizing it.

## Scope & Objectives

Ease the edges between an accordion's children when the open child changes, with each
client's clip and its bar drawn from one plan. The accordion's `:duration` and `:easing`
say how (DEC-486).

## Non-Goals

- an accordion with a container as a child: it opens at once
- an accordion that is itself moved or resized: it is drawn in place (DEC-488)
- the motion of any other tile (IMP-103)

## Follow-Ups

- IMP-103: the fold belongs in the plan inputs, not in a special variable.
