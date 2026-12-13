# Implementation Plan SL-029: A pinned context shown over the current context: one composed display plan, drawn through floats only

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design (locked, run revision 145) turns one drawn cell into a stack of
tiers: the current context's tiles, its own floats, and the pinned context's
floats. The plan lands it bottom up: storage, then the pure display and its
drawing, then the zoom across tiers, then what reads the display (focus,
chrome, pointer, commands), then the saved file, then the tests that reach
across all of it. `plan.toml`'s array order is the execution order; ids are
not, since PHASE-10 to PHASE-14 were split out after the plan review.

```text
PHASE-01 zoom by layer (DEC-271, today's cell)     PHASE-02 storage, checks, refusals
   |                                                   |
PHASE-14 a maximised tile persists; zooms per layer    |
                                     \              /
                              PHASE-03 the display: tiers composed and drawn
                                              |
                              PHASE-12 zoom across tiers
                                              |
                              PHASE-05 focus across tiers ----------------+
                                 |            \                           |
                     PHASE-13 the switcher   PHASE-04 chrome and stacking  PHASE-08
                                                  |                       save and
                                             PHASE-06 the pointer           restore
                                                  |
                                             PHASE-07 the command audit
                                                  |
                                             PHASE-10 reaching the pinned tier
                                                  |
                                             PHASE-11 moving pins; pin and unpin
                                                  |
                              PHASE-09 generated runs, headless run, gates
```

## Sequencing & Rationale

- **PHASE-01 and PHASE-14 first.** Both change today's behaviour and need no
  pin, so they land where the diff is easy to read. PHASE-01 carries `DEC-271`
  alone: a maximised tile leaves its context's floats drawn, with today's one
  zoom subject and one zoom per plan. PHASE-14 carries `DEC-272` and `DEC-273`: a
  maximised tile stays maximised while a float has the keyboard, which needs a
  plan to hold a zoom per layer and every reader of a plan's zoom to read them.
  Each phase names the classes of existing test it may rewrite.
- **PHASE-02 before anything reads a second cell.** The pinned context must
  always exist and every membership reader must see it before the display can
  name it. It also builds `make-pinned-wm`, the shared fixture every later
  phase uses (STD-003).
- **PHASE-03 is the pure display plus its drawing.** Splitting the model from
  `arrange` and `render` would leave code with no caller. The zoom across tiers
  is split out into PHASE-12, so PHASE-03 stays one unit: composition, render
  operations, `shown-cells`, `showing-cell`.
- **PHASE-12 before focus and chrome.** Focus filters a covered window out of a
  zoom's subject, and chrome's shadows read each tier's own zoom.
- **PHASE-05 before PHASE-04.** Chrome gives a tier the focus by the window that
  has the keyboard, which is `keyboard-focus` (PHASE-05). Both phases edit
  `src/wm/wm.lisp`, so they are not parallel. PHASE-05 also makes `send-focus`
  tell river the keyboard focus; the design implies it and does not name it.
- **PHASE-13, the switcher, follows focus** as its own unit: it touches
  `src/model/switch.lisp` and the switcher's commit, and nothing else needs it
  before PHASE-09.
- **Focus before pointer.** A click on a pin must focus it in the pinned cell,
  which needs `take-focus` to resolve its own cell, and the strip-press rule
  needs the covered filter. The pointer also follows chrome, since
  `swap-outlines` calls `drag-target`.
- **Pointer before commands.** `write-float-box` changes in PHASE-06 for drags,
  and PHASE-07's key resize of a pin relies on it.
- **Commands in three phases.** PHASE-07 is the audit of which cell each
  command means; PHASE-10 adds the ways to reach a pin; PHASE-11 moves pins and
  adds `pin` and `unpin` to the user's config.
- **PHASE-08 needs only PHASE-05.** It follows the commands in the serial order
  but can run beside PHASE-06 to PHASE-11.
- **PHASE-09 last.** Its generated runs need pin steps, and its invariants span
  every phase.

Parallel candidates, run serially by default: PHASE-01 and PHASE-14 with PHASE-02; PHASE-08
with any of PHASE-13, PHASE-04, PHASE-06, PHASE-07, PHASE-10, PHASE-11.

### Interim states

Each phase ends green, but some ends are not yet the design's picture. None is
reachable by the user before PHASE-11 ships `pin`; through the REPL they are:

- PHASE-01 to PHASE-04: floats above a maximised tile draw without shadows,
  since `shadow-strips` casts none under a zoom in one plan.
- PHASE-02 to PHASE-08: saving is sequence-only, so a pin is lost on restart.
- PHASE-02 to PHASE-10: `focus-window` and `raise-or-run` refuse a window only
  the pinned context holds.
- PHASE-03 to PHASE-12: a window pinned and maximised in the base blanks the base.
- PHASE-03 to PHASE-05: `send-focus` sends the base's focus to river.
- PHASE-03 to PHASE-04: a pin is drawn but not raised above the base's floats,
  and the base's chrome is drawn for a covered window.
- PHASE-03 to PHASE-06: a drag can start on the tile beneath a pin.

## Notes

- The commitment ledger was extracted before the relock and refreshed after it;
  retired rows carry `intent` variances citing `DEC-269`, `DEC-270`, `DEC-271`
  or `RV-123`.
- `RV-122` and `RV-123` have no routed findings: all were repaired in prose.
- `IMP-122` has landed (`DEC-269`), so no entry criterion waits on it.
- Plan review: `RV-124` (commitments) and `RV-125` (sequencing).
- The design was reopened after the plan review (RV-124 F-4) for `DEC-272` and
  `DEC-273` (zoom per layer; a float's zoom and fullscreen follow focus), reviewed
  on `RV-126`, and relocked at run revision 145. It also renamed the composed
  display `wm-tiers` and aligned `focus-other-layer`'s fallbacks with the zoom.
- Names fixed at plan level, recorded as realisation variances:
  `next-tier-window` in `src/model/tree.lisp` is the pure tier choice;
  WM-level tier tests live in `t/tiers.lisp`, pure ones in `t/display.lisp`;
  the shared fixture is `make-pinned-wm`.
- The governance edits of design sec-07 § Governance happen at reconcile, not
  in a phase.
