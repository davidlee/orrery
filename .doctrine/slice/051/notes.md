# SL-051 notes

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-24 · closed (done); IMP-099, ISS-009, IMP-040 resolved · fea3e818 (not promoted)

### Produced
- Design, plan and reviews: DEC-441..450 (accepted at reconcile); ADR-006; RV-289, RV-293, RV-294; commitment-ledger C-01..C-304; IMP-227 backlogged.
- PHASE-01..06: see the "PHASE-0N result" sections (commit ranges there).
- Audit: RV-298 (13 findings, all terminal; F-13 raised at reconcile); fix-now commits 07024d0b (F-2, F-3, F-6, F-10) and fea3e818 (F-13); RSK-006 body note (F-8).
- Reconcile: REV-056 (SPEC-001, SPEC-005, REQ-028, REQ-030, ADR-002, ADR-003, ADR-006); DEC-009 amendment; RSK-003, RSK-006 notes; IMP-040 corrected; 30 design-target selectors (F-7); RV-298 § Reconciliation Outcome.
- Minted: ISS-075 (test-name collisions).
- Friction observations: verify-vt keyword drift, postal send cap, landing ran the gate without perturb (2124272e); RV id collision across workspaces at audit (RV-297 held by SL-050's uncommitted audit; minted RV-298 past it with a placeholder directory).

### Learned
- mem.fact.tests.error-log-spans-integration-tests — absolute error counts need a fresh log or a delta.
- mem.fact.tests.with-fault-needs-qualified-symbol — a bare fault target never fires.
- mem.fact.sbcl.condition-printing-runs-user-code — amended at PHASE-01 (DEC-444's rendering rule).
- Existing mem_01a25ae3… (helper defined in two suites shadows until perturb) held true and was not enough on its own: ISS-075.
- F-13 (a kind set written twice drifted; the recording sink hid the session sink's type check): consciously not a memory. The fix makes it structural (FAILURE-KIND, one definition, checked at CALL-CONTAINED).
- The unit suite's varying check count is CHR-054, already open.

### Open
- IMP-227 — manage-step containment, waiting for evidence.
- ISS-075 — not this slice's.
- Promotion (`just promote`) is the user's.

## Further review passes
Written 2026-12-23, after RV-289 concluded. No further design pass is needed.
RV-289 covered all twelve sections and ADR-006. Every section edited during
the pass was edited to fix one of its findings, and the critic verified each
fix against the edited text before concluding. A further pass would probe
what a design review cannot settle: the interrupt masking around the commit
(sec-2), the cost of reading the image per unit (DEC-443 item 7), and the
slot coverage check (sec-3). Those belong to the plan's criteria and the
audit.

## Plan-time audit: callers of FRESH-PLAN and DISPLAY-PLAN
Design sec-7 asks the plan to audit the callers it does not name (RV-289
F-5; RV-293 F-2). Grep of src/ on 2026-12-23, with each caller's caller:

- `src/wm/drag.lisp:210,216` install-drag: named in sec-7 (inside a unit,
  or a bar press's unit).
- `src/wm/membership.lisp:193` lift-box, `:372` leaving-box: named. Reached
  from toggle-floating-in-context, float-from-embed, move-window-to-context
  and tiers.lisp's sendable-box/check-sendable; those are reached only from
  commands (toggle-selection-floating, transfer-window, send-to-overlay,
  send-selection-to-pad). Inside a unit.
- `src/commands/commands.lisp:807` neighbour-on (from the focus and group
  commands), `:922` reach (a command): inside a unit.
- `src/commands/queries.lisp:327` the `plan` query: runs through the
  socket's call-in-wm, so inside a unit. Behaviour change: a query whose
  evaluation fails now answers `failed` instead of an empty plan.

No caller sits outside a unit, a manage step or the two fallback loops.
PHASE-06/EX-3 re-runs this grep on its tree and confirms it still holds.

## Plan-time inventory: tests that witness a retired behaviour (RV-294 F-2)

Made 2026-12-23 by reading t/ and each producer (a Sonnet subagent; seeds and
the semantic-risk rows re-read by the planner). Line numbers are as of that
date: the phase planner re-checks them. "Keep" means the test witnesses a real
WARNING that stays one: command refusals (`membership.lisp:283,344,572`,
`tiers.lisp:130-139`, `model/control.lisp:15`), exit_session unsupported
(`wm.lisp:508`), seat v<2 (`bindings.lisp:196`), strip and accordion
(`wm.lisp:984`, `animation.lisp:218`), `keymaps.lisp:57`. `warnings-from` and
`command-warnings` (t/fixtures/wm.lisp:795,807) stay as that channel; a
sibling reads the sink.

Moved producers: `mailbox.lisp:25` and `bindings.lisp:118` (PHASE-01),
`chrome.lisp:419` (PHASE-02), `cell.lisp:293` (PHASE-06).

### PHASE-01

- Helpers: `skipped-errors` (t/headless.lisp:1094) reads every log entry;
  it becomes kind-aware (`:skipped`), with a sibling for `:contained`.
  Callers: arrangement, bindings:53, chrome-headless:1129,1148,
  modes-headless:231-234,275. `requests-sent` records the sink as
  `(:contained label type)` (EX-8). `harness-defect` (t/properties.lisp:3262,
  test :3783) finds a failed command by `(:warning … " failed: ")`: it reads
  `:contained` records (extended in PHASE-02 and PHASE-06).
  `signalling-warnings` (t/restore.lisp:23) and its users (:155, :1435,
  :1446, :2138, :2154): the outer signalling WARNING handler, the adversary
  against an escaping report, becomes a failing sink or stream (VT-2).
  `manage-recorded`'s storage-condition `unwound-p` (t/fixtures/publish.lisp:44-56),
  `exhausting-item` (t/restore.lisp:38).
- Warning channel: t/mailbox.lisp:12 (seed), :126 (redo as a failing sink),
  :159 (drop the vacuous muffle); t/seat.lisp:262, :273 (report text),
  :455, :693 (null warnings no longer witness: pair with QUIET-P or a sink
  count), :1428-1541 (`kinds` lists `:warning` → `:contained`);
  t/restore.lisp:147, :1428, :1441, :2149 (keep their behavioural lines);
  t/restore.lisp:192-237 (six tests of `report-guarded`/`call-guarded`, both
  removed: re-aim at CALL-CONTAINED and the sink, keeping failing report,
  runaway report, failing stream, no warning signalled, storage condition).
- Error log: t/bindings.lisp:42-53 (seed; one `:contained` entry, the caller
  still gets the STORAGE-CONDITION), :30; t/modes-headless.lisp:275 (no
  `:skipped` entry). t/modes-headless.lisp:231 and t/arrangement.lisp:225-259
  filter injected errors: they need the kind filter.
- Serious condition escaping the drain: t/mailbox.lisp:86 (seed); planned
  in EX-6: t/restore.lisp:44, :2601. Not planned until now, same family
  (each posts `recurse-forever`): t/restore.lisp:60, :73, :568, :599-625,
  :763 (with :848, :852), :1025, :1033.
- Report-line text (the sink's line comes from condition-report):
  t/restore.lisp:1335, :1418, :2155-2160; t/pads.lisp:1703; t/ticker.lisp
  ~197-215, :330; t/subscribers.lisp:116-190; t/init-file.lisp:35, :108
  (the condition's text, which condition-report keeps); t/slynk.lisp ~27.

### PHASE-02

- `contained-p` (t/chrome-applier.lisp:579, 11 callers: :628, 815, 835, 858,
  877, 898, 925, 955, 977, 1000, 1056) counts `(:contained …)` records and
  keeps its no-`:error`, no-`:manage-dirty` clauses. `warning-names-p` at
  :629, :816 → the record names operation and key (the helper stays for
  commands.lisp:1607, context.lisp:1225,1243).
- t/chrome-headless.lisp:1065 `settling-swap`, :1113 `chrome-warnings`,
  :1122 `check-fault-contained`, :1144 `inject`, test :1172: count log
  entries of kind `:contained`; "no escape" reads `:skipped` only.
- t/motion.lisp:353 `motion-warnings`: its chrome exclusion becomes moot; keep.

### PHASE-04, PHASE-05

No existing test found asserting that an already-sent request survives a
failed unit. Unaffected: the `requests-sent :signals` tests
(layer-shell:64,273, workspaces:78, zoom:101, seat:1177-1198,
pads:1572,1602,1804). To check at PHASE-05: t/seat.lisp:273's leave-mode line
(VT-1's row); the claim-callback tests t/pads.lisp:1703, ~1790 (the callback's
own edits now roll back; the adoption is outside the unit); t/pads.lisp
2975-3235 only if `run-command` (a test fixture, t/fixtures/wm.lisp:776)
enters a unit.

### PHASE-06

- t/cell.lisp:460, :474 (replan warns) → the error leaves REPLAN, which has
  emptied the stored plan; :742 (one warning per shown cell → one
  `:contained` per shown cell); :538, :560, :1089, :1102 (evaluate-cell
  warns and is empty → it signals); :1196, :1233 (first form). :496 keeps.
- t/commands.lisp:918 (focus/group over a failing rule: now rolls back).
- t/commands.lisp:2514, t/zoom.lisp:884: fixture `(warnings-from (fresh-plan
  wm))` → it signals. The commands after it (focus-other-layer reads
  `wm-tiers`; focus-window; toggle-floating tiling a float, which does not
  reach `floated-box`) evaluate no plan, by reading: they keep their
  behaviour. If one now rolls back, stop and `/consult`: it would remove a
  recovery path from an unsendable float.
- t/control.lisp:2011 (plan query warns → answers failed), moved onto REPLY-FROM-WM: SERVED-ITEMS/SERVED-REPLY (t/fixtures/queries.lisp:20-52) bypass it. t/commands.lisp:918 likewise moves onto a unit boundary: IS-FOCUS-AFTER/IS-COMMAND-NOOP run the command outside any unit (RV-294 F-2 contest).
- `calls-named :warning` from arrange: t/seat.lisp:2244, t/tiers.lisp:237,
  :544, :567, t/drag-session.lisp:1471 (seed) → one `(:contained …)` per
  failed cell.
- t/properties.lisp:3451 docstring; `harness-defect` reads `:contained`.

## Implementation run (2026-12-23, super-orchestrator seat)

- **Where:** jj workspace `.worktrees/sl-051` (workspace name `sl-051`),
  based on `a733ff78` (holds SL-051's planning commits; local `main` was at
  `820a86b4`, behind them). All phase work and commits happen there. Commit
  by explicit path (`jj commit -m … <paths>`); never touch the default
  workspace or `.worktrees/sl-050`.
- **Runtime state:** phase sheets (`.doctrine/state/slice/051/phases/`) and
  `research/research.md` are gitignored; copied from the default workspace at
  start. The workspace's copies are the live ones.
- **Workers:** Claude subagents only (user ruling, this session): no quotient
  pi. Sonnet `capsule-worker` for implementation by default, Opus for
  judgement; every spawn states its reason.
- **Host gate:** `nix develop -c just gate` (test, luau-test, lint), from the
  workspace root. Integration/perturb: `nix develop -c just integration`,
  `nix develop -c just perturb`.
- **River runs are serialised with SL-050** (`.worktrees/sl-050`, Luau picker
  work): both slices' integration and perturb runs drive river, and an
  overlap makes timing-sensitive tests fail for the wrong reason. Before an
  integration or perturb run, check no other `orrery/integration` or
  `perturb-defaults` process is running (`pgrep -af 'perturb-defaults|orrery/integration'`);
  if one is, wait for it. `just gate` (no river) may run alongside.
- **Landing:** per phase, gate green, then move `main` to the phase's commit
  only if `main` is an ancestor of it (fast-forward; other sessions advance
  `main`). If it is not, rebase the workspace onto `main` first
  (`jj log -r "X- & ~::main"` empty before the rebase), rerun the gate, then
  move. Never move `stable`; the user runs `just promote`.
- **Wire changes (PHASE-01):** a failed call answers "failed" for any serious
  condition; the skipped-errors query gains a `kind` field. Read, not tested,
  as having no effect on SL-050's picker.
- **Ids:** before minting any doctrine id, check the kind's max id across
  `heads(all())` (ids collide across jj workspaces).
- **Postal:** SL-050's seat is `orrery.79@3573979-1798008764` (user, 2026-12-23).
  Post a quiet message to it when a river run starts and finishes, and
  before moving `main`. Baseline gate green at `a733ff78` (fasl caches are
  keyed by checkout path, so gates in both workspaces don't collide).
- **Halt:** after PHASE-06's implementation; no audit.

### PHASE-01 result (2026-12-24)

- Commits f67dc4b11..e0bcde5a7 (five). Gate green (30225 checks, lint 0);
  `just integration` green twice (215 tests, 1598 checks).
- VA-1/VA-3 read by an independent Opus reviewer; its must-fix findings
  (sink set through symbol-value, a vacuous no-warning check, a "once" test
  with remove-duplicates, a query test that could not tell stored from
  re-rendered) fixed in e0bcde5a7.
- Residuals for audit: a runaway custom :report rendered during an outer
  stack-exhaustion unwind kills SBCL (test split, runaway case under the
  recording sink); the skip hook renders before any unwind; `*print-circle*`
  makes a custom :report run twice per render (two-pass printing).
- For PHASE-02: shared sink fixtures live in t/fixtures/requests.lisp
  (`contained-reports`, `reported-text`, `contained-in`, `failing-sink`,
  `skipped-errors`/`contained-errors`); `run-contained` takes a WHAT label;
  an item can no longer unwind MANAGE through a serious condition, use
  `unwinding-item` (t/fixtures/publish.lisp).

### PHASE-02 result (2026-12-24)

- Commits 6c1fb40c4 (chrome), 63b29f935 (bindings test isolation). Gate green
  (30249 checks, lint 0); `just integration` green on the rerun (215 tests,
  1594 checks); the first run failed FAILING-COMMAND-IS-CONTAINED on a
  "boom" another test left in the global error log.
- Red seen by the orchestrator: the five new chrome-applier tests run against
  the old chrome.lisp (and a non-containing raise loop) fail.
- VA-1 read by the orchestrator (no spawn): CONTAINED-P counts one :contained
  record and keeps its no-:error/no-:manage-dirty clauses; the two name checks
  use CONTAINED-NAMES-P (shares RECORD-NAMES-P with WARNING-NAMES-P); the
  headless kit counts :contained log entries, escape by :skipped; HARNESS-DEFECT
  unchanged (its " failed: " clause stays for evaluate-cell until PHASE-06).
- Residual for audit: the transfer's without-interrupts atomicity is read, not
  tested (only the end state is).

### PHASE-03 result (2026-12-24)

- Commits 9e14f643 (owned slots, image, coverage), c79bbf70 (CALL-ATOMICALLY,
  CALL-UNIT, fault fixture), e6509701 (own-global, DEFKEYMAP, failed restore),
  3b14120f (accessor naming). Gate green (30354 checks, lint 0); `just
  integration` green (215 tests, 1594 checks).
- Red seen per worker: coverage test against an emptied declaration; 14 rollback
  tests fail with the restore removed; VT-3's four tests before own-global; VT-4
  fails with the guard removed and with MANAGE not skipping the publish.
- VA-1 read by an independent Opus reviewer: every clause passes, no must/should
  fix; notes logged below.
- Cost (EX-8, VA-2; 1 seat, windows round-robin over contexts; SBCL timer,
  approximate at the large count):

  | counts | objects imaged | wm-image | restore-image | empty unit, commit / failed |
  |---|---|---|---|---|
  | 9 contexts, 10 windows (20000 iterations) | 34 | 1.45 us, 3797 B | 0.55 us, 0 B | 1.55 / 1.60 us |
  | 50 contexts, 300 windows (2000 iterations) | 406 | 12.0 us, 36264 B | 6.0 us, 0 B | 9.5 / 17.5 us |

- For PHASE-04: CALL-ATOMICALLY's scope struct holds IMAGE and GLOBALS; the
  effect phase goes after the LET of *scope* is left, inside WITHOUT-INTERRUPTS.
  VA-1 note 1: an interrupt deferred over the commit is delivered when
  WITHOUT-INTERRUPTS exits, still inside CALL-UNIT's CALL-CONTAINED, so a
  committed unit can be reported failed (state stays committed); the effect
  phase should state how it handles this. Fixtures: `with-fault`/`make-fault`/
  `is-fault-sound` and CALL-WITH-DEFINITIONS (`:wrapping`) in
  t/fixtures/faults.lisp; `call-in-wm-outcome` and `with-running-wm ... :may-abort`
  in t/fixtures/running-wm.lisp. Nothing in src/ opens a scope yet.

### PHASE-04 result (2026-12-24)

- Commits 9cb4109f (AT-COMMIT, the effect phase, request fixture), fdb2bc9f
  (the deferred sites, op_start's disposition). Gate green (30399 checks, lint
  0); `just integration` green (215 tests, 1594 checks).
- Red seen per worker: VT-1's seven tests fail against an AT-COMMIT that calls
  at once; VT-2's interrupt cases fail with the per-action WITH-LOCAL-INTERRUPTS
  and the drain removed (the committed unit reported as `(:contained "a unit"
  interactive-interrupt)`); the site witnesses and VT-4's failed-unit halves
  fail under the immediate AT-COMMIT; VT-3 fails under it and with the retire
  removed. VT-4's committed half is green either way (positive case).
- VA-1 note 1 of PHASE-03 fixed, not left a residual: the effect phase ends
  with a contained drain step (`:effect`, "draining interrupts at a commit"),
  so an interrupt pending since the commit is logged :effect and the caller
  sees the committed outcome (test with no actions). Residual: an interrupt
  arriving after the drain, in the instructions before WITHOUT-INTERRUPTS
  exits, still reaches CALL-UNIT's containment.
- For PHASE-05: `post-now` (src/session/session.lisp) is the plain internal
  post; record-init-file-load and release-restore-hold still call
  POST-TO-MANAGE (at once off the WM thread). `leave-interrupt-pending`
  (t/fixtures/faults.lisp) queues an interrupt across a commit without timing;
  `sent-in-scope-p` / `*calls-in-scope*` (t/fixtures/requests.lisp) tell calls
  made inside a scope. A failed op_start leaves WM-TILE-DRAG-SINCE-RENDER-P set
  (committed); the next sequence clears the :ending slot.

### PHASE-05 result (2026-12-24)

- Commits f4262cad (PHASE-03 fix: the fault fixture's FIRE-FAULT, replaced by
  chrome-headless's in the shared image, is TRIP-FAULT), c845c036 (posted item,
  press, call-in-wm, activation units; lifecycle posts plain; fixtures bind
  *wm*), d18a65e3 (chrome press, claim callback, drag release units), 3b3aee65
  (command oracle, t/fixtures/oracle.lisp), 91a31962 (BOUNDED-LINE press label;
  unwound-stop test). Gate green (30673 checks, lint 0); `just integration`
  green at 91a31962 (215 tests, 1594 checks; the first run at 3b3aee65 failed
  AN-UNWOUND-STOP-SEQUENCE-STILL-STOPS, adapted); `just perturb` all: pass at
  f4262cad and at 91a31962.
- Red seen per worker: each boundary's tests red with that CALL-UNIT replaced by
  CALL-CONTAINED (press target, post-to-manage item, call-in-wm, activation,
  chrome press, claim callback, drag release); VT-4's oracle rows red per
  boundary (12/35, 18/51, 14/35, 4/19 checks). The press label test red against
  the old label (5051 characters). Controls green before (one-shot leave fault,
  LAUNCH-INTO-PAD, subscriber, joins, non-unit thunk).
- VA-1 read by an independent Opus reviewer: pass on every item, no must-fix;
  the label should-fix done; notes in the Autonomy log for audit.
- Oracle limits: writes with no call between them (store-keymap's two sets,
  set-style's own-global and setf, enter-context's focus setf) are faulted as a
  block around the edit call; clipboard, claim-retry and remembered-float
  readers are unused (no row writes them); style publication is carried by a
  companion rename, the snapshot holds no style.
- For PHASE-06: every boundary is a unit, so a propagating evaluation failure
  rolls back. Unexported fault targets must be package-qualified
  ('orrery.wm::name) or with-fault interns a fresh symbol. Binding *wm* in the
  manage fixtures makes set-style and call-in-wm-if-running inside a test manage
  post and request a manage. `with-running-wm :global-style` runs the WM thread
  with no *style* binding of its own.

### PHASE-06 result (2026-12-24)

- Commits 9c70907a (EVALUATE-CELL loses its handler; ARRANGE and ADVANCE-FOLDS
  contain per cell; the warning's witnesses migrate), 4005ea49 (VA-3 review
  fixes). Gate green at 4005ea49 (30679 checks, lint 0); `just integration`
  green at 9c70907a and at 4005ea49 (216 tests, 1599 checks).
- Closure evidence (VA-2, POL-002): `just perturb` all: pass at 9c70907a and
  at 4005ea49 (logs in `.doctrine/state/slice/051/evidence/phase-06-*.log`).
- Red seen: VT-1's three t/cell.lisp tests against the old src (7 failed
  checks: no `:contained` record; with SHOWN-PLAN-INPUTS faulted the error left
  ARRANGE, the sequence ended `(:get-seat :error)`, the healthy cell was not
  replanned and the focus not sent). The rollback witness in t/commands.lisp red
  with the edit moved outside the unit (2 checks). VT-2 (integration) not run
  red: by reading, the old EVALUATE-CELL warned and FOCUS-RIGHT returned
  normally, so no condition reached the unit and the rename stayed.
- Caller audit (EX-3, VA-1), re-run by grep of src/ at 9c70907a, one line per
  caller; it still holds:
  - `src/wm/drag.lisp:227,233` install-drag: from start-drag, a binding in the
    press unit (`bindings.lisp:157`), and grab-bar in the bar press unit
    (`seat.lisp:520`). Inside a unit.
  - `src/wm/membership.lisp:193` lift-box, `:372` leaving-box: reached only
    from commands. Inside a unit.
  - `src/commands/commands.lisp:808` neighbour-on, `:923` reach: commands.
    Inside a unit.
  - `src/commands/queries.lisp:327` the `plan` query: inside call-in-wm's
    unit; answers `failed` (t/control.lisp
    `plan-replies-failed-when-evaluation-fails`).
  - `src/wm/wm.lisp:822` ARRANGE (per-cell CALL-CONTAINED, CLEAR-PLAN) and
    `:1070` REDRAWN-CELL under ADVANCE-FOLDS (fresh empty entry): the two loops.
  - `src/model/drop.lisp:380` hint-box calls SHOWN-PLAN under its own ERROR
    handler (design sec-4: preview, unchanged).
- VA-3 read by an independent Opus reviewer: pass on EX-5, VT-1, VT-2; two
  should-fixes (the rollback test could not see a rollback; three copies of
  move-float) and two notes (a pads check that could no longer fail; the fault
  run did not check it fired) fixed in 4005ea49.
- For audit: no shipped command edits before it evaluates a plan, so the
  rollback on a failed evaluation is witnessed by composing an edit and a
  command in one unit (t/commands.lisp, t/arrangement.lisp). The integration
  log shows "The function #:RULE is undefined" from arrange after
  WITH-RULE-FUNCTIONS exits while the WM still holds the rule (teardown, now
  contained and labelled).

## Audit (RV-298, 2026-12-24)

- Surface: `.worktrees/sl-051` at main f5d328f5. Gate, integration, perturb green there, on SL-052's re-pinned river (evidence `audit-f5d328f5-*.log`).
- Findings: F-1 aligned; F-2, F-3, F-6, F-10 fix-now; F-4, F-5, F-7 design-wrong (brief); F-8, F-9, F-11, F-12 tolerated.
- F-3, user ruling (this session): a CALL-UNIT inside an open scope joins it whole, containment included.
- Fixes, red then green: F-3 new t/scope.lisp test (red: the outer unit went on and committed); F-2 fold fallback at rest on its target, test reads CELL-FOLDED-PLAN (red under a stale-folds mutation); F-6 ISS-009 per condition over two stale shown cells (red with CALL-CONTAINED narrowed to ERROR); F-10 ASK/ASK-TABLE/ANSWERED-REPLY on one core in t/fixtures/queries.lisp. The stale-plan fixtures moved from t/cell.lisp to t/fixtures/plans.lisp.
- Evidence for the fix commit: `audit-fixes-{gate,integration,perturb}.log`.

## Autonomy log
- PHASE-01 · condition-report takes only the condition; its type fallback carries no step label, the sink line carries WHAT · sec-4 signature is (CONDITION); the label still reaches every report · decided
- PHASE-01 · signalling-warnings adversary swap moved from T3 to T4/T5, per producer · swapping before any producer reports to the sink would make those tests vacuous · decided
- PHASE-01 · no unit test that START sets and teardown resets the global sink; `just integration` is its check · needs the headless session · decided
- PHASE-01 · claim predicate moved to call-contained in T5 (forced by deleting call-guarded); T7 makes it judging (ERROR only) · keeps the gate green between tasks · decided
- PHASE-01 · `the-cleanup-survives-a-deep-report` now uses the recording sink: per the T5 worker, rendering a runaway custom :report in publish cleanup during a step's own stack-exhaustion unwind (guard page still down) kills SBCL. A consequence of DEC-444's amendment (custom :report is trusted, rendered by the sink), not a choice; the negative control no longer exercises rendering in that state · forced design drift, for audit; human to decide whether the sink should render type-only during an outer unwind · deferred
- PHASE-01 · `record-init-file-load` keeps its current post; the plain internal post C-222 names arrives with POST-TO-MANAGE's at-commit split (later phase) · no plain post exists yet to use · deferred
- PHASE-01 · RUN-CONTAINED takes a WHAT label; leave-for-stop contains its two steps by name · the report named a printed closure (`#<FUNCTION (LAMBDA () :IN CANCEL-EATING)>`), seen in the integration log · decided
- PHASE-01 · press-work builds its "<key> is bound to <target>" label on every press, unbounded, outside containment (Opus review F-6) · PHASE-05 rewrites this site as a CALL-UNIT; fix the label there · deferred
- PHASE-01 · the skip hook renders condition-report inside the debugger hook, before any unwind (review F-5); sec-4 keeps the hook "unchanged in shape"; condition-report's docstring narrowed to say so · for audit · deferred
- PHASE-01 · `the-cleanup-survives-a-deep-report` split per review: the deep-list case under the default sink (bounded render survives the outer stack-exhaustion unwind), the runaway :report under the recording sink as a named residual · keeps the control where it can hold · decided
- PHASE-02 · apply-chrome's label names the operation kind and the key's kind, not the key; raise and destroy labels are constant strings · a key holds window structures whose printing is unbounded, and labels are built for every operation, not only on failure · decided
- PHASE-02 · the headless fault kit no longer checks that the report names the operation · the error log stores the condition, not WHAT; the label reaches stderr only, and the unit tests check it (CONTAINED-NAMES-P) · decided
- PHASE-02 · call-in-wm-resignals-error and failing-command-is-contained (t/bindings.lisp, PHASE-01's) wrapped in WITH-SKIPPED-WM-ERRORS for a fresh error log · they counted the global log, which another test's contained "boom" reached under a different split order · decided
- PHASE-03 · cell minter E5, wm thread/mailbox/gate/motion-handoff/stopping/stop-re-requested/exit-requested E7, read-only wm-chrome still named E3 · sec-3 names these by tag wording (the minter, SL-049 stop machinery, exit latch, chrome) · decided
- PHASE-03 · a scope opens only on the WM thread via CHECK-WM-THREAD on opening (a WM with no thread passes) · enforces EX-3 without breaking hand-built test WMs · decided
- PHASE-03 · own-global is called in STORE-KEYMAP just before the write, not before UPDATE-KEYMAP's read; DEFKEYMAP goes through REGISTER-KEYMAP (no read) · reading first would make BIND on an unbound name stop signalling; the record is the same. A new name whose keys are invalid now stays unbound (was bound to an empty keymap) · decided
- PHASE-03 · a recorded unbound global is restored by writing sb-kernel:make-unbound-marker through (setf symbol-global-value) · makunbound would unbind the current dynamic binding · decided
- PHASE-03 · with-running-wm gains :may-abort; an aborted WM thread now fails a test unless allowed · join-thread's :default could not tell abort from hang · decided
- PHASE-03 · restore-or-end-thread reports, then sets the abort status (sec-2 lists status first) · call-contained reports before on-failure; only MANAGE's cleanup reads the status · decided
- PHASE-03 · window id is :read-only and exempt from coverage, yet RESTORE-WINDOW-ID writes it through slot-value during INSTALL-RESTORE on unadopted windows (VA-1 note 2) · lifecycle write, harmless; EX-1's premise is false for this slot · for audit · deferred
- PHASE-03 · a committed unit can be reported failed if an interrupt deferred over the commit is delivered at WITHOUT-INTERRUPTS' exit inside CALL-UNIT (VA-1 note 1) · effect-phase concern · for PHASE-04 · deferred
- PHASE-01 · user ruling (2026-12-24): the runaway custom `:report` rendered during a stack-exhaustion unwind is accepted as a residual; no type-only mechanism. Audit records it against RSK-006 · two coinciding bugs in a narrow window; the mechanism would need guard-page state SBCL 2.6.9 does not expose · decided (user)
- PHASE-04 · an interrupt deferred over the commit (PHASE-03 VA-1 note 1) is fixed by a contained drain step that ends the effect phase, not left a residual · sec-2 says the caller sees the committed outcome, never a failed unit; one handler per unit; residual: an interrupt after the drain · decided
- PHASE-04 · END-SESSION's already-stopping check moved inside its commit action · two STOPs in one unit, or a STOP after one already committed, still change nothing · decided
- PHASE-04 · VT-3's test_file fixed from t/drag.lisp to t/drag-session.lisp · t/drag.lisp is pure, the drag session fixtures live in drag-session · decided
- PHASE-04 · the failed op_start's op_end runs in its own CALL-CONTAINED inside the cleanup · a failing op_end is reported on its own and does not replace the op_start failure · decided
- PHASE-05 · VT keywords fixed in plan.toml to name what the tests contain: PHASE-01 VT-2, PHASE-02 VT-1, PHASE-03 VT-3/4/5, PHASE-04 VT-4 (tests unchanged) · verify-vt reported keyword misses for names the tests never used · decided
- PHASE-05 · perturb on main 86dbf870 failed nine SCOPE tests: t/fixtures/faults.lisp's FIRE-FAULT (PHASE-03) and t/chrome-headless.lisp's FIRE-FAULT share orrery/tests, so loading the integration suite replaced the fixture's; fixed by renaming to TRIP-FAULT (f4262cad); perturb all: pass after. Not a shipped-default dependence; `just gate` cannot see it (unit suite alone) · seat priority · decided
- PHASE-05 · PHASE-05 VT-1/2/3 test files moved from the plan's t/bindings.lisp, t/shutdown.lisp (integration suite) and t/drag.lisp (pure) to t/seat.lisp, t/scope.lisp and t/drag-session.lisp, keywords to the real test names · the behaviours are unit-testable (STD-005); the drag session fixtures live in drag-session · decided
- PHASE-05 · press-work's label bounded by BOUNDED-LINE, extracted from CONDITION-REPORT (same print bounds, never readably, cut to *report-length-limit*) · closes PHASE-01's deferral and VA-1's should-fix; one bounding rule for report text and labels · decided
- PHASE-05 · AN-UNWOUND-STOP-SEQUENCE-STILL-STOPS (t/shutdown.lisp) unwinds from a commit action after END-SESSION's mark · call-in-wm is a unit now, so its old unwind rolled the mark back (designed, PHASE-04 VT-4); the test keeps ISS-021's case, a marked stop whose sequence unwinds · decided
- PHASE-05 · the workspaces test helpers (workspaces-sent, bar-view, published-wm, request-activation) moved to t/fixtures/workspaces.lisp · the oracle rows reuse them; STD-003 · decided
- PHASE-05 · a second unit-suite name collision, FOCUSED-AFTER (t/pending-split.lisp, t/embeds.lisp), predates the slice · ISS-075 with a duplicate-definition check · deferred
- PHASE-05 · VA-1 notes for audit: a CALL-UNIT site reached inside an open scope joins it and loses its own rollback (no src path today; state as an invariant); a spawn that succeeded in a unit that then fails leaves its process (ADR-006 item 6); act-on-presses' failures are now contained per press, not ending the sequence; an interrupt between CALL-UNIT's return and call-in-wm's SETF reports a committed call unwound; SUBSCRIBE's queue close on a failed hand-over is read, not tested · for audit · deferred
- PHASE-06 · VT-2 composes a real edit (rename-current-context) and a real command (focus-right) in one call-in-wm unit · no shipped command edits before it evaluates a plan; toggle-floating does nothing on an empty plan · decided
- PHASE-06 · ADVANCE-FOLDS' fallback entry carries the cell's current plan as TARGET and no folds · the reuse branch applies next render only while the target is unchanged; never the stale entry · decided
- PHASE-06 · harness-defect's " failed: " warning clause dropped · no command warning with " failed: " remains in src/ (grep) · decided
- PHASE-06 · CLEAR-PLAN extracted (REPLAN, EXPECT-DEPARTURE, ARRANGE's fallback) and move-float promoted to t/fixtures/wm.lisp · one helper per idea (STD-003) · decided
- PHASE-06 · answered-reply (t/fixtures/queries.lisp) partly duplicates ask/ask-table, file-local in t/control-headless.lisp (VA-3 note 3) · moving them touches an integration file's load order; left for audit · deferred
- PHASE-06 · VT-2 red not run; argued by reading · a red integration run needs the old src on a shared river · decided
- PHASE-06 · postal cap (3 per turn) blocked the "perturb finished" notice and the notices for the second integration/perturb run; pgrep checks still preceded each run · the cap counts the whole sub-orchestrator run as one turn · decided
- PHASE-06 · VT-2 keywords fixed in plan.toml to the test name and `rename-current-context` (was `call-unit`) · the unit is entered through in-wm; the test never names call-unit (keywords match case-sensitively) · decided
