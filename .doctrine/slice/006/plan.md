# Implementation Plan SL-006: Modal and prefix keymaps

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Six phases, bottom-up by layer (ADR-003), each ending green on `just test`,
`just lint` (zero warnings and the layer check, POL-001) and
`just integration`. The pure decisions land first and are tested as L1
tables. The seat state follows, tested on hand-built seats. River enters
only at PHASE-04, when the bindings-seat exists; from then on each phase
adds the headless tests for what it lands. The user-visible defaults come
last, so nothing ships that the stop path cannot clean up.

```
PHASE-01  keymap options, defkeymap options        L1 + L4
    |
PHASE-02  mode decisions, pending switch            L1
    |
PHASE-03  modes on seats (hand-built seats)         L2 (+ L3 seat removal)
    |
PHASE-04  bindings-seat, handlers, gesture,         L2 + L3, first headless
    |     with-saved-values; ASM-001, ASM-002
PHASE-05  two-phase stop, session split             L2 + L1 + harness
    |
PHASE-06  switcher, passthrough, root defaults;     L5 + facade, headless, VH
          manual check
```

Purpose: the serial order and what each phase adds. Each arrow is an
`EN-1` that names the earlier artefacts the phase relies on.

## Sequencing & Rationale

- **Keymap options first, with `defkeymap`.** The options are a closed L1
  value. `defkeymap`'s option syntax needs only `parse-exit-rule`, so it
  lands with it (PHASE-01) rather than with the L5 defaults. That puts a
  test on the L4 syntax early (the extractor found sec-08 names none) and
  lets later headless tests define test modes with `defkeymap`.
- **Pure decisions before any state (PHASE-02).** `mode.lisp` and
  `switch.lisp` read nothing but their arguments. `released-p`, `eat-request`
  and `watched-modifiers` need the keymap options; `switch.lisp` needs
  nothing and could run beside PHASE-01.
- **Seat state without river (PHASE-03).** Every transition of the design's
  event table except the river rows is reachable on a hand-built seat, so
  PHASE-03 lands `enter-mode`, `leave-mode`, dispatch and the effective
  history and tests them without a compositor. All six seat slots land here,
  even those whose writers arrive in PHASE-04: the slot table is one
  commitment, and `modifiers-changed`'s unit tests set `watched` by hand.
  RV-023 F-10's preview test goes here because the effective history does.
- **The bindings-seat with the first headless tests (PHASE-04).** Eating and
  modifier watching are the first behaviour that only river can show. The
  gesture helper and `with-saved-values` arrive with the first tests that
  need them. ASM-001 and ASM-002 are checked here, at the first build and
  the first headless run that can show them; either failing stops the phase
  for `/consult`, since the release exit and the switcher rest on both.
- **Stop before defaults (PHASE-05).** Until the two-phase stop lands, a stop
  while a mode eats leaves river eating. The shipped switcher keymap eats, so
  it is bound in root only after the stop is safe. The session split, the
  observer's finished record and the move of `inject-keymap-failure` arrive
  with the stop tests that need them.
- **Defaults and the user surface last (PHASE-06).** Rebinding Super+Tab
  breaks `default-keys` and the key-count test, so they are rewritten in the
  same phase. The manual check needs the shipped switcher, so it closes the
  slice.

### Placements the plan chose

- **RV-023 F-9** (cancel keys through `with-saved-values`, non-default keys)
  is cited on PHASE-04/EX-8, the first headless cancel test (F12,
  Ctrl+F12), and again on PHASE-06/EX-6 for the switcher's Super+F12.
- **RV-023 F-10** (preview while pending, commit-only mutant fails) is on
  PHASE-03/EX-7, the phase that makes `seat-focus-history` read the
  effective history.
- **Gap 1** (tests sec-08 does not name): `defkeymap` options at
  PHASE-01/EX-4 (unit, `t/session.lisp`); the reap order and the
  watch-on-change rule at PHASE-04/EX-4 and EX-6 (unit, through the request
  recorder that `t/cell.lisp` already has, moved to `t/fixtures.lisp`).
