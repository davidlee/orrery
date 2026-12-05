# SL-010 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run rev 55), `plan.toml` (7 phases) and `commitment-ledger.toml`
(326 rows, 3 realisation variances at phase `plan`). Precedent: SL-009's
run (`.doctrine/slice/009/orchestration.md`, notes § Implementation run and
§ Autonomy log). This sketch reuses what worked there.

```
seat (super-orchestrator; human may be away)
  ├── C1  PHASE-01, PHASE-02  L1 decisions; seat history → occurrences   Sonnet tests, pi code + migration
  ├── C2  PHASE-03            contexts and the sequence                  Sonnet tests, pi code, pi review
  ├── C3  PHASE-04            memberships, adoption, orphans             Sonnet tests, pi code, pi review
  ├── C4  PHASE-05            commands and default keys                  Sonnet tests, pi code
  ├── C5  PHASE-06            property suite over contexts               Sonnet (Opus fallback), mutation checks
  └── C6  PHASE-07            headless river, REQ-023 timing, slice end  Sonnet, host integration
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: 01 → 07, serial.** plan.md § Sequencing forces 01 → 06. PHASE-06
and PHASE-07 could run in parallel (RV-043 F-8), but they stay serial so a
headless failure is about timing or river, not logic.

**Charter sizing.** C1 groups PHASE-01 (four small pure files) with
PHASE-02 (the largest mechanical change, ~45 src and ~220 test sites), so
one sub-orchestrator moves the history to occurrences end to end. If C1's
context is high after PHASE-01, it hands back and the seat charters
PHASE-02 alone. Every other phase is heavy enough to be a charter of its
own: each adds a test file's worth of design-transcribed cases.

## Standing facts for every charter

- **jj, not git.** Commit with `jj commit <paths> -m …`, by explicit path
  only. Never `git stash`, never `git checkout`, never a pathless commit.
  Code and `.doctrine/` go in separate commits. The `phases` folder is a
  link into the gitignored state tree: nothing to commit there.
- **Other writers.** Other sessions share this working copy. In SL-009's
  run another session committed IMP-031 into `src/wm/wm.lisp` and
  `src/packages.lisp` mid-phase, and an uncommitted user edit to
  `src/commands/commands.lisp` broke the build for a phase. Plan-wide rule
  (plan.toml header): before a phase first edits a file that carries the
  user's uncommitted edits, ask; never commit them. If the human is away,
  gate in a host copy of the tree with that file taken from the parent
  (SL-009's `.doctrine/state/slice/009/gatecopy.sh`, adapt the path), as
  SL-009 PHASE-02 did. Another writer in a file the phase owns is an
  interrupt; a committed, disjoint change that jj rebases cleanly is not.
- **Host gate.** After every phase: `just test`, `just lint` (0 warnings,
  layer check; POL-001), `just integration` (headless river),
  `just style-independence` (POL-002; required at the end, cheap
  throughout). Plain commands from the repo root; direnv supplies the tools.
  Latest counts (SL-009 PHASE-04 gate, parent f349d9aa): 3553 / 0 / 444 /
  pass. Re-baseline at PHASE-01/EN-3: a changed count from another slice is
  the new baseline.
- **Known noise.** `just test` prints one run-time compile warning
  (undefined `TEST-EXIT-RULE`, from a test's `defkeymap`); lint does not
  count it. ISS-008: lint can fail on a cold fasl cache; run it twice before
  diagnosing.
- **pi runs unit tests and lint, not integration or style-independence**
  (both hang in the jail). The sub-orchestrator runs those two on the host.
  No `jj` in the jail: pi never commits. pi's `/tmp` is private: hand it
  files inside the repo.
- **Cite file and function, never a line**, in sheets, briefs and notes.
- **Load order (RV-043 F-1).** `src/wm/context.lisp` loads after
  `seat.lisp`. Code in `wm.lisp`, `chrome.lisp` or `seat.lisp` must not call
  a context struct accessor: SBCL raises an inlining-dependency style warning
  and lint fails. Put that line in every PHASE-03 and PHASE-04 brief.
- **Test hooks (RV-043 F-2).** `place-in-context` is exported under
  orrery.wm's "test hooks" (the convention in `src/packages.lisp`'s header),
  so `step-wm` and `t/cell.lisp` keep symbol windows.
- **Exports.** Each new name is exported from its layer package. Only the
  user commands plus `current-context`, `find-context` and
  `context-new-window-policy` join the `ORRERY` facade (PHASE-05/EX-4).
  `t/layers.lisp` pins follow every change.
- **User values.** No test reads the default keymap or a default variable
  (STD-001): bind `*new-window-policy*` where it matters. Tests state
  behaviour, not shape (STD-002): no assertion on an occurrence's cons or a
  context's slots. One helper per idea in `t/fixtures/` (STD-003). Pure
  tests for decisions; e2e only for what nothing else covers. Write less
  code; no alias left for a removed name. Two-space indentation.
- **Ledger.** At each `/phase-plan`: run the staleness check
  (lib:reference/commitment-ledger.md § Refresh), then copy the phase's
  governing rows' quotes into the sheet. Ledger bookkeeping (variances, site
  changes, quote copying) goes to Sonnet; the sub-orchestrator decides what
  a variance is. Each realisation choice made in a phase is a variance row
  with `phase = "PHASE-NN"`.
- **Reviews.** RV-040 (design), RV-042 and RV-043 (plan) are concluded.
  RV-040 F-5 is a routed control; its criterion is PHASE-07/EX-4. Do not
  reopen them; new problems go to the Autonomy log or backlog.

## Per phase

Tier key: **pi** is `implement` or `judgement` via quotient; **S** is
Sonnet (`capsule-worker` with a model override); **O** is Opus. Each Claude
spawn logs its reason.

| phase | phase-plan | tests | code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|---|
| 01 pure decisions | pi `implement` drafts the sheet; sub-orch checks it against design § Focus history → Model layer and § Visibility | S: the Tier 1 cases of EX-7 in `t/lists.lisp`, `t/switch.lisp`, `t/plan.lisp`, and a focus-history test file | pi: the design gives `tidy-sequence` and `render-operations` verbatim; `mru-raise`, the history filters, `switch-drop`, `equal` in the switch; `render` passes LIVE | host gate; `verify-vt`; VA-1 mutations (`mru-raise` returning its argument; `tidy-sequence` dropping a blank current; a hide for a non-live plan entry) | sub-orch greps VA-1 | `history-raise` / `history-remove` must survive this phase (PHASE-02 removes them). `effective-history` must keep its meaning under `equal` |
| 02 occurrence history | S drafts (the call-site inventory is the subtle part: grep `seat-focus`, `seat-focus-history`, `previous-window`, `focus-window`, `forget-window`, `history-raise`, `history-remove` across src/ and t/) | S: the EX-8 behaviour tests (commit keeps other cells' entries; switch cycles one cell; `clear_focus` once; reap order) | pi, in three steps: (1) src (`seat.lisp`, `mode.lisp`, `wm.lisp`, `commands.lisp`, exports); (2) fixtures first (`focus-in-order`, `make-focused-seat`, one focus reader in `t/fixtures/wm.lisp`); (3) the remaining test sites, one quotient lane per batch of files, unit files before integration files | host gate incl. integration (the headless files call the readers); `verify-vt`; VA-1 greps | pi `judgement` over the t/ diff: every change adds a cell argument or swaps a removed name, and changes no expected value | a migration that silently changes what a test asserts → the review above, plus "t/ diff changes no literal expectation" in VA-1. `commands.lisp` may carry user edits (PHASE-02/EN-2). `send-focus` + `forget-sent-focus` interplay with layer surfaces: run `t/layer-shell.lisp` early |
| 03 contexts | S drafts | S: `t/context.lisp` cases of EX-10; the chrome-across-a-switch case in `t/chrome-applier.lisp`; the several-contexts helper in `t/fixtures/wm.lisp`; rewrites of the three `t/cell.lisp` minter tests to the new draw order | pi: `context.lisp` (struct, readers, tidy, enter, switch, name, remove), `wm.lisp` (slot, construction, manage order, reap over cells), `orrery.asd`, exports | host gate; `verify-vt`; VA-1 (only context.lisp writes the list; one shared precondition; REQ-008 test expectations written by hand) | pi `judgement`: the load-order rule (no context accessor outside context.lisp); `enter-context` and `remove-context` step order against design § Operations on contexts | the inlining style warning → load-order rule in the brief, lint twice. Selection voiding depends on `mru-raise` making a new list (design § The selection): a test pins it. Hidden cells keep stale plans: nothing must read them |
| 04 memberships | S drafts | S: EX-8 cases (hint and anchor per target cell; context policy; failed adoption retried; two seats with an overlay; move whose attach signals; selection void after attach elsewhere) and EX-9's A to B to A test with expectations written by hand | pi: `attachable-p`, `window-contexts`, `orphans`, `place-in-context`, `attach-to-context`, `detach-from-context`, `move-to-context`; `adopt-new-windows` clears `new-p` last; `adopt-window` deleted; `step-wm` and `t/cell.lisp` adopt helpers via `place-in-context` | host gate; `verify-vt`; VA-1 (A to B to A fails if render applies A's stored plan while B is current: run that mutation) | pi `judgement`: move's checks run before either cell changes; detach forgets the occurrence; no slot added to window or child | the rewritten SL-007 case (an adopt of a present window now changes nothing; PHASE-04/EX-4 names it). The failed-adoption test needs an unsupported policy: bind it, don't set a default |
| 05 commands | S drafts | S: EX-5 and EX-6 cases through the commands, including the mailbox-batch cases (closed-not-reaped, announced-not-adopted, two `switch-context` with new names in one batch); keys bound by the test, never read from `*root-keymap*` | pi: the command functions, `adjacent-context`, `last-context`, `*root-keymap*` rows, facade exports, README | host gate; `verify-vt`; VA-1 | sub-orch: no context slot read in commands.lisp except through find-context and L2; focus-next/previous and swap-next/previous still exported | user edits in `commands.lisp` (PHASE-05/EN-2: ask, or gate in a copy). The mailbox-batch tests depend on how the test WM drains the mailbox before reap and adopt: S reads `manage` and the existing mailbox tests first |
| 06 property suite | S drafts; the step generator design is the subtle part | S writes the steps and invariants; **O** only if S's suite is vacuous or flaky after one repair (reason: real judgement on generator design) | none in src/ expected; a failing invariant is a real bug → fix in the owning phase's file, logged | host gate; VA-1 seeded defects (invariants 1, 4, 5, 8) run in a scratch copy, nothing committed; each property asserts a positive trial count | pi `judgement`: every step calls the real entry point; steps draw indices when taken | a suite that passes vacuously → trial counts and the seeded defects. Real windows in open/close steps need proxies: reuse `make-test-wm`'s stand-ins and the request recorder, never real river |
| 07 headless, timing, end | S drafts | S: `t/context-headless.lisp` (switch, empty-context keyboard, timing with both control tests); the two timestamps in `t/headless.lisp` | pi: nothing expected in src/; S does the harness (host-only to run) | host gate + style-independence (POL-002, end of slice); `verify-vt` all phases; VA-1 (timing), VA-3 (exclusions over the slice's own commits) | pi `judgement`: VA-3's exclusion greps | **REQ-023 over 50 ms p95 is an interrupt** (design: goes back to the user, not tuned silently). A flaky timing test → widen the sample count, never the bound. VH-1 (REQ-022 by hand) is the human's: record it pending, as SL-009 did with its VH-1 |

## Charter notes for the seat

- **Slice status.** SL-010 is `ready`. Move it to `started` before C1.
- **PHASE-01 entry.** EN-2 needs SL-009's phases completed and its code in
  the parent: true at planning time (PHASE-04 landed, vpvozvln). EN-3's
  baseline is not yet recorded; C1 records it first.
- **SL-009's open items.** Its EX-12 waits on the human's VH-1, and its
  audit has not run. The user ruled: start anyway (Open, item 4).
- **Phase sheets.** Each phase runs `/phase-plan` just before it, then
  `/execute`: flip `in_progress` → TDD red/green/**refactor** → green →
  `completed`. A sub-orchestrator reads the test, not a keyword hit, and
  reads a Sonnet-written fixture before trusting its red (SL-008 friction).
- **VT gate.** `doctrine slice verify-vt 10` at each phase's end.
  UNATTRIBUTABLE or FAIL for a later phase's file is expected. A FAIL whose
  expectation holds one helper away stays a keyword variance for audit; do
  not add the keyword to a comment (SL-009 PHASE-04/VT-6).
- **Record delta.** Phase completion re-widens the recorded delta: run
  `doctrine slice record-delta 10` after `completed`.
- **Consult points** fire only when they occur: a phase that cannot end
  green after two attempts; a named function whose shape (not name) changed
  (returns to `/design`); REQ-023 over the bound; a test that can pass only
  by weakening a negative control. Every phase depends on the one before,
  so a parked phase ends the run: push a notification and write the morning
  report.
- **Deferred to reconcile**, not to the run: design § Code impact →
  Revisions at reconcile (ADR-004 §6, ADR-003, PRD-001, REQ-031, REQ-007,
  DEC-008, SPEC-001/002, CPT-001, RFC-001). Coverage of PRD-001's
  reachability invariant is recorded at audit.
- **Halt before audit.** After C6, write the morning report. The next steps
  are the human's VH-1 (REQ-022), then `/audit SL-010`.

## Open, for the seat to settle at preflight

1. Re-probe the quotient forms on the current tree: write form runs
   `just test` and `just lint` green; `just integration` and
   `just style-independence` host-only.
2. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`: both unset at planning
   (spawns run in the background; depth ok). Permission mode: check and log.
