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
        +----------------+-----------------+
                         v
        PHASE-03 move and carry (commands.lisp)
                         |
        PHASE-04 the send path, pin, unpin (tiers.lisp)
                         |
        PHASE-05 send-to-pad, carry-to-pad, the picker
                         |
        PHASE-06 documents, closing evidence, hand check
```

## Sequencing & Rationale

- **The primitive alone.** PHASE-01 writes the move, the partition of held and
  arriving windows, the history order and the departures, and hands the lone
  float over to it. No command changes, so the existing tests, unedited, show
  that the hand-over kept today's behaviour. This phase holds the slice's
  subtle parts, so they are tested where nothing else moves.
- **Summoning before anything puts a group in a pad.** From PHASE-03 on, a group
  can reach a pad by command (`move-to-context` naming one). PHASE-03
  therefore waits for PHASE-02, or a pad could open without the keyboard (RV-274
  F-1).
- **Moves before sends.** The rule for part of a floating container
  (`check-float-shape`), the whole-float test (`whole-float-of`) and the reveal
  in `move-floating-items` live in `commands.lisp`, which loads before
  `tiers.lisp` and `pads.lisp`. The sends and `unpin` reuse all three.
- **One send path, then the pads.** PHASE-04 widens the shared path and gives
  it to `pin` and `unpin`. `send-to-pad` runs on it but keeps passing one
  window, so the picker is unaffected.
- **`send-to-pad`, `carry-to-pad` and the picker together.** The picker carries
  to a pad today by `send-to-pad` then `show-pad`. Once a send can be a silent
  no-op, as for a selected root, that pair would show an empty new pad (RV-274
  F-3). PHASE-05 changes all three in one commit. Only there does
  `carry-to-context` name `carry-to-pad` in its refusal; until then it names
  `send-to-pad`, which exists (RV-274 F-2).
- **Parallel candidate.** PHASE-01 and PHASE-02 share no source or test file
  and neither needs the other, so they could run in two jj workspaces. The
  plan's default is serial: PHASE-02 is small.

## What the implementation has to prove

`notes.md` § Further review passes names three things prose settles poorly:

| point | where it is proved |
|---|---|
| the order of history writes when the pad is shown | PHASE-01/EX-5, VT-3 |
| departures settling once per move | PHASE-01/EX-7, VT-5, and the reading in VA-1; again through the detaching commands in PHASE-03/VT-2 and PHASE-05/VT-5 |
| a claim pending during `carry-to-pad` | PHASE-05/EX-2, VT-1 |

## Risks and mitigations

- **The hand-over changes a lone float.** Pins, pads and drags all rest on it.
  PHASE-01/EX-10 allows no edit to an existing test.
- **Another session in the same working copy.** SL-046 is in design and will
  touch commands and exports. Each phase starts by checking for uncommitted
  changes to its files, and commits by explicit path.
- **A departure test that proves nothing.** Ordinary detach cleanup already
  settles the easy cases, so such a test passes with the departure wrapper
  missing. PHASE-01/VT-5 names the states that tell them apart, and VA-1 checks
  them by breaking the wrapper both ways (RV-274 F-4).
- **A check that disagrees with the move.** If `check-sendable` passes what the
  move then refuses, a pad is made for nothing. Both ask `leaving-box` and
  `check-float-shape`; PHASE-05/VT-4 checks each refusal against a new name.
- **The hand check waits on the user.** VH-1 needs the slice's build in the live
  session, and promotion is the user's. PHASE-06 may stay open for it after all
  code is finished.
- **Late integration failures.** `pin-window` and `send-to-pad` have river
  tests outside the gate, so PHASE-04 and PHASE-05 run `just integration` too,
  not only PHASE-06.

## Kept as it is

- `run-to-context` still names the trailing context for a new name when the
  selection is a tiled root, which then moves nothing. The design changes the
  order of checks only for floating items.
- ISS-061 (tiled-container moves leave held windows minimised) and the governance
  revision owed at reconcile are not phase work.

## Commitment ledger

`commitment-ledger.toml` quotes the design's commitments and maps each to the
exit criteria that satisfy it.
