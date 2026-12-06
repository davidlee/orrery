# Implementation Plan SL-013: Fullscreen and maximised: remembered per-window marks, shown while focused

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The plan follows the design's layering (ADR-003): pure model decisions first,
then the WM that stores and sends them, then the two writers of zoom state —
the client and the user — and last the seam with SL-012's pointer work.

```text
PHASE-01 marks on the child          src/model/tree.lisp, resize.lisp   pure
    |
PHASE-02 the shown plan              src/model/plan.lisp, rule.lisp,    pure
    |                                chrome.lisp
PHASE-03 client state in manage      zoom-operations; src/wm/ cell, wm  WM
    |
PHASE-04 client requests             src/river/, client-requests,       WM + river
    |                                capabilities, output removal
PHASE-05 user toggles, end to end    commands, keys, move-to-context,   WM + headless
    |                                headless test
PHASE-06 pointer seam with SL-012    tests on, or hand-off to, SL-012
```

The commitment ledger (`commitment-ledger.toml`) maps each design commitment
to the exit criteria that meet it.

## Sequencing & Rationale

- **Marks before the plan.** `show-zoom` reads the active child's marks, so the
  slot, its type and the copying constructor come first. PHASE-01 also lands
  `toggled-marks`: it is a pure function of marks and sits with the other mark
  functions (design § Commands and focus), though only PHASE-05 calls it. Its
  tests that go through `occurrence-zoom` sit in PHASE-02.
- **The shown plan is pure and complete before the WM sees it.** PHASE-02 ends
  with `show-zoom` tested and chrome derived from it, while the WM still stores
  the rule plan. Nothing changes on screen until PHASE-03.
- **Client state before its writers.** PHASE-03 wires storing and sending with
  tests that set a window's request flag directly. PHASE-04 then adds the real
  writers from river. This keeps PHASE-03's test surface the manage sequence
  alone.
- **Client requests before user toggles.** PHASE-05's end-to-end tests (the
  browser example, REQ-015's tiled criterion) need both writers. The headless
  test needs the toggle command, so it sits in PHASE-05.
- **Serial.** PHASE-03 to PHASE-05 all edit `src/wm/wm.lisp` and
  `src/packages.lisp`; PHASE-01 and PHASE-02 are each a dependency of the next.
  No phase pair is both independent and file-disjoint.

## Notes

### Carried from the design (notes.md § Harvest → Open)

- **Open point 1 — no fullscreen special case in arrange and render.** The
  design relies on river ignoring proposals and positions for a fullscreen
  window, and on the next render's position landing in the same frame as
  `exit_fullscreen`. PHASE-03/EX-5 builds it that way; PHASE-05/EX-6's
  headless test is the check. If river misplaces the window, the worker stops
  and consults: adding a special case would reverse a design decision.
- **Open point 2 — the ring skip for the fullscreen window.** Kept as DEC-146
  decided (PHASE-02/EX-6), although river's clip makes it invisible. Nothing to
  decide in the plan.
- **Ordering with SL-012.** SL-012's locked design already reads `cell-plan`
  for pointer input, so neither slice needs to move hit-testing. What remains
  is that its hit test and `plan-current-p` behave on a shown plan. Two
  safeguards: PHASE-02/EX-5 keeps every plan slot `show-zoom` does not change,
  so SL-012's `area` and `history` survive if it lands first; PHASE-06 either
  adds the tests (SL-012 landed) or hands them to SL-012 (it has not).
- **RV-055 F-14 — `*client-maximize*` at the REPL.** Documented, not fixed:
  PHASE-04/EX-3 puts the limit in the variable's docstring.

- **The shown plan keeps every plan slot it does not change** (PHASE-02/EX-5).
  The design says `show-zoom` builds a new plan; keeping the other slots is how,
  recorded as a realisation variance in the commitment ledger. Without it a
  plan slot SL-012 adds (`area`, `history`) would be nil in a shown plan and
  every pointer grab under a zoom would be refused.
- **One requested-p lookup.** `window-zoom-requested-p` (PHASE-03/EX-4) serves
  both `wm-zoom-inputs` and the toggle helper (PHASE-05/EX-1).
- **Order within a manage sequence.** The design relies on river applying a
  sequence's window state as a whole, so the order of `arrange-operations` and
  `zoom-operations` does not matter. The headless test (PHASE-05/EX-6) checks
  the outcome, not the order; no criterion pins an order.
- **Phase size.** PHASE-02 is the largest phase. If it overruns one context,
  its chrome criteria (EX-6, EX-8) split off cleanly.

### Governance follow-through

DEC-149's follow-through happens at `/reconcile`, not in a phase: the REV to
ADR-004 §1 (per-occurrence marks), the REV to REQ-019 (a shown fullscreen
window may cover the bar), and the amendment links DEC-137 → DEC-027/REQ-014 and
DEC-146 → DEC-041/DEC-043. REQ-015's floating half stays open for IMP-053.

### Tests

New WM-level zoom tests go in `t/zoom.lisp` and the headless test in
`t/zoom-headless.lisp`; both are added to `orrery.asd`. Shared builders (for
example a cell with a marked window) go in `t/fixtures/` (STD-003). Every test
binds `*client-maximize*` and supplies its own keymap (STD-001).

### Working copy

Other sessions' uncommitted files share the working copy. Commit by explicit
path.
