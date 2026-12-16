# Layer visibility: a saved flag per tier, its commands and its query

## User Impact

Each of the three tiers above the tiles — the current context's own floats, the
pinned context and the pad — can be hidden and shown without emptying it: its
windows stay where they are (the pad keeps its context, the pin stays pinned),
re-showing needs no re-selection, and the flag survives a restart. Hiding a tier
that holds the keyboard moves the keyboard off it by the drawn-fallback rule.
The commands are bindable to keys; a control-socket query reports the flags.

## Context

IMP-127, widened 2026-12-10 from the current context's own floats alone to all
three tiers. SL-029 built the pinned tier, SL-030 the pad slot and the first
variable flag (`wm-pad-shown-p`), SL-032 persisted the pad slot and its flag
(format 4); those left the own-floats and pinned flags always true. SL-030's
notes name this as the third slice of the chain.

Two accepted decisions shape it:

- **DEC-243** sets the command shape: a query and a setter, with any toggle as
  sugar over them.
- **DEC-281** chose the tier-list lever for the pad: a hidden tier is omitted
  from the shown tier list and its windows are hidden by the plan rule
  (DEC-094); threading visibility into `placement-visible-p` was the rejected
  alternative. IMP-127's sketch predates DEC-281 and asks for a third outcome on
  `placement-visible-p`. Settled: the tier is omitted for own floats and pins too,
  and the presented and pinned cells stay shown (DEC-315).
- **DEC-254**: every visible tier draws its floats; a hidden tier is the absence
  of a tier, not suppression by another.

## Scope & Objectives

1. **A flag per tier, saved**: the current context's own floats, the pinned
   context, the pad (`wm-pad-shown-p` exists). Each context owns the
   flag of its own floats (DEC-317).
2. **Primitives**: a tier vocabulary, a visibility predicate and a setter per
   DEC-243, with the toggle as sugar. Who writes: pin sets the pinned flag; send
   to a pad does not set the pad's; `show-pad` sets the pad's (the existing rule
   stands). `pin` and `unpin` move from the user's config into `src`, unbound and
   tested, completing IMP-155; `pin` shows the pinned layer (DEC-318).
3. **Hiding in the display**: a hidden tier is not drawn, not hit, not in the
   raise order, not a drag target, and draws no selection outline; a window held
   only by a hidden tier is neither owned nor shown, and is not an orphan.
   Focusing it by name shows its tier first, except a pad's, which is refused
   (DEC-322). A drag of one of its windows ends (DEC-321). A tile drag goes on
   when the floats above it are hidden or an ordinary float is focused, and ends
   when a fullscreen or maximised float is drawn over the tiles. REQ-038 keeps the entry
   in the cell's stored plan.
4. **Focus**: a hidden tier holds none. Hiding the tier that holds a seat's
   focus falls back by the drawn rule — within the context, or to its focused
   tile — the class of a pad closing (RSK-001).
5. **Commands and query**: `show-tier`, `hide-tier` and `toggle-show-tier` take
   the tier, over a predicate and its setter. Thin per-tier commands stand in
   until a key can bind a command with its arguments (DEC-320, IMP-019). A
   `tiers` query on the control socket reports the three flags. A command that
   floats a window into the current context composes the move with showing the
   floats, two separate exported primitives (DEC-319). No key bindings in `src/`
   (PRD-003); keys are the user's config.
6. **Persistence**: the own-floats and pinned flags in saved state; the
   restart-state format bumps from 5 to 6, and an older file starts fresh
   (DEC-194). SL-034 takes format 5, so this slice is built after it lands.
7. **Verification**: unit and headless tests over the flag, hiding, focus
   fallback, the query and restore; suites, lint and the default-perturbation
   run (POL-002) green.

## Non-Goals

- The other overlay command setters (`IMP-129`).
- Event-stream reporting of show and hide (`IMP-159`).
- Telling the three float groups apart on screen (`QUE-016`, `IMP-150`).
- Several outputs: no flag is kept per output until `IMP-004`.
- Zoom above the tiers (`IMP-128`).
- Key bindings in `src/`.
- Migrating the live restart-state file in `src` (a chore, CHR-041 precedent).

## Summary

Done when each of the three tiers has a saved, settable, queryable visibility
flag; hiding a tier stops it drawing, owning, focusing or taking pointer action
without emptying it; hiding the focused tier falls back as a pad departure does;
the flags survive a restart under format 6; and the suites, lint and the
default-perturbation run are green.

## Follow-Ups

- Retire the user's config copies of `pin` and `unpin`, only with their agreement.
- Migrate the live restart-state file from format 5 to 6 before the user reloads
  (chore, CHR-041 precedent).
- `IMP-129` retires the remaining overlay command reaches; `IMP-159` reports the
  flags over the event stream.
