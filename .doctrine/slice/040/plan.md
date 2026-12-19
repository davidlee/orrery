# Implementation Plan SL-040: Pointer drags on umbriel's model (RFC-007): the drop model

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eight phases, run in the order `plan.toml` lists them: 01, 02, 03, 04, 06, 05,
07, 08. The array order is the execution order, and ids never renumber, so
PHASE-06 runs before PHASE-05. The pure model comes first and bottom-up
(ADR-003), so each layer is tested before anything consumes it. One phase cuts
the WM over from `:swap` to the carry and wires the hint in the same change.
The chrome pointer and bar holds follow it.

```text
PHASE-01 pure collection helpers; shown-plan's argument contract
   |
PHASE-02 proposal + drag value (drag.lisp); dropped (drop.lisp)
   |
PHASE-03 drop-proposal + hint-box (pure)
   |
PHASE-04 Alt mask + seed; river check: Alt mid-op reaches the WM
   |
PHASE-06 drop-outlines (pure chrome, beside the swap outlines)
   |
PHASE-05 the cutover: :move carries, frame step, release, liveness,
   |      hint wired, :swap and its outlines removed
PHASE-07 chrome wl_pointer per seat
   |
PHASE-08 bar holds; integration + full perturb
```

## Sequencing & Rationale

- **Pure first (01–03).** The risk is correctness in orrery's model (slice
  scope). `dropped`, `drop-proposal` and `hint-box` carry it, so each gets a
  phase and a full pure test table before any WM code calls it. PHASE-01
  factors the existing callers (`entry-site`, `evaluate-cell`, `replan`,
  `lift-box`) onto the new helpers with no behaviour change. It also fixes
  `shown-plan`'s argument contract, which `replan` and the hint path share
  (RV-264 F-13).
- **The proposal value lives in `drag.lisp` (02).** Chrome compiles before
  `drop.lisp` and reads the proposal's operation for its colour. A structure
  defined later would cost a compile warning (RV-264 F-12). The drag slots are
  additive, and `:swap` stays live until 05.
- **Alt before the cutover (04).** Retiring `:swap` makes Alt the only way to
  swap, so Alt must work first. PHASE-04 also checks against river that an Alt
  change mid-op reaches the WM with an `op_delta`, with no motion supplying the
  sequence (RV-264 F-4). All of design sec-7 rests on that premise. Today's
  float move is already a `:move`, so the check needs nothing from 05. If it
  fails, the phase stops for `/consult`.
- **Pure outlines before the cutover (06).** A placing drop must never land
  without its hint (RV-264 F-6). So `drop-outlines` is built and tested first,
  beside the swap outlines.
- **One cutover (05).** The kind change, the frame step, the release, liveness,
  the chrome wiring and the swap-outline removal are one change. A `:move` that
  places needs all of them. Any split leaves either a drop with no hint or live
  tests asserting outlines that no drag produces (RV-264 F-1). The existing
  float-bar start moves to `:move` here too (RV-264 F-2). It is the largest
  phase, and its exit VA-1 orders the work.
- **The chrome pointer (07).** It needs no carry behaviour, but it shares seat
  lifecycle and `manage` with 04 and 05. So it lands serially (RV-264 F-7).
- **Bar holds last (08).** They need the carry, the hint, the press record and
  the Alt reconcile order. The slice's closing gates sit here: `just
  integration` and the full `just perturb` (POL-002).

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
- Realisation variances recorded in the commitment ledger: the `proposal`
  value is defined in `drag.lisp`, not `drop.lisp` (RV-264 F-12);
  `drop-proposal` takes `:floating-drawn-p` (RV-264 F-9).
- PHASE-06's EX-3 and EX-6 were moved into the cutover as PHASE-05/EX-16 and
  EX-17. The old ids are retired, never reused.
- Plan reviews: RV-263 (commitments), RV-264 (sequencing).
- Records to revise (design sec-9's table) belong to `/reconcile`, not to a phase.