3. `jj st` at preflight: note what other sessions hold dirty.
4. Ordering with SL-009: **ruled 2026-12-05 by the user: start now.** SL-009's
   VH-1 and audit happen whenever. A chrome fault VH-1 finds later is fixed
   against SL-010's changes; if one lands mid-run in a file a phase owns,
   that is the "other writer" interrupt. Copy this ruling into notes
   § Implementation run.
5. Charters: **6, as sketched (user, 2026-12-05).**

## Run progress

(seat appends one entry per charter)
- **C1 (PHASE-01, PHASE-02)**: done. Code e152b1f5, 6fa32484; gate 3588/0/444/pass. 3 Sonnet spawns (EX-7 tests; PHASE-02 sheet + 218-site inventory; EX-8 tests), no Opus; pi ~$0.35. No escalations. Flags for audit: PHASE-02 record-delta forced to its single commit (default range caught foreign IMP-005 commits); ~12 tests rerouted to build seats inside a WM (no expectation changed) — sample at audit.
- **C2 (PHASE-03)**: done. Code 96f7c2ca; gate 3696/0/444/pass. 2 Sonnet spawns (sheet + 122 ledger rows; T1 tests), no Opus; pi ~$0.18. No escalations. Variances C-182 (`context-cells`), C-45 (`add-context` as sole appender; construction makes the only context directly), C-129 (`window-contexts` pulled forward from PHASE-04). Seat ruling for later charters: run `just style-independence` every phase — it alone loads the integration system and caught a test-helper name collision unit tests and lint missed.
- **C3 (PHASE-04)**: done. Code 58f7ad5b; gate 3786/0/444/pass. 1 Sonnet spawn, continued once (sheet + 67 ledger rows; T1 tests), no Opus; pi ~$0.11. No escalations. Variances C-128, C-133, C-134, C-139. `new-p`-cleared-last verified by reading only (no signalling request in tests) — note for audit. Seat ruling for later charters: after `rsync` into a scratch copy, touch sources before a mutation run (stale fasl).
- **C4 (PHASE-05)**: done. Code 8fca851d; gate 3919/0/444/pass. 1 Sonnet spawn, continued once (sheet + 63 ledger rows; EX-5/EX-6 tests), no Opus; pi ~$0.18. No escalations. Variances C-213, C-22 (`last-visited-context`). Flags for the human/audit: default keys checked only by VT keyword + VA-1 (STD-001); with focus/swap-next/previous unbound by default, a hidden overlay tab has no default key (design accepts; candidate backlog item).
- **C5 (PHASE-06)**: done. Code 46cbdfbc (t/ only); gate 3968/0/444/pass. 300 trials, 16 step kinds, 15 positive event counters; 4 seeded defects each fail their invariant. 1 Sonnet spawn, continued once (sheet + generator design; suite), no Opus; pi ~$0.05. No real bugs; no escalations. Variance C-263 (context steps in `take-world-step`). PHASE-06/VT-1 FAIL is a keyword variance (`remove-context` reached via `close-context`) — for audit.
- **C6 (PHASE-07)**: done; PHASE-07 completed with VH-1 (REQ-022) pending — the human's. Code 8806000e (t/ + orrery.asd); slice-end gate 3968/0/507/pass. REQ-023 orrery share p95 1.3 ms, N=30 (lower bound only, DEC-107); slow control rejected (p95 60.9 ms), no-op control rejected. VA-3 20/20. 1 Sonnet spawn, continued once, no Opus; pi ~$0.06. Audit flags: D3 (untimed return hop) has no variance row; timing test derives each context's windows from the tree after spawning; red by mutation only.
- **Run halted before audit** (seat, 2026-12-06). Next: the human's VH-1 (instructions in notes § Implementation run), then `/audit SL-010`.
