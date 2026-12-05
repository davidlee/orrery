# Implementation Plan SL-010: Contexts: named task workspaces; a window attaches to several

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Seven phases, each ending green. The design is `design.md`, locked at run
revision 55 after review RV-040. `commitment-ledger.toml` links each design
commitment to the exit criteria that meet it. The plan was written before
SL-009's last phase landed, so it cites files and functions, never lines.

```text
PHASE-01  pure decisions (L1)     mru-raise, tidy-sequence, occurrences,
    |                             switch-drop, render hides outside the plan
PHASE-02  occurrence history      seat readers take a cell; clear_focus;
    |                             commit keeps the full list; reap order
PHASE-03  contexts                context.lisp; the WM's list; tidy;
    |                             switch, name, remove; reap over every cell
PHASE-04  memberships             attach, detach, move; adoption; orphans
    |
PHASE-05  commands and keys       designators, adjacent, last-context
    |
PHASE-06  property suite          context steps; eight invariants
    |
PHASE-07  headless river          switch on a real compositor; REQ-023
                                  share (RV-040 F-5); REQ-022 by hand; POL-002
```

## Sequencing & Rationale

**The order follows the layers (ADR-003) and the dependencies.** Contexts
need a history that can hold more than one cell, or a second cell would
disturb the first one's focus. The history needs the L1 filters. Memberships
need contexts and `remember-window`. The commands need every L2 operation.
The property suite steps through the commands. The timing test needs the
commands and its own harness timestamps (RV-040 F-5's placement constraint).
One choice is taste: PHASE-06 and PHASE-07 touch disjoint files and could
run in parallel; they run in series for the reason below (RV-043 F-8).

**Each phase is inert in production until the next.** After PHASE-01 the
render hide rule exists but hides nothing: with one cell every adopted window
is in the plan. After PHASE-02 the history holds occurrences of one cell; the
only visible change is `clear_focus` when the last window closes. After
PHASE-03 there are contexts but no command reaches a second one with windows.
PHASE-04 makes a second populated context possible from Lisp; PHASE-05 from
the keyboard.

**PHASE-02 is the large mechanical one.** About 45 occurrences in `src/` and
220 call sites in `t/`, across 15 files, gain a cell argument (RV-043 F-4).
The fixtures change first, so most test sites move through one helper. Doing it while there is one cell keeps the
change behaviour-preserving, so the existing suite is its check. It is
deliberately separate from PHASE-03, which changes behaviour.

**`history-raise` and `history-remove` outlive PHASE-01 by one phase.** The
design says they go. PHASE-01 adds the new functions beside them so it ends
green without touching the seat; PHASE-02 moves their callers and deletes
them.

**Tier 2 tests are placed with the function they exercise.** The design
phrases some cases through commands (`attach-window`, `move-window`,
`switch-context`, `last-context`). Those land in PHASE-05, where the commands
exist. Cases phrased over L2 behaviour land with the L2 function. Each design
case is written once.

**The headless tier comes last.** It is the slowest tier and the one most
likely to surface something unplanned (the REQ-023 bound is unmeasured).
Putting it after the property suite means every other tier is green before
it runs, so a failure there is about timing or the compositor, not logic.

## Notes

- RV-040 F-5 (routed `control`) is transcribed onto PHASE-07/EX-4, citing the
  finding inline. Its verify is recorded on RV-040; check the transcription
  matches after `doctrine slice phases`.
- `src/commands/commands.lisp` may carry the user's uncommitted keymap edits.
  PHASE-05/EN-2 asks before touching it.
- Reconcile-time revisions (design § Code impact and governance → Revisions
  at reconcile) are not phases. Coverage of PRD-001's reachability invariant
  by `attach-orphans` is recorded at audit, with property invariant 1 as its
  verifier.
- Load order (RV-043 F-1): `context.lisp` loads after `seat.lisp`, so
  `wm.lisp` must not call a context struct accessor; SBCL would raise an
  inlining-dependency style warning and fail lint. The WM's readers,
  `current-cell` included, live in `context.lisp`. Moving `current-cell`
  there is a realisation variance, recorded in `commitment-ledger.toml`.
- `place-in-context` is exported under the test hooks so SL-007's stepped WM
  and the cell tests keep their symbol windows (RV-043 F-2).
- IMP-025 is fulfilled by PHASE-02/EX-6 and PHASE-03/EX-8 (reap across every
  cell and every seat's history).
