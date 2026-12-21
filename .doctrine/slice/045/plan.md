# Implementation Plan SL-045: Move a floating container to another context; send a run to a pad as one

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The primitive first, then its uses, narrow to wide. Each phase ends green and
leaves the user with commands that work.

```text
PHASE-01 whole-float move          PHASE-02 summon and find
(membership.lisp)                  windows in a group
        |                          (pads.lisp, window-place)
        v                                  |
PHASE-03 move and carry                    |
(commands.lisp)                            |
        |                                  |
        v                                  |
PHASE-04 pin, unpin, send-to-pad           |
(tiers.lisp, pads.lisp)                    |
        |                                  |
        +----------------+-----------------+
                         v
        PHASE-05 carry-to-pad, picker, documents,
                 closing evidence, hand check
```

## Sequencing & Rationale

- **The primitive alone.** PHASE-01 writes the move, the partition of held and
  arriving windows, the history order and the departures, and hands the lone
  float over to it. No command changes, so the existing tests, unedited, show
  that the hand-over kept today's behaviour. This phase holds the slice's
  subtle parts, so they are tested where nothing else moves.
- **Summoning before anything puts a group in a pad.** From PHASE-03 on, a group
  can reach a pad by command (`move-to-context` naming one). With PHASE-02
  done, no revision leaves a pad that opens without the keyboard.
- **Moves before sends.** The rule for part of a floating container
  (`check-float-shape`), the whole-float test (`whole-float-of`) and the reveal
  in `move-floating-items` live in `commands.lisp`, which loads before
  `tiers.lisp` and `pads.lisp`. The sends and `unpin` reuse all three.
- **`carry-to-pad` last.** It joins a send, a summon with a target and
  `select-arrived`: one piece from each of PHASE-04, PHASE-02 and PHASE-03. The
  picker needs the command to exist.
- **Parallel candidate.** PHASE-01 and PHASE-02 share no source or test file
  and neither needs the other, so they could run in two jj workspaces. The
  plan's default is serial: PHASE-02 is small.

## What the implementation has to prove

`notes.md` § Further review passes names three things prose settles poorly:

| point | where it is proved |
|---|---|
| the order of history writes when the pad is shown | PHASE-01/EX-5, VT-3 |
| departures settling once per move | PHASE-01/EX-7, VT-5, and the reading in VA-1; again through the detaching commands in PHASE-03/VT-2 and PHASE-04/VT-3 |
| a claim pending during `carry-to-pad` | PHASE-05/EX-2, VT-1 |

## Risks and mitigations

- **The hand-over changes a lone float.** Pins, pads and drags all rest on it.
  PHASE-01/EX-10 allows no edit to an existing test.
- **Another session in the same working copy.** SL-046 is in design and will
  touch commands and exports. Each phase starts by checking for uncommitted
  changes to its files, and commits by explicit path.
- **A check that disagrees with the move.** If `check-sendable` passes what the
  move then refuses, a pad is made for nothing. Both ask `leaving-box` and
  `check-float-shape`; PHASE-04/VT-2 checks each refusal against a new name.
- **The hand check waits on the user.** VH-1 needs the slice's build in the live
  session, and promotion is the user's. PHASE-05 therefore closes last and may
  stay open after its code is finished.
- **Late integration failures.** `pin-window` and `send-to-pad` have river
  tests outside the gate, so PHASE-04 runs `just integration` too, not only
  PHASE-05.

## Kept as it is

- `run-to-context` still names the trailing context for a new name when the
  selection is a tiled root, which then moves nothing. The design changes the
  order of checks only for floating items.
- ISS-061 (tiled-container moves leave held windows minimised) and the governance
  revision owed at reconcile are not phase work.

## Commitment ledger

`commitment-ledger.toml` quotes the design's commitments and maps each to the
exit criteria that satisfy it.
