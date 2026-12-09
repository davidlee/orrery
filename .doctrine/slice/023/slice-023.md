# Shadow for every gapped window, not only floats

## Path

Prototype run per `PROTOTYPE.md`, in service of IMP-119: an abbreviated design
(`design.md`) and a step list (`plan.md`) written by hand, no design run, no
phase sheets, no criteria ids. Status moves by hand. Working notes and the
harvest go in `notes.md`. The code is in the jj workspace `shadow-proto`
(`.worktrees/shadow-proto`).

## Context

A float casts a two-strip shadow below it (SL-016 § The shadow, DEC-184); a
tile casts none. IMP-119 asks for a shadow on every window with a gap, for the
style value to become offset / opacity / colour, and for the shadow to stay out
of hit state. No backlog item covered it before IMP-119.

## Scope & Objectives

1. A visible tile with area casts a shadow, clipped to its own tile; a float
   casts its own as it does now.
2. `:shadow ((x y) opacity colour)` replaces `:float-shadow`.
3. Offsets of either sign.
4. Hit state unchanged, proven by tests on both sides.

## Non-Goals

- Soft or blurred shadows: a picture is `:fill` and `:text` steps only.
- Per-window shadows (IMP-033's rules), shadows under tab bars, a shadow on a
  zoomed window.
- Changing what a float's shadow looks like beyond the new style shape.

## Summary

## Follow-Ups
