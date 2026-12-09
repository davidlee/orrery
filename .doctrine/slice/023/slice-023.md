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
   casts its own, whole and uncut, in the shape D7 to D9 settle.
2. `:shadow ((x y) opacity colour)` replaces `:float-shadow`.
3. Offsets of either sign — **deferred to promotion** (D3). The prototype
   builds non-negative throws only (D8).
4. Hit state unchanged, proven by tests on both sides.

## Non-Goals

- Soft or blurred shadows: a picture is `:fill` and `:text` steps only.
- Per-window shadows (IMP-033's rules), shadows under tab bars, a shadow on a
  zoomed window.

## Summary

A prototype run, in the `shadow-proto` workspace. A tile with a gap casts a
shadow clipped to its own tile and cut by every placed tab bar; the shadow is
thrown by an offset before its layers grow it, and each layer is cut by the
border box (D7–D9). Hit state, the style value and the applier are untouched:
D2 and D3 are deferred to promotion. `just gate` and `just perturb` are green,
and the look was approved by eye in a nested session (notes, "Looking at it").
Reviewed in RV-104, which concluded with 17 findings — 15 verified, F-10
(tolerated), F-17's repaired clause verified — after the verification pass
raised F-11..F-17 and the strip-drop guard was repaired.

**Landed on main 2026-12-09**, rebased off the stale fork `ae50ea90` onto the
live head: `just gate` 11979 checks, 0 failures, 0 lint warnings; `just
perturb` `all: pass`. The exit is **promote in place**: the code stays as it
stands, and what promotion must still do is recorded on IMP-119.

The float's shadow changed with D7–D9, which the scope's non-goals had ruled
out ("Changing what a float's shadow looks like beyond the new style shape").
The change is what the user's look notes asked for, and was approved by eye;
the non-goal is struck rather than kept.

## Follow-Ups

- The style value: how a throw and a thickness are expressed in one value
  (QUE-012), replacing `orrery.model::*shadow-offset*` and the config handle's
  `:offset`.
- An unreserved focus ring hides a tile's shadow (QUE-013).
- ISS-030: the camera property fails on a zero-width recent tile.
