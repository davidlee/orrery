# Review RV-028 — reconciliation of SL-006

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance self-audit, primary checkout, after all seven phases
completed and VH-1 passed (2026-12-05). Surface: the main line at `lopqlpun`
and later; SL-006 was driven in the main worktree, not by `/dispatch`.

Lines of attack:

1. **Path conformance.** `doctrine slice conformance 6` after narrowing the
   PHASE-03 and PHASE-06 deltas to their own commits (each range had picked up
   foreign SL-005 or IMP-039 commits). Every undeclared path is traced to the
   SL-006 commit that touched it.
2. **Design vs code.** Each `deferred (reconcile)` and `design clarification`
   entry in notes § Autonomy log is checked against the code, not taken from
   the log.
3. **Governance.** Accepted decisions that shape SL-006 (DEC-053..DEC-058)
   still describe the code.
4. **Gates.** `just gate` (3249 unit, 0 lint warnings), `just integration`
   (415), `doctrine check gate`, `doctrine slice verify-vt 6` (all PASS,
   PHASE-04 VT-3/VT-4 waived as superseded by PHASE-07). Counts exceed the
   run's final figures because IMP-039 landed after it.
5. **Manual verification.** VH-1 result and what it left untested.

Invariants held: ADR-002 (the WM thread owns state), ADR-003 (pure decisions
below thin appliers), POL-001 (zero warnings), and the design's rule that the
stop never waits on the cancel (RV-023 F-4).

## Synthesis

**Closure story.** SL-006 delivered modal and prefix keymaps as designed:
keymaps carry mode options (exit rule, cancel injection, eating), a seat holds
one mode and an optional pending switch, every exit passes through
`leave-mode`, the bindings-seat eats unbound keys and watches modifiers, the
stop runs in two sequences so a seat is never left eating, and the shipped
defaults add the Super+Tab switcher and Super+Escape passthrough. Gates are
green (3249 unit, 0 lint warnings, 415 integration), every VT passes or is
waived as superseded, both assumptions (ASM-001, ASM-002) held under test, and
every headless row was shown to fail against a mutant. VH-1 passed.

No code defect was found. Ten of twelve findings are text or governance drift: the design,
one accepted decision and the selector registry lag the code, which was
refined under review during execution (PHASE-03 F1, PHASE-05 F-3, seat ruling
1). Each refinement was recorded in the autonomy log as it was made, so the
drift was known, not discovered.

**Standing risks.**
- Super+Escape has not been pressed by hand in any orrery session (F-8). The
  headless rows and mutants cover the logic.
- RSK-008 (backlog, predates this slice): other threads may still send
  manage_dirty after stop, which river ignores, and a test fixture sends stop
  without going through end-session.
- One keyboard group per seat: a modifier held on one keyboard and released on
  another ends a mode and commits. Documented in `modifiers-changed`, not
  detected.

**Tradeoffs accepted.** Plan wording left as executed (F-9); the
pending-switch initforms kept as Lisp syntax requires (F-7); the manual
Super+Escape check deferred to the first top-level run (F-8).

**Follow-ups outside reconcile (already captured).** IMP-044 (transparent
root keys in a mode), IMP-045 (warn on a bind target that names nothing), both
raised during VH-1; CHR-013 (rename t/modes.lisp after close, F-12).

**Commitment ledger.** 248 rows. Deferred rows checked: C-195 and C-196
satisfied; C-15 and C-197..C-199 carried to reconcile (F-10); C-200 owed at
close. C-81 stays weak as accepted at /plan: no test drives river's
modifiers-before-pressed order within one sequence; the mailbox's FIFO and
the L2 batch test cover the consequence.

## Reconciliation Brief

### Per-slice (direct edit)

- **F-1 — selector registry.** `doctrine slice selector add` a design-target
  selector for each of: README.md, src/model/mailbox.lisp, t/mailbox.lisp,
  t/fixtures.lisp, t/arrangement.lisp, t/chrome-headless.lisp, t/cell.lisp,
  t/chrome-applier.lisp, t/package.lisp, t/session.lisp. Load-bearing; then
  mirror them as rows in design § Code impact. Re-run
  `doctrine slice conformance 6`: undeclared must be empty.
- **F-2 — design § Stopping (design.md:690-695) and § Code impact.**
  cancel-eating calls `(apply-xkb-state seat (seat-watched seat) nil)` for each
  live armed seat; the applier writes eating-p before it sends, so a caller
  must not clear it first and a failed send is not retried; each seat is
  contained on its own (run-contained), so one failed send leaves the others'
  cancels intact. Move cancel-eating's Code impact entry from the
  src/wm/wm.lisp row to src/wm/bindings.lisp. Narrow "sends nothing" to eat
  requests: an on-release eating mode may still get modifiers_watch 0.
