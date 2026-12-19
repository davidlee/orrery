# Implementation Plan SL-040: Pointer drags on umbriel's model (RFC-007): the drop model

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eight phases. The pure model comes first and bottom-up (ADR-003), so each layer
is tested before anything consumes it. One phase cuts the WM over from `:swap`
to the carry. Chrome, the chrome pointer and bar holds follow it.

```text
PHASE-01 pure collection helpers (tree.lisp, plan.lisp)
   |
PHASE-02 drag value + dropped (drop.lisp)
   |                 \
PHASE-03 proposal +   PHASE-04 Alt mask + seed      PHASE-07 chrome wl_pointer
   hint box  \        /  (river check of Alt mid-op)   (independent)
              PHASE-05 the carry: cutover, :swap retired      |
                 |                                            |
              PHASE-06 the hint drawn                         |
                         \                                    /
                          PHASE-08 bar holds + integration + perturb
```

## Sequencing & Rationale

- **Pure first (01–03).** The risk is correctness in orrery's model (slice
  scope). `dropped`, `drop-proposal` and `hint-box` carry it, so each gets a
  phase and a full pure test table before any WM code calls it. PHASE-01
  factors the existing callers (`entry-site`, `evaluate-cell`, `replan`,
  `lift-box`) onto the new helpers with no behaviour change. That proves the
  factoring on the existing suite before anything new rests on it.
- **The drag value goes in with `dropped` (02)**, because `drop-proposal` (03)
  reads ITEM and FLOATING-P from the drag. The additions are additive, and
  `:swap` stays live until 05.
- **Alt before the cutover (04).** Retiring `:swap` makes Alt the only way to
  swap, and the existing swap tests move to the Alt form. So Alt must work
  first. PHASE-04 also checks against river that an Alt change mid-op reaches
  the WM with an `op_delta`. The whole of sec-7 rests on that premise. Today's
  float move is already a `:move`, so the check needs nothing from 05. If it
  fails, the phase stops for `/consult`.
- **One cutover (05).** The frame step, the release, liveness and the `:swap`
  retirement are one change. A `:move` that places needs all four, and any
  split leaves a drag that can neither swap nor drop. It is the largest phase.
  Its phase sheet should order the work as: the drag kind, the frame step, the
  release, liveness, then the test migration.
- **Chrome after (06).** Once 05 lands, the old swap outlines are inert because
  no `:swap` drag exists. 06 replaces them with the outlines drawn from the
  stored proposal.
- **The chrome pointer is independent (07).** It touches only session, river
  handlers and seat slots, so it can run in parallel with 02–06 in its own jj
  workspace. Serially it sits where 08 needs it.
- **Bar holds last (08).** They need the carry (05), the hint (06) and the
  press record (07). The slice's closing gates sit here: `just integration` and
  the full `just perturb` (POL-002).

Gates: every phase ends with `just gate` green (POL-001). Phases that change
river-facing behaviour (04, 05, 07, 08) also end with `just integration` green.
Perturb rows land with the parameter they cover (STD-001). The full perturb run
is in 08.

## Notes

- RV-250 F-10 (route demonstrate) is transcribed as PHASE-03/EX-4 and VT-2. That
  is the phase that lands `drop-proposal`'s band branch, with its fixtures in
  `t/fixtures/`.
- The commitment ledger (`commitment-ledger.toml`) maps design commitments to
  these exits.
- Records to revise (design sec-9's table) belong to `/reconcile`, not to a phase.
