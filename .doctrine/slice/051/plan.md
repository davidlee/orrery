# Implementation Plan SL-051: Containment: a failed command or step leaves WM state as it was, and the rest of the sequence runs

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Six phases build containment from the L1 primitive up, then attach units to
the code that dispatches user work. Each phase ends with the gate green and
the session usable.

```
PHASE-01 one primitive + error log (L1) ──┬─▶ PHASE-02 chrome cleanup
                                          └─▶ PHASE-03 atomic scope (L2) ─▶ PHASE-04 effects at commit ─▶ PHASE-05 unit boundaries ─▶ PHASE-06 plan evaluation + close-out
```

The commitment ledger (`commitment-ledger.toml`) quotes every design
commitment beside the exit criteria that satisfy it.

## Sequencing & Rationale

- **The primitive comes first (PHASE-01).** Everything else reports through
  CALL-CONTAINED and the sink: CALL-UNIT is built on it, the chrome loop uses
  it, the arrange fallback uses it. Moving every containment handler at once
  keeps one rule in the tree from the first phase on; there is never a phase
  with two primitives and two report paths. ISS-009 is fixed here because it
  is only the drain's handler type.
- **The three unit sites stay contained, not atomic, until PHASE-05.**
  press-work, call-in-wm's capture and the claim callback move to
  CALL-CONTAINED in PHASE-01, so the old primitive can be deleted, and become
  CALL-UNIT in PHASE-05. Between the two, a failing press is contained as it
  is today (now for any serious condition) and is not rolled back.
- **Chrome is independent (PHASE-02).** It needs only CALL-CONTAINED and
  touches only chrome.lisp and render's raise loop. It may run beside
  PHASE-03; the order given is the default.
- **Scope before effects before boundaries (PHASE-03 → 05).** A boundary
  wrapped in CALL-UNIT before effects are deferred would send a close or an
  op_start and then roll back the state that asked for it. So PHASE-04 defers
  effects first, tested by opening units around real request sites in the
  tests; with no scope open, `at-commit` runs its action at once, so the
  tree behaves as before until PHASE-05 opens scopes. The fault fixture lands
  in PHASE-03, where the first rollback tests need it.
- **Plan evaluation last (PHASE-06).** Removing EVALUATE-CELL's handler
  makes a command's failed evaluation propagate. Before PHASE-05 that would
  leave a partial edit, because the command would not yet be a unit. After
  it, the unit rolls the command back. The per-cell fallback in arrange and
  advance-folds lands in the same phase, so a failing rule never ends the
  sequence. The slice's close-out evidence (POL-002's perturbation run) is
  on this phase.

## Realisation choices made at planning

- **Slot classification (PHASE-03/EX-1).** The plan's anchor check
  (2026-12-23) found every slot sec-3 names, and about twenty real slots
  covered only by a tag's wording. The plan names their tags. Read-only
  slots cannot change, so they are not imaged and the coverage test exempts
  them; sec-3 does not say this, and it is recorded as a realisation
  variance in the commitment ledger.
- **Tests move with their producer (RV-294 F-2).** Each cutover that changes
  a failure's channel migrates the tests witnessing the old channel in the
  same phase: PHASE-01/EX-10, PHASE-02/EX-6, PHASE-06/EX-5. So every
  intermediate gate stays meaningful. Each migrated assertion names a report
  count of one kind, and the warnings that stay warnings keep their tests.
  The line-level inventory is in notes.md; the phase planner re-checks it.
- **DEFKEYMAP's first binding (PHASE-03/EX-5, RV-294 F-3).** DEFKEYMAP
  today binds NAME with `defvar` before UPDATE-KEYMAP runs, so a hook in
  UPDATE-KEYMAP would never see a first registration. The `defvar` loses its
  value form and the owned writer makes the first binding.
- **Fixtures open the real unit (PHASE-05/EX-5, RV-294 F-4).** The manage
  and adoption fixtures bind `*wm*`, and the boundary rows enter through the
  production entry points, not the tests' raw PRESS-WORK lambda or POST.

## Risks

- **Load order and warnings (POL-001).** `scope.lisp` loads before `cell`,
  and `wm-image` walks types defined after it. That is fine at run time, but
  any compile warning fails the gate; the phase sheet checks it first.
- **Interrupt windows (PHASE-03, PHASE-04).** The masking in sec-2 is the
  part a review could not settle. The tests in PHASE-03/VT-2 and
  PHASE-04/VT-2 raise real interrupts at the named points; a test that
  cannot place an interrupt deterministically is a /consult, not a waiver.
- **Image cost (PHASE-03/EX-8).** Measured, not assumed. A cost that would
  be felt per key press is a /consult.

## Notes

- Suites run as `nix develop -c just <recipe>`; the inherited direnv
  environment can be stale.
- The command oracle (PHASE-05/EX-3) never reads the last published snapshot
  alone: STATE-SNAPSHOT omits the secondary seat, selection, plan, hint,
  clipboard, claims and style.
