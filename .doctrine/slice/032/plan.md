# Implementation Plan SL-032: Persist the shown pad: the pad slot and its flag survive a restart

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

One phase. It carries three facts (which pad is current, whether it is shown,
whether the keyboard was in it) from WM state to the file and back.

## Sequencing & Rationale

### Why one phase

The alternative was two: save first, then restore. The slice is one data path
through three source files, about 80 lines. Stopping halfway leaves a required
file key that nothing reads, and the tests that matter most (the keyboard after a
closed window, the real restart) need both halves. The design is short and has had
its adversarial review (RV-173), so a split would mostly buy a commitment ledger
and a plan review. A single-phase plan needs neither, and this one has neither.

RV-173 routes no finding to `demonstrate`, `probe` or `control`, so no criterion is
owed to it. F-5 and F-6 are cited because their repairs are easy to undo by
accident.

### Order inside the phase

Each step is red, green, refactor, and ends with the unit suite green.

1. **Fixtures and format.** `:pad` in the literals, the two slots, encode, decode,
   format 4. The required key breaks every hand-written body at once, so the
   fixtures move with it.
2. **Refusal, repair, equality.** `pad-problem`, `restored-pad`, `snapshot-equal`.
   All pure.
3. **Snapshot.** `seat-stored-cell`, then `state-snapshot`. From here the file is
   right and restore still shows no pad.
4. **Install.** The keyword constructor first, as a refactor with no change of
   behaviour; then the built pad, its note and the two fields.
5. **Keyboard.** `(setf seat-stored-cell)` and `resume-pad-focus`, one table row at a
   time.
6. **Real restart**, then the negative controls, the stale comments and
   `just perturb`.

If the work has to stop early, the end of step 3 is the clean place: the suites are
green and the user sees no change.

## Notes

**Risks**

- *The headless test can pass without the code.* river keeps its keyboard focus
  while no orrery runs. The workspace window must therefore take the keyboard before
  the stop, and the state file must be the copy made before that. The first negative
  control checks this.
- *The headless comparison may not be exact.* The recorded arrangement now includes
  the pad and its float. The design leaves this to the test run. If it differs, find
  out which field and why before loosening the comparison.
- *A stopping orrery writes a last file.* The copy goes back after the stop, not
  before.

**Shared working copy.** Other sessions edit this checkout. Commit by explicit path,
and leave `src/commands/commands.lisp` alone.

**After the phase.** Governance changes wait for reconcile (design § Governance owed
at reconcile). CHR-041 is the user's live file, so it is not a phase; it comes before
they reload.
