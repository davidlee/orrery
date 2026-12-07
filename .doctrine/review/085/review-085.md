# Review RV-085 — reconciliation of SL-017

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance. Surface: the primary working copy (jj line at ecd0d3bb
plus foreign uncommitted edits); SL-017's code is its 14 commits listed in
`.doctrine/state/slice/017/p12-sl017-commits.txt` plus fed5c9e1. Not
dispatched: no candidate branch.

Inputs read: notes.md § Harvest, § Implementation run, § Autonomy log;
orchestration.md § Run progress; design.md § Code impact and governance,
§ Applying a restore, § Degraded starts › The cases; the commitment ledger's
variance rows and its weak verdicts.

Lines of attack:

1. Path conformance: `doctrine slice conformance 17` against the recorded
   source deltas. Every undeclared path explained; none undelivered.
2. Code changed outside the design's § Code impact: each change named,
   behaviour-preserving, and mirrored in the design or justified.
3. Behaviour against design prose where the run flagged a tension
   (PHASE-07 F-5, PHASE-09's twin: interrupts as `serious-condition`).
4. Verification sufficiency: every VT passes (`slice verify-vt 17`), the
   negative controls the plan named were run, and no load-bearing commitment
   rests only on a vacuous test (minter seeding).
5. Open records carried by the run (QUE-010, RSK-013, CHR-027, ISS-021):
   each has an owner and a route; none is silently dropped.
6. Gate: a fresh host gate (`nix develop -c just test lint integration
   style-independence perturb`) at audit time; POL-001 (zero warnings),
   POL-002 (perturb green).
7. Reconcile's owed records: design § Records to change at reconcile and
   the plan variances C-418, C-340, C-348, C-243.

Invariants held: ADR-002 (WM thread owns state), ADR-003 (pure below, thin
appliers above), REQ-039 criteria 1-7, POL-001, POL-002, STD-001..003.

## Synthesis

**Closure story.** SL-017 delivers what REQ-039 asked: orrery restarted under
the same river session comes back with its contexts, names, MRU order, trees,
floating lists, membership and the primary seat's focus. Twelve phases landed
under /super-orchestrator (nine charters), every VT passes
(`doctrine slice verify-vt 17`: 26/26), the plan's negative controls were run
and restored byte-identical, and the user met PHASE-12/VH-1 by killing orrery
in the daily session (layout intact). The audit-time host gate, fresh
`nix develop`, before the fixes: unit 8235 / 0, lint 0, integration 1036 / 0,
style-independence pass, perturb 19 rows pass.

**What the audit found.** No blocker. One major (F-4): the design contradicted
itself on interrupts, and the code followed the listing, so a C-c or a timeout
during the restore's build or the file read would have set a good file aside
and lost the layout at the next restart. Fixed in the audit, on the user's
ruling: one model type, `restart-state-fault` (any serious condition but
`sb-sys:interactive-interrupt` and `sb-ext:timeout`), now bounds both handlers.
F-5's coverage gap is fixed with `restored-minter`, a pure function that
`start` now calls, tested with a generator that offers the saved ids first.
The rest is bookkeeping: a registry row rebound to SL-018's tip (F-1, fixed),
and a design index that lags behaviour-preserving changes the run recorded and
gated (F-2, F-3). QUE-010 is settled as a documented limit (F-6).

Fix evidence (F-4, F-5): red first. The interrupted build called
`on-restore-failed`, and `restored-minter` / `restart-state-fault` were
undefined. Then green: unit 8249 / 0, lint 0. Three controls, each restored
byte-identical by `cmp`: the build handler back to `serious-condition` gave
4 failed checks; a minter without `:issued` gave 1; the type without
`sb-ext:timeout` gave 1. Host gate after the fixes (fresh `nix develop`):
unit 8249 / 0 (5.4 s), lint 0 warnings, integration 1036 / 0 (78.9 s),
style-independence pass, perturb 19 rows pass.

**Standing risks.**
- RSK-013: river refuses a WM bind until it has handled the killed client's
  hang-up, so a restart within milliseconds of a crash can exit "river
  refused window management". The kill test retries; production does not.
  The user restarts by hand today.
- The read-side interrupt fix rests on a classification test and a code read.
  No deterministic seam interrupts a read of a regular file without a timer.
  The model reader catches `error` only, so it does not take interrupts.
- An interrupt now leaves the start (the read) or the sequence (the build)
  the way any interrupt does. It is no longer a fresh start. This is what the
  design prose intended.
- CHR-027: unit suite at 5.4-5.5 s (soft budget 5 s), integration at 78.7 s
  (soft 75 s). Both are reported, not failed.
- ISS-021 (a stop stranded by an unwind) is out of scope and unchanged.

**Tradeoffs consciously accepted.**
- The commitment ledger's weak verdicts (C-098, C-122, C-184, C-219, C-220,
  C-292) were accepted at plan review. Each is a stated invariant whose proof
  is a code read or the order of `main`, not a test.
