# Review RV-298 — reconciliation of SL-051

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Surface reviewed: jj workspace `.worktrees/sl-051` at main f5d328f5 (all six
phases landed and promoted; not a dispatch candidate). Mode: conformance,
self-audit.

Evidence run at f5d328f5 (logs in `.doctrine/state/slice/051/evidence/audit-f5d328f5-*.log`):
`just gate` green (30679 checks, lint 0); `just integration` green (216 tests,
1599 checks) and `just perturb` all: pass, both on the river SL-052 re-pinned
(flake.nix is the only non-doctrine change since 6270ab43). `slice verify-vt 51`:
every VT passes. `slice conformance 51`: 0 undelivered, 30 undeclared (tests).

Lines of attack, in the order the user set (2026-12-24):

1. A command's rollback on a failed plan evaluation is shown only by tests that
   compose an edit and a command in one unit. Does any shipped command edit and
   then evaluate, so a real witness exists?
2. ADVANCE-FOLDS' fallback entry (REDRAWN-CELL, src/wm/wm.lisp:1065): what does
   the session draw from it, and does the test state behaviour?
3. A CALL-UNIT reached inside an open scope joins it, unstated as an invariant.
   Is any src path reachable, and what does the joined unit's containment do?
4. The interrupt-timing residuals (PHASE-04's after-the-drain window, PHASE-05's
   CALL-UNIT-to-SETF window): are they named in the design's residuals?
5. Window `id` is :read-only, yet RESTORE-WINDOW-ID writes it.

Then: the commitment ledger's 32 deferred rows (C-233/C-234: each settled
decision has a test, mapped row by row against sec-10; C-173, C-290..C-299:
each residual is as named; C-277..C-289: reconcile-stage, into the brief);
the Autonomy log's deferred lines; conformance's undeclared cell.

Invariants held: DEC-441..450 as amended; ADR-006; ADR-002/003; POL-001,
POL-002; STD-001..005.

Not this slice's: ISS-075 (test-name collisions); IMP-227 (manage-step
containment, waiting for evidence). RSK-006: the user accepted the runaway
custom :report residual (2026-12-24); this audit records it there.

## Synthesis

SL-051 delivers what its design commits. Every failure inside a manage
sequence now costs only the work that failed. A unit (a command, press, posted
item, cross-thread call, claim callback, drop or workspace activation) is
atomic over the WM's owned state and sends nothing it deferred. A message that
signals any serious condition costs only itself. A chrome surface that fails to
destroy keeps what it has not released. One primitive, CALL-CONTAINED, reports
once through one sink. At f5d328f5 the gate, integration and perturb are green,
on the river SL-052 re-pinned. Every VT passes `verify-vt`. Every row of sec-10
has a witness except F-6's clause.

Route through it, for a reader: `src/model/contain.lisp` (L1 primitive, sink,
renderer) → `src/wm/scope.lisp` (image, restore, commit actions, CALL-UNIT) →
the seven boundaries (sec-1 table) → ARRANGE and ADVANCE-FOLDS' per-cell
fallbacks → chrome's shared destroy loop. One behaviour to hold: CALL-ATOMICALLY
restores on any non-local exit before the exit goes on, and the report comes
after the restore (t/scope.lisp, "a-failed-unit-is-reported-after-its-restore").
The oracle in t/fixtures/oracle.lisp faults real commands step by step and reads
the outcome through independent behaviour readers.

The audit's five named questions:

1. Rollback on a failed evaluation (F-1): aligned. No shipped command edits
   before it evaluates, so the composed witness is the only one possible, and
   it shows the one link PHASE-06 added.
2. ADVANCE-FOLDS' fallback (F-2): the behaviour was right (a failed fold draws
   the cell at rest on its stored plan), but the entry held a dead empty plan
   and the test asserted that shape. Fixed: the entry is at rest on its target,
   and the test reads what is drawn, red under a stale-folds mutation.
