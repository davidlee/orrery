# Directional focus over inactive tabs and minimised windows, restoring on release

## User Impact

Super+Alt+arrow moves focus in a direction, as Super+arrow does, but it can also
land on an inactive tab or a minimised window's bar. Landing on an inactive tab
shows that tab active. Landing on a minimised bar shows the window restored. On
release of the modifiers, the candidate is focused, and restored if minimised.
Escape cancels and restores nothing. Super+arrow is unchanged.

The Super+Tab switcher offers minimised windows too, previewed and restored the
same way (DEC-358). While pending, an inactive tab shows as active and a
minimised window shows restored; cancel puts both back (DEC-356, DEC-357).

## Context

Originates from IMP-183, which records the user's rulings of 2026-12-18:

- a candidate's rect is its tab or bar strip, as DEC-250 measures a folded
  container's strip;
- a direction steps through the candidates along a strip's axis before it
  leaves the strip;
- a minimised window restores when the movement ends, not on landing; an
  inactive tab activates on landing.

Default directional focus stays as governed: visible plan entries only (DEC-027),
a folded container's strip as a destination (DEC-250), minimised bars skipped
(DEC-346, DEC-328). IMP-166 holds the wider "restore by focus" question; this
slice answers its directional case.

The deferred restore copies the window switcher (DEC-058, DEC-129, DEC-132):

```
 Super+Alt+arrow ──► enter :release mode ──► pending gesture (candidate)
        │                                        │ preview on strip
        ├─ more arrows: step from the candidate ─┘
        ├─ release Super/Alt ──► commit: restore + focus candidate
        └─ Escape / display change ──► discard, nothing restored
```

Today's pieces:

- `plan-neighbour` (`src/model/neighbour.lisp`) picks a neighbour from
  `plan-item-rects`, plus `folded-container-rects` under `:into-folds`. The
  origin is always a window's item rect or placement.
- `focused-neighbour` (`src/commands/commands.lisp`) is shared by `focus-*` and
  `group-*`; a different pool is a caller keyword (memory
  `mem.pattern.focus.fold-admission-is-per-caller`).
- The switcher: `*switcher-keymap*` with `:exit (:release "Super")`,
  `pending-switch` (`src/model/switch.lisp`), `commit-switch` and
  `pending-candidate` (`src/wm/seat.lisp`), `leave-mode :commit`
  (`src/wm/mode.lisp`), `capture-departures` / `settle-departures`
  (`src/wm/context.lisp`).
- Restoring a minimised window: SL-036 (`src/commands/minimise.lisp`,
  `restore-last`, the bar press).

## Scope & Objectives

Settled in design (DEC-356..364):

1. **Candidate pool** (DEC-359). A caller keyword on `plan-neighbour` admits each
   inactive tab (its own rect, from one function shared with
   `bar-press-regions`), each minimised bar, and a minimised container as one
   strip. A minimised window in an inactive tab is one stop.
2. **Step origin** (DEC-360, DEC-363). While pending, a step is measured from the
   candidate's rect in the current pool; in-strip stepping falls out of geometry.
3. **Pending gestures** (DEC-361). `pending-switch` and a new `pending-step`
   share `gesture-candidate`; a step holds its subject (window, or container by
   id) and cell, and commit restores the subject (DEC-364); the switch-only sites generalise (`seat-pending`,
   `commit-pending`, `drop-from-pending`), no parallel path.
4. **Preview** (DEC-356, DEC-357). The plan reads the candidate as focused
   (REQ-067) and, when minimised, as not minimised (`unsuppressing`). Nothing is
   stored until commit.
5. **Commit and cancel.** Release restores (if minimised) and focuses the
   candidate; every other exit discards it. Mid-gesture changes per DEC-363.
6. **Switcher** (DEC-358). `switch-occurrences` offers minimised windows;
   `minimise-item` no longer drops them from a pending switch.
7. **Commands and binding** (DEC-362). `reach-<direction>`, `*reach-keymap*`
   released on Super or Alt, Super+Alt+arrow shipped; a perturb-defaults row.

## Non-Goals

- Changing Super+arrow, or DEC-346's skip for it.
- Layer-order and sibling movement over minimised windows (IMP-166 keeps them).
- Grouping (`group-*`) with the new candidates.
- Pointer interaction; the bar press already restores.
- Glyphs for minimised state (IMP-118).

## Risks, assumptions, open questions

- **Corrected assumption:** minimised bars are in `placed-bars`, but inactive
  tabs are not; per-tab rects need a derivation (research.md finding 3).
- **Reconcile:** amend DEC-011 / DEC-030 (Super+Alt+arrow), DEC-346 (a second
  directional family lands on minimised bars), SPEC-006 (gesture slot),
  DEC-284 (departures for any pending gesture); narrow IMP-166.
- **Risk:** generalising the switch commit touches DEC-104 / DEC-129 / RV-133
  behaviour; the switcher's tests must stay green unchanged.
- **Risk:** plans are evaluated from the primary seat (IMP-075); a second seat's
  pending gesture must not read another seat's plan.

## Verification intent

- Pure tests over `plan-neighbour`'s new pool, in-strip stepping and strip
  origins (fixtures in `t/neighbour.lisp` style; STD-002, STD-003).
- Pure tests for the gesture's step, commit and discard.
- The switcher suite green and unchanged.
- One river test for release-commits-and-restores, the part a unit test cannot
  show (STD-005, STD-004).
- Default-perturbation run green (POL-002); zero warnings (POL-001).

## Summary

A second directional focus over tabs and minimised bars, previewing during the
movement and restoring on release, built on the switcher's pending-gesture
pattern.

## Follow-Ups

- IMP-166: decide its layer-order and sibling cases in light of this slice.