- VH-1 was met by a kill instead of `(orrery:stop)`. The kill exercises the
  saver's mid-session write. The stop's final write is covered headless by
  PHASE-11.
- The start's seeding wiring is still only smoke-tested at session level. The
  seeding itself is proved through `restored-minter`. `start` calls it in one
  line.

**Route through the system** (for a human reader): `main`
(src/session/main.lisp) → `restart-store`, `read-restart-state`
(src/session/restart-state.lisp) → `start` with `:restore :hold` and
`restored-minter` (src/session/session.lisp) → `release-restore`, a mailbox
item, → `settle-restore` (`build-restore` then `install-restore`,
src/wm/restore.lisp) inside `manage` → `publish-state` in `manage`'s cleanup
→ the saver's subscriber → handoff → `write-restart-state`
(src/session/saver.lisp). Tests that bear on it: t/restore.lisp
(`a-restore-that-does-not-return-is-not-retried-or-published`, which now
includes an interrupted build), t/restart-headless.lisp
(`the-arrangement-survives-a-restart`) and t/session-script.lisp
(`a-kill-recovers-recent-state`).

## Reconciliation Brief

### Per-slice (direct edit)

1. **Selector registry** (F-2): `doctrine slice selector add` design-target
   for `src/session/runtime-files.lisp`, `src/wm/seat.lisp`,
   `t/commands.lisp`, `t/skipping.lisp`, `t/headless.lisp`,
   `t/control-headless.lisp`. This is what makes conformance clean; item 2 is
   its human mirror. Then `doctrine slice conformance 17`: undeclared 0.
