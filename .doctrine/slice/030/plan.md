# Implementation Plan SL-030: A pad slot: a second overlay context, sent to and summoned over the current context

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design (locked, run `dr-01a271d0` revision 82; relocked after the plan
review found `config/` to be the user's config, DEC-289) adds a third shown cell, the
shown pad, on top of SL-029's tier stack. The plan lands it bottom up: the pad
as stored state and its place in the display, then focus (what a summon
focuses, and what every pad operation does to the other seats), then the
command helpers that said "pin" where they meant "overlay", then the generic
window claim that a launch needs, then the shipped commands that compose all of
it into REQ-017. The dim and its buffer follow, and restore is last (DEC-285).

```text
PHASE-01 pads, the shown pad, the display stack   (+ ASM-006 live check)
   |                 \
PHASE-02 the pad departures               PHASE-06 the dim (wl_shm)
   |                                           |
PHASE-09 summon focus; the summoner       PHASE-07 single-pixel buffer
   |          \                                (or DEC-288's fallback)
PHASE-03 overlay  PHASE-04 claims;
helpers           pad-arrival
        \          /
     PHASE-05 pad commands in src; REQ-017
                   |
     PHASE-08 restore keeps pads; POL-002 perturbation run
```

The array order in `plan.toml` is 01, 02, 09, 03, 04, 05, 06, 07, 08:
PHASE-09 was split out of PHASE-02 by the plan review (RV-158 F-12), and ids
are never renumbered. PHASE-06/07 depend only on PHASE-01,
so they could run beside 02..05; they are placed after PHASE-05 so the dim's
live checks can use the shipped commands to show a pad.

## Sequencing & Rationale

- **PHASE-01 before everything.** Every later phase reads `display-cells` and
  the shown-pad fields. `summon-pad` lands here writing the fields only, so
  the display can be tested before focus exists; PHASE-02 completes it. The
  F-2 negative control (RV-156) sits here because `owned-windows`' fallback is
  rewritten here.
- **ASM-006 in PHASE-01, gating PHASE-04.** DEC-287 rests on the pad
  launchers setting their app-id before first commit. Checking it first
  means a failure reaches the user (`/consult`) before the claim machinery is
  built on it. PHASE-04/EN-2 holds the gate.
- **PHASE-02 departures, then PHASE-09 summon focus.** `with-pad-departures`
  must exist before anything that runs a pad operation from a command or a
  callback: the overlay helpers (PHASE-03), `pad-arrival` (PHASE-04) and the
  commands (PHASE-05). `move-to-context` gains the departures in PHASE-02, so
  `send-to-pad` needs nothing of its own. The summon's focus request comes
  after the departures, outside the macro, so it is its own phase on top.
- **PHASE-03 before PHASE-05.** `send-to-pad` floats a tile through the
  helpers `pin` uses; they must be overlay-wide first. F-14's refusal lands
  with `toggle-floating`'s widening, since the widening creates the case.
- **PHASE-04 claims through primitives.** The claim is generic (IMP-033 will
  reuse it), so it is built and tested without the commands: tests register
  claims directly with `pad-arrival` as the callback. The late-arrival cases
  are all reachable this way. F-5, F-12 and F-13 land here, each with a
  negative control where a plausible wrong implementation would pass.
- **PHASE-05 the commands and REQ-017.** Composition only, in
  `src/commands/pads.lisp` (DEC-289). REQ-017's three criteria verify against
  the commands, once in unit tests that bind `*pads*` to their own definitions
  with a recording spawn function, and once in the integration suite with a
  real foot, from a fixture config home that defines its own pad (STD-001).
- **PHASE-06 then PHASE-07.** The dim is complete on today's `wl_shm` path at
  the end of PHASE-06, which is also DEC-288's fallback. PHASE-07 is then a
  pure buffer swap with an exit that withdraws it cleanly if river does not
  scale the viewport. This keeps the fallback from being a late scramble.
- **PHASE-08 last** (DEC-285). Until it lands, a restart demotes a saved pad
  to a workspace with a note (today's repair rule), so the live checks in
  PHASE-05 to PHASE-07 avoid restarts (RV-158 F-5). The windows stay
  reachable; only the pad is lost.
- **PHASE-08 closes the slice.** It is independent of the dim, but it ends
  with the perturbation run (POL-002) and needs PHASE-09's summon focus for
  its "first summon after restart" test.

## Routed findings (RV-156)

| finding | route | where |
|---|---|---|
| F-2 | control | PHASE-01/EX-3, VA-1 (old fallback run red on the hidden-pad test; the shown-pad test is a behaviour test only, RV-157 F-1) |
| F-5 | probe | PHASE-04/EX-2; PHASE-05/EX-5 through the toggle |
| F-11 | probe | PHASE-02/EX-5, VA-1 (cell-only comparison run red) |
| F-12 | probe | PHASE-04/EX-3, EX-6, VA-1 |
| F-13 | probe | PHASE-04/EX-3, EX-6, VA-1 |
| F-14 | probe | PHASE-03/EX-3 |
| F-15 | probe (tolerated) | PHASE-01/EX-6 names it as the accepted gap; no fix test |

## Notes

- Plan-time realisations (recorded as variances in the commitment ledger):
  `(setf pad-shown-p) t` with no current pad returns NIL and changes nothing;
  the design's "checked live" REQ-017 item is met by an integration test with
  a real foot plus a VH in a live session.
- Plan reviews: RV-157 (commitments) and RV-158 (sequencing), pi reviewers.
  RV-158 F-1/F-6 found `config/` to be the user's config; the design was
  reopened and relocked with DEC-289 (RV-159).
- Each phase's VA runs `just integration` in a fresh `nix develop`
  (memory: inherited direnv env can be stale).