3. A nested CALL-UNIT (F-3): it joined the scope yet kept its own containment,
   so an outer unit would have committed the inner's partial edit. No src path
   reached it. User ruling (2026-12-24): join fully. CALL-UNIT inside an open
   scope now only calls its thunk, as same-thread call-in-wm does. New test red
   before, green after.
4. Interrupt timing (F-4): the after-the-drain window is real, a few
   instructions wide, and documented in code but not in the design. Design-wrong;
   sec-2 and sec-12 are corrected at reconcile. Same likely-case ruling as
   RV-289 F-1.
5. Window id (F-5): the write predates the slice, runs outside every unit, and
   guards itself. The design's premise is false for one slot. Corrected at
   reconcile; the slot stays read-only.

Beyond those: F-6 (major) found that PHASE-01 EX-6's ISS-009 test ran over an
empty WM and covered the interrupt only at drain level. Fixed with one
MANAGE-RECORDED per condition over two stale shown cells: messages, arrange and
focus all checked. Red with the primitive narrowed to ERROR. F-10 put the query
helpers on one core (STD-003). F-7 is a registry gap: the planned witness
migrations were never declared as design-target.

Standing risks, consciously accepted: the runaway custom :report during a
stack-exhaustion unwind (F-8; user ruling, recorded on RSK-006); the two
interrupt windows (F-4); the residuals of sec-12, each confirmed as named
(C-290..C-299; C-290's follow-up is IMP-227). Tolerated nits: F-9 (report
rendering order), F-11 (teardown noise in two river tests), F-12 (the drop row
faults STORE-DROP; two read-not-tested windows).

Evidence: `.doctrine/state/slice/051/evidence/audit-f5d328f5-{gate,integration,perturb}.log`
and `audit-fixes-*.log` for the fix-now commit.

## Reconciliation Brief

### Per-slice (direct edit)

- design.md sec-1, the join paragraph (F-3): add "A CALL-UNIT reached inside
  an open scope only calls its thunk, with no containment of its own: its
  failure fails the open unit whole, as a same-thread `call-in-wm` does."
- design.md sec-2, "A committed unit stays committed" (F-4): qualify "never a
  failed unit": an interrupt arriving after the effect phase's last drain step,
  before WITHOUT-INTERRUPTS exits, reports the committed unit failed.
- design.md sec-2 § Owned slots (F-5): a read-only slot is in neither list,
  except window id, written once by INSTALL-RESTORE on a window not yet adopted,
  in a manage step outside every unit (lifecycle).
- design.md sec-7, ADVANCE-FOLDS row (F-2): fallback "an entry at rest on the
  cell's stored plan, with no folds; never the older one".
- Selector registry (F-7), load-bearing: `doctrine slice selector add` the 30
  undeclared t/ paths (RV-298 F-7 detail) with intent design-target, so
  `slice conformance 51` reads 0 undeclared. Mirror: one line in design.md
  sec-9's Tests paragraph naming the migrated witnesses (notes.md § Plan-time
  inventory; PHASE-05's oracle fixtures; PHASE-06's and this audit's fixture
  promotions).