2. **design.md § Code impact** (F-2, F-3, C-418): add rows for
   `src/session/runtime-files.lisp` (`given-string`, `runtime-directory-file`,
   `runtime-file-path`; C-418's load-cycle reason) and `src/wm/seat.lisp`
   (`replace-stored-history`, `sent-focus` `:restored`). Remove
   `runtime-file-path` from the session/restart-state.lisp row.
   cell.lisp row: `cell-holds-window-p` replaces `cell-holds-p` at every
   caller. restore.lisp row: add `say-guarded`. control.lisp row: add
   `path-directory-problem`, shared with `restart-store`. context.lisp row:
   `window-arrived` gains `:focus` too, and the existing `make-context` is the
   way to make a context with a given id, ordinal and cell. model rows: add
   `restored-minter`, `restart-state-fault`, and the export of
   `clean-line-text` (F-4, F-5).
3. **commitment-ledger.toml** (F-3): append a realisation variance for the
   commitment quoting the context.lisp row (C-415): PHASE-07/EX-4's
   `add-context :id :ordinal` was not made; `make-context` is used, basis
   PHASE-07 autonomy log.
4. **design.md § Applying a restore** (F-4): the `settle-restore` listing's
   handler type becomes `restart-state-fault`. In the "Only the build can
   fail cleanly" paragraph, say that an interrupt is not a failed build: it
   leaves `:applying`, as the next paragraph already says.
   **§ Degraded starts › The cases**: the unreadable row reads "any other
   serious condition but an interrupt". The interrupted row also names an
   interrupt during the read: the start ends, and the file is kept and not
   marked. In "No file stops a start" (Order of the checks), add "but an
   interrupt". In § Refinements, change the DEC-199 row to "any
   `restart-state-fault` while reading".
5. **design.md § What `main` does / § The cases** (F-5): `start` seeds the
   minter through `restored-minter`.
6. **design.md § Subscribing and § The publish point › Invariants** (F-6,
   QUE-010 (a)): subscribers must not exit nonlocally. One that does skips the
   later subscribers and the publish. While a step's error unwinds the
   sequence, the throw replaces that error and its report is lost. A
   documented limit.
7. **design.md, the plan variances** (C-340, C-348, C-243): § The cases'
   build-signals row says the WM reports the condition's type and the saver's
   set-aside report names the `.bad` path (C-340). § Order of the checks says
   the handler spans from the lstat, not from the open (C-348).
   § What `main` does says `read-restart-state` takes a set-aside function and
   `main` passes `saver-set-aside` (C-243).

### Governance/spec (REV)

These are the design's § Records to change at reconcile, plus F-4 and F-6:

- ADR-002, REQ-027, SPEC-001 § Concerns: name the shared objects (mailbox,
  gate, reply coordination, the handoff of immutable values, the saver's
  set-aside mark).
- SPEC-001 § Manage sequence: `settle-restore` at the start, `drain`, the
  condition on adoption, the drain's request after an abnormal item exit
  with items queued, `publish-state` at every sequence's exit. Add the
  subscriber contract including "no nonlocal exit" (F-6).
- SPEC-001 § Startup and shutdown: the read, the hold and its release, the
  saver's stop. An interrupt during the read ends the start and keeps the
  file (F-4).
- DEC-173: its "feed broadcasts from the write funnel" consequence is
  superseded by DEC-196.
- DEC-085, DEC-090: ids now cross a process boundary; the state file is a
  second holder of the id format.
- DEC-193..DEC-203: the design's § Refinements rows as notes, incl. the
  DEC-195/DEC-200 notes (the release is a mailbox item that applies the
  restore; matched windows greeted; windows new since the gap adopted
  without focus). The DEC-199 note says `restart-state-fault`, not "any
  serious-condition" (F-4).
- DEC-196: DEC-204 replaces "never in stop phases".
- PRD-001 § 6 Startup and Failure: the restore step and its degraded cases.
- IMP-008: subscribe to `publish-state`; build no seam of its own.
- REQ-039: status, with coverage evidence (VT 26/26; VH-1 met 2026-12-08).
- QUE-010: settle as (a), a documented limit, citing the user's ruling of
  2026-12-08 (knowledge settle, not a REV).

## Reconciliation Outcome

Reconciled 2026-12-08 on the user's "agreed" to the reconcile proposal.

### Direct edits applied
- Item 1 (F-2): six `design-target` selectors added (`src/session/runtime-files.lisp`, `src/wm/seat.lisp`, `t/commands.lisp`, `t/skipping.lisp`, `t/headless.lisp`, `t/control-headless.lisp`). `doctrine slice conformance 17`: undeclared 0, undelivered 0, conformant 47.
- Item 2 (F-2, F-3, C-418): design § Code impact. New rows for `src/session/runtime-files.lisp`, `src/wm/seat.lisp` and `src/model/control.lisp` (`clean-line-text` export). `runtime-file-path` removed from the session restart-state row. Cell, restore, control, context, model restart-state and session rows updated as the brief lists.
- Item 3 (F-3): commitment ledger, realisation variance on C-415 (`make-context`, not `add-context :id :ordinal`).
- Item 4 (F-4): `settle-restore` listing handles `restart-state-fault`. The type is defined in § Applying a restore. An interrupt is not a failed build. § What a failed restore leaves, § The cases (unreadable row), § Order of the checks and § Refinements DEC-199 now say `restart-state-fault`. **Variance from the brief:** the interrupted read is a separate row in § The cases, not part of the interrupted-restore row, because its columns differ. **Beyond the brief, same finding:** § The codec's two `serious-condition` passages (the reader paragraph and Decoding) now say `restart-state-fault`.
- Item 5 (F-5): § What `main` does: `start` seeds the minter through `restored-minter`.
- Item 6 (F-6): § Subscribing gains the no-nonlocal-exit bullet (a documented limit, QUE-010). § The publish point › Invariants narrows the containment guarantee to signalled failures.
- Item 7 (C-340, C-348, C-243): the build-signals row splits the report between the WM and the saver. The read handler spans from the `lstat`. The `start-restored` listing and the bullet pass a set-aside function.

### REVs completed
- REV-023 (`reconcile-sl-017`): done. ADR-002, REQ-027, SPEC-001 (§ The WM thread and the mailbox, § Manage sequence with the subscriber contract, § Startup and shutdown, § Shutdown, § Concerns) and PRD-001 § 6 Startup were modified by hand. REQ-039 auto-landed pending → active, with a VH coverage cell under SL-017 (VH-1, 2026-12-08). Rationale is in revision-023.md.

### Outside the REV (same approval; REV-021 precedent)
- Dated notes on DEC-085, DEC-090, DEC-173, DEC-193..DEC-195, DEC-197..DEC-200, DEC-202 and DEC-203. DEC-196 needed nothing new: its DEC-204 amendment and its design refinements were already recorded on 2026-12-07. DEC-201 has no refinement row.
- IMP-008: a § Reconciled note pointing it at `publish-state`.
- QUE-010: settled answered, option (a), on the user's ruling of 2026-12-08.

### Left open
- RSK-013, CHR-027 (unchanged; carried in notes § Harvest). ISS-021 is out of scope.

Reconcile pass complete. Next: /close.