- **F-3 — design § Mode transitions (design.md:197-206).** enter-mode:
  `*root-keymap*` is an exit, so it calls leave-mode (discarding) and stores
  nothing; it does nothing on a removed seat. leave-mode: does nothing when the
  seat has no mode keymap (root or removed).
- **F-5 — design file:line citations (12).** Replace each with file plus
  symbol name where it still matters; drop or mark as historical those that
  describe pre-slice code (Overview's bindings.lisp:53 "not supported yet").
- **F-6 — design § Keymaps with mode options (design.md:158).** ":exit is
  taken literally when it is a (:release NAME...) list, otherwise evaluated and
  parsed with parse-exit-rule".
- **F-11 — river cites and sec-04 manage order.** sec-03
  KeyboardGroup.zig:406-421 → 433-440; sec-04 Seat.zig:804 → 807,
  Seat.zig:933-965 → 940-969, KeyboardGroup.zig:339-343 → 354-357. Add
  leave-for-stop to sec-04's manage order, before the ordinary steps when a
  stop is requested, citing § Stopping.

### Governance/spec (REV)

- **F-4 — DEC-058 → REV modify (choice text).** Replace "the seat's focus
  history reads as the snapshot with the candidate raised" with "the seat's
  focus history reads as the live stored history with the candidate raised;
  the snapshot fixes only the order of candidates, so a window adopted
  mid-switch keeps its place and survives the commit".
- **F-10 — DEC-060's governance (C-15, C-197..C-199).**
  - PRD-001 → REV modify: move binding modes out of §2 Later.
  - PRD-002 → REV modify: add the terms mode, exit rule, cancel key, pending
    switch, effective history, passthrough mode; focused window becomes the
    head of the effective history; key eating keeps river's word.
  - DEC-004, DEC-005, DEC-010 (SL-002): appended notes, not rewording —
    DEC-004 exit behaviour settled by DEC-054; DEC-005 always-root replaced by
    DEC-053; DEC-010 modifier release via modifiers_watch (DEC-055), released
    stays a no-op.

### Owed at close (not reconcile)

- C-200: IMP-006 fulfilled by SL-006.
- RSK-005: note the VH-1 result (notes § VH-1 result) and the residual risk;
  the risk stays open for its residual (a watch starting while its modifier is
  held).

## Reconciliation Outcome

User agreement: 2026-12-05, reply "agreed" to the drafted passages.

### Direct edits applied

- design.md § Stopping and § Code impact: cancel-eating as built (applier
  clears eating-p, per-seat containment, lives in bindings.lisp, "sends no eat
  request" with the modifiers_watch 0 caveat) (F-2).
- design.md § Mode transitions: enter-mode treats *root-keymap* as an exit and
  does nothing on a removed seat; leave-mode does nothing without a mode (F-3).
- design.md: 12 orrery file:line citations replaced by file and symbol;
  historical passages say "before this slice" (F-5).
- design.md § Keymaps with mode options: (:release ...) :exit taken literally
  (F-6).
- design.md: four river 0.5.2 citations corrected; leave-for-stop added to
  § The bindings-seat's manage order (F-11).
- Selector registry: 10 design-target selectors added
  (`doctrine slice selector add`), mirrored in § Code impact; `doctrine slice
  conformance 6` now reads undeclared 0, undelivered 0, conformant 33 (F-1).

### REVs completed

- REV-006 (`reconcile-sl-006`): done. PRD-001 §2 brings binding modes into
  scope; PRD-002 adds mode, exit rule, cancel key, passthrough mode, pending
  switch, effective history, focused window as the head of the effective
  history, and eat as river's word (F-10; C-15, C-197, C-199). Rationale in
  revision-006.md.

### Knowledge records (dated notes, `doctrine knowledge edit`)

- DEC-058: effective history is the live stored history raised (F-4). The
  brief named a REV modify of the choice text; a note was used instead,
  because accepted decisions are annotated, not reworded (DEC-060), and
  knowledge records are not REV targets (REV-005 precedent).
- DEC-004, DEC-005, DEC-010: SL-002 decisions annotated (F-10; C-198).

### Aligned / tolerated / follow-up

- F-7 aligned; F-8, F-9 tolerated (rationale in dispositions); F-12 → CHR-013.

Reconcile pass complete; handoff to /close (owed there: C-200 IMP-006
fulfilled; RSK-005 VH-1 note).