- design.md sec-12 (F-4, F-8): widen the C-292 row to both interrupt windows
  (after the last drain step; between CALL-ATOMICALLY's return and
  call-in-wm's SETF); add to the custom-:report row that a runaway one rendered
  during a stack-exhaustion unwind can end SBCL (accepted, RSK-006).

### Governance/spec (REV)

The sec-11 table, as written (commitments C-277..C-289; DEC-449 item 4):

- SPEC-001 § Failure containment: units and the one primitive;
  SERIOUS-CONDITION replaces `error`; cell evaluation's row moves to arrange
  and advance-folds; the chrome row loses "outside that boundary (IMP-040)";
  RSK-003's stack-exhaustion sentence goes.
- SPEC-001 § The WM thread and the mailbox: an item that fails loses only
  itself and is reported; only a unit's owned state is restored; `call-in-wm`'s
  caller is released after the unit's commit actions.
- REQ-030 (SPEC-001 NF-002): any serious condition is reported once through
  the error log, the rest of the sequence runs; a unit is also undone.
- REQ-028 (SPEC-001 FR-002): the caller gets any serious condition or
  `call-unwound`; a same-thread call joins the caller's unit; the outcome
  comes after the commit actions; a failed action is logged, not the outcome.
- SPEC-001 § Control interface: `skipped-errors` serves the stored report, adds
  `kind`, and prints nothing at query time.
- ADR-003 Negative consequences: partial application after an error is now
  tested at unit level; the diagnostic sink is a callback set from above.
- ADR-002: minimal cross-link to ADR-006 in the re-signal sentence.
- SPEC-005: command-authoring (a dispatched command is a unit, undone on
  failure; a command called inside a unit joins it); the live keymap and style
  contracts (owned globals); facade exports SKIPPED-ERROR-REPORT and
  SKIPPED-ERROR-KIND, and the pin list.
- ADR-006 (F-3): its join rule names CALL-UNIT: a unit entered inside an open
  unit joins it whole, containment included.

### Records (not by REV)

- DEC-009: dated body amendment (press prelude commits alone; target is a unit;
  the press stays consumed).
- RSK-003: note that SL-051 retires its residual (ISS-009).
- RSK-006: note that destroys retain on failure; stays open (create and draw).
  The F-8 residual note is already added by this audit.
- IMP-040: correct its text (`raise-tab-bars` → `raise-operations` /
  `send-raise-operation`).
- DEC-441..DEC-450: still `proposed`; settle each as accepted, as amended.
- IMP-099, ISS-009, IMP-040: started; resolve at close.
- REQ-021 (PRD-001 NF-001): unchanged.

## Reconciliation Outcome

Reconciled 2026-12-24. The user agreed to the drafts ("yes"); drafts in
`.doctrine/state/slice/051/reconcile-drafts.md`.

### Direct edits applied

- design.md sec-1 (F-3): an inner CALL-UNIT only calls its thunk; its
  failure fails the open unit whole.
- design.md sec-2 (F-4): the pseudocode gains the last drain step; "never a
  failed unit" names its exception (an interrupt after that step).
- design.md sec-2 § Owned slots (F-5): a read-only slot is never imaged;
  window id's one lifecycle write is named.
- design.md sec-7 (F-2): ADVANCE-FOLDS' fallback is an entry at rest on the
  stored plan. The same drift in sec-10 row 16 was corrected with it.
- design.md sec-9 (F-7): one line naming the witness migrations.
- design.md sec-12 (F-4, F-8): the interrupt row names both windows; the
  custom-`:report` row names the runaway case under stack exhaustion.
- Selector registry (F-7): 30 test paths added as design-target.
  `doctrine slice conformance 51`: 63 conformant, 0 undelivered,
  0 undeclared.
- commitment-ledger.toml: C-277..C-289 notes name where each landed.

### Raised at reconcile

- F-13 (minor, fix-now, verified): a failed restore's report was dropped by
  the session sink, whose entry type lacked `:restore-failed`. Found while
  inspecting SPEC-001 § Control interface for the REV; the user chose to fix
  it now. Fixed in fea3e818 (FAILURE-KIND names the kinds once, at L1). Unit
  test red, then green; gate green. The pass was concluded again.

### REVs completed

- REV-056 (`reconcile-sl-051`): done. Seven modify rows, landed by hand:
  SPEC-001 (§ Failure containment, § The WM thread and the mailbox,
  § Control interface), REQ-030, REQ-028, SPEC-005, ADR-006 (F-3's join
  rule), ADR-003, ADR-002. Covers C-277..C-284 and F-3. Narrative in
  revision-056.md.

### Records (not by REV)

- DEC-009: dated amendment (C-285). RSK-003: residual retired (C-286).
  RSK-006: destroys retain on failure, stays open (C-287). IMP-040: title
  and stale text corrected (C-288). REQ-021 unchanged (C-289).
- DEC-441..DEC-450: accepted.

### Withdrawn / tolerated

- F-1 aligned; F-9, F-11, F-12 tolerated with rationale in their
  dispositions; F-8 tolerated as a residual (RSK-006). No writes beyond
  those above.

Reconcile pass complete. Handoff to /close.