- **Gap 2** (Super+Tab and Super+Escape in root): a VA, PHASE-06/VA-1. The
  design forbids any test reading the shipped keymaps (§ Verification:
  "None reads `*root-keymap*`, `*switcher-keymap*` or
  `*passthrough-keymap*` as shipped"; § Passthrough mode and the defaults:
  "No test reads them"), and says the existing table test was written
  wrong. A config test would contradict that, so an agent reads
  `src/commands/commands.lisp` against the design's root table instead.
- **Gap 3** (one keyboard group, "documented, not detected"): the docstring
  of `modifiers-changed`, PHASE-03/EX-4. That function is where the last
  update is taken as the seat's state, so the limit sits beside the code
  that has it, and it covers every on-release mode, not only the switcher.
- **Gap 4** (manage order): sec-07's `manage` is authoritative;
  PHASE-05/EX-3 says so. PHASE-04/EX-3 uses sec-04's order inside the
  existing stop guard until PHASE-05 replaces it.
- **Negative controls.** Headless rows carry the design's controls, each run
  once against its mutant. Unit tests carry no control column; each must be
  seen failing before its code lands (red, then green), recorded in the
  phase sheet.
- **A unit test of the stop sequence** (PHASE-05/EX-5) beyond what sec-08
  lists. DEC-062 asked for "a pure test of the stop sequence"; the design
  covered it with hand-built and headless tests. Three `manage` calls through
  the request recorder are cheap and pin the order the headless tests can
  only infer.

### Parallel candidates

Not parallelised in the plan; named for an orchestrator.

- `src/model/switch.lisp` and `t/switch.lisp` (PHASE-02/EX-4) need nothing
  from PHASE-01 and could run beside it.
- The headless harness parts of PHASE-05 (session split, observer finished,
  the fixture move) are disjoint from its `src/` work.
- Nothing else: PHASE-03..06 each need the one before.

## Risks

- **ASM-001 / ASM-002 fail.** Both are stop-and-consult exits on PHASE-04. A
  missing `modifiers_update` from `wtype -m` would leave the release exit
  without a headless test; a bound version below 3 would remove
  `modifiers_watch`.
- **PHASE-04 is the largest phase.** Suggested order: the request recorder
  move and `reconcile-xkb-seats` with its unit tests; reap and the handlers;
  then the harness and the headless rows.
- **Headless flakiness.** wtype drops first keys (SL-002); every headless
  row's control guards against a pass by a dropped key.
- **`t/seat.lisp` grows.** It hosts the L2 tests of PHASE-03..06. If it gets
  unwieldy, splitting it is a refactor step within a phase, with the VT
  `test_file` updated by an appended criterion, not a renumber.

## Notes

- **Commitment ledger conventions.** A row's phase is its latest satisfying
  site; `needs` and `gated_by` are checked against that. Some rows have
  earlier sites that deliver a part not depending on the need (for example
  C-46: `released-p` treats unknown bits in PHASE-02; narrowing arrives in
  PHASE-04). Every cross-phase need is gated by the dependent phase's
  `EN-1`.
- **`needs` edits at /plan** (recorded in each row's note): C-64 (dropped
  C-119), C-68 (dropped C-34), C-74 (dropped C-97), C-145 (C-46 → C-43),
  C-179 (dropped C-99). Each removed a forward or spurious edge; no quote
  changed.
- **Deferred rows:** C-15, C-197..C-200 (records owed at reconcile and
  close), C-195 and C-196 (records made at design; audit confirms).
- **One weak verdict:** C-81 (posting keeps river's event order). No test
  drives river's ate/modifiers-before-pressed order in one sequence; the L2
  one-batch fast-tap test covers the consequence.
- **Ambiguities surfaced, not resolved here:** the design says the key-count
  test in `t/commands.lisp` is "rewritten to bind its own keys", but that
  test exists to compare the shipped root keymap with a table. Rewritten that
  way it no longer checks the shipped table, so PHASE-06/VA-1 carries that
  check. The facade names (PHASE-03/EX-8, PHASE-06/EX-7) are the plan's
  choice; sec-09 says only "the REPL-facing names".
