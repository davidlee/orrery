# Implementation Plan SL-017: Survive an orrery restart: contexts, trees and membership restored under the same river session

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The design (locked, run revision 114) has four parts that meet in `manage`
and in `main`: a pure codec, a publish point on the WM thread, a saver
thread, and a restore. The plan builds them bottom-up by ADR-003 layer, so
each phase tests its own layer with pure or WM-without-river tests, and
only the last phase needs a real river restart.

```
 model (pure)          WM thread               session             integration
 ────────────          ─────────               ───────             ───────────
 01 codec text ─► 02 codec rebuild ─┐
 03 drain ──────────────────────────┴► 04 identifier+publish ─► 07 apply restore ─► 08 hold ─┐
                                                                                             ▼
 05 paths+identity ─► 06 handoff+saver (needs 01, 02) ─► 09 read at start ───────────► 10 compose
                                                                                             │
                                       11 restart under headless river ◄─────────────────────┘
                                       12 kill, timing witness, closure ◄─ 11
```

## Sequencing & Rationale

- **01, 02: the codec first.** Everything else carries its types
  (`snapshot`, `saved-state`). Split in two so each phase stays bounded:
  01 is the text (grammar, encode, decode, the reader's safety); 02 is the
  rebuild into trees and `snapshot-equal`, which needs the text to test the
  round trip.
- **03: the drain.** Independent of the codec. It goes before the publish
  point because both rewrite `manage`, and the drain's own tests are easier
  to read without the publish in the cleanup. `call-guarded` and
  `report-guarded` land here, since the drain's request uses them.
- **04: the publish point.** Needs the types (01, 02) and the reshaped
  `manage` (03). It also introduces the `pending-restore` and `held-p` slots
  that `restore-unsettled-p` reads, so its "nothing published while
  unsettled" test can hold the WM by hand; 07 and 08 give the slots
  behaviour.
- **05: paths and identity.** Independent of 01-04, and the one parallel
  candidate (it shares only the `orrery.asd` and `src/packages.lisp` edits).
  It holds the one C binding (`statx`). `runtime-file-path` goes in its own
  file, `src/session/runtime-files.lisp`, loaded before `control.lisp`: the
  design puts it in `restart-state.lisp`, which needs `control.lisp`'s
  `directory-problem` and so loads after it. That is a realisation variance,
  recorded in the commitment ledger.
- **06: handoff and saver.** Needs the codec (01, 02) and 05's file
  `src/session/restart-state.lisp` and `t/saver.lisp`. Sequential.
- **07, 08: restore, then hold.** 07 applies a restore given at
  construction with no hold (the bare-start path DEC-195 describes), which
  isolates build/install/failure semantics; 08 adds the hold and the
  release item on top. Split because 07 is the largest WM change.
- **09: reading at start.** Needs the path and identity (05), the
  saver's set-aside mark (06), and the restore (07) for its failed-restore
  set-aside test. `read-restart-state` takes a set-aside function rather
  than the saver, which loads after it. Owns RV-074 F-1 and F-11.
- **10: composition.** `start`'s new arguments, minter seeding,
  `release-restore-hold`, `start-restored`, `main`, exports, and the README.
  Its session tests need river (`start` connects), so it creates
  `t/restart-headless.lisp` in the integration suite.
- **11: a real restart.** The three headless-river scenarios.
- **12: a kill and closure.** The kill test as a separate process at the
  production delay (its launch helper gains an `XDG_RUNTIME_DIR` argument),
  the timing witness with a saver subscribed, and the closure evidence.
  Split from 11 so each stays one pass.

Every phase ends with `just gate` and `just perturb` green. Phases that
change `manage`, adoption, `main` or run under river (03, 04, 07, 08, 10,
11, 12) also run `just integration`. Each phase registers the test files it
creates and exports the names it adds.

### SL-016

The codec's cell shape is SL-016's floating list and window box. SL-016 is
at reconcile, so its shape is committed; PHASE-01 and PHASE-04 still carry an
entrance check in case SL-016's reconcile changes it.

### Routed review findings

RV-074's ten routed findings (F-1, F-2, F-5, F-6, F-10 to F-15) are each
transcribed, citing the finding, into the exit criterion of the earliest
phase its placement constraint allows. F-5, F-10 and F-14 have two halves
and are split across two phases each.

### Plan review

RV-076 (commitments) and RV-077 (sequencing) reviewed this plan; their
findings and dispositions are on those ledgers.

### Residual probes from design (notes § Open)

- (a) a nonlocal throw from a state subscriber: PHASE-04/VA-1 probes and
  records it; `/consult` if it can do worse than skip the publish.
- (b) the drain's bound rests on "no mailbox item posts": PHASE-03/EX-6 and
  PHASE-10/VA-1 check it with grep evidence.
- (c) the kill test's launch helper needs `XDG_RUNTIME_DIR`: PHASE-12/EX-1.

## Notes

- Out of scope: ISS-021 (a stop stranded by an unwind).
- Owed at reconcile, not planned as phases: the refinement notes listed in
  design § Code impact and governance, Refinements of the decisions (DEC-195
  and DEC-200 among them), and its "Records to change at reconcile" table.
- Commitment ledger: `commitment-ledger.toml` beside this file.
