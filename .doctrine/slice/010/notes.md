# Notes SL-010: Contexts: named task workspaces; a window attaches to several

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · done (closed; IMP-003, IMP-025 resolved)

### Produced

- Decisions: DEC-091, DEC-093 to DEC-108.
- Backlog: IMP-049, IMP-050 (widened by DEC-107), IDE-011, IDE-012, IDE-013.
  Fulfils IMP-003, IMP-025.
- Design locked: sec-01 to sec-10 attested by the user; RV-040 conducted.
  Scope reconciled (`slice-010.md`). 13 design-target selectors recorded.
- Plan: `plan.toml` (PHASE-01 to PHASE-07), `plan.md`, `commitment-ledger.toml`
  (326 rows; 3 realisation variances at phase `plan`: RV-043 F-1 on C-302,
  C-310; RV-043 F-2 on C-135). RV-040 F-5 transcribed onto PHASE-07/EX-4
  (transcription checked by RV-042's raiser).
- Plan reviews: RV-042 (commitments, 6 findings), RV-043 (sequencing, 8
  findings, 1 blocker): all fix-now, all verified; RV-043 F-2 contested once
  and fixed.

### Learned

- DEC-104 amends DEC-096, DEC-097, DEC-099, DEC-101, DEC-102, DEC-103;
  DEC-106 amends DEC-095's consequence. Read each with what it amends.
- river: `hide` is idempotent and hides decorations; `clear_focus` exists
  (protocol XML). `send-focus` sends nothing on a nil focus today.
- `t/fixtures/requests.lisp` (`requests-sent`) is the request seam ADR-003
  said was missing.
- SL-007 has landed: `reorder-window` and `*new-window-policy*` are in the
  code. SL-009 is not built; the design relies on its locked design.
- The seat focus readers are called with a seat alone at about 15 sites in
  `src/` and 115 in `t/`; the design gives each a cell argument.
- `policy-position` uses `ecase`: an unsupported policy signals. Adoption
  must clear `new-p` last so a failed adoption is retried (RV-040 F-8).
- SBCL raises an inlining-dependency style warning for a struct accessor
  compiled before its defstruct; lint counts it. `context.lisp` loads after
  `wm.lisp`, so the WM's context readers live in `context.lisp` (RV-043 F-1).
- The test-call-site count for the seat readers is ~220 in 15 files, not 115
  (RV-043 F-4); PHASE-02 migrates fixtures first.
- `src/packages.lisp` has a "test hooks" export convention; `place-in-context`
  uses it so SL-007's symbol-window stepped WM survives (RV-043 F-2).

### Open

- PRD-001 OQ-1 (IDE-013). QUE-002 (picker, pull-attach by key).
- REQ-023: this slice claims orrery's share only (DEC-107); IMP-050 owns
  the rest.
- Phases 01-07 implemented (code e152b1f5, 6fa32484, 96f7c2ca, 58f7ad5b,
  8fca851d, 46cbdfbc, 8806000e); RV-040 F-5's controls ran at PHASE-07
  (evidence in § Implementation run). For audit: PHASE-06/VT-1 keyword
  variance; ledger variances per phase in § Implementation run.
- PHASE-07/EX-5: VH-1 passed (2026-12-06).
- Audit: RV-046 (2026-12-07). 3 design-wrong (F-2 design.md, F-3 governance
  revisions + REQ-006/007/008 status, F-4 DEC-011 keymap / CHR-018) routed to
  reconcile via its Reconciliation Brief; F-1, F-6, F-7 tolerated; F-5 records
  PRD-001 reachability coverage (C-169). `verify-vt 10` keeps 4 keyword FAILs
  by design (F-1).
- Reconciled 2026-12-07: design.md (F-2), REV-017 done (F-3: ADR-004, ADR-003,
  PRD-001, REQ-006/007/031, SPEC-001, PRD-002; REQ-006/007 active, REQ-008
  in-progress), CPT-001, DEC-008/DEC-011 notes, CHR-018 resolved (F-4).
- Closed 2026-12-07: `just perturb` 19/19 pass (POL-002); IMP-003, IMP-025
  resolved; memory mem.pattern.doctrine.verify-vt-drift-after-later-slices.
- Reconcile-time revisions: the design's "Revisions at reconcile" list.

## Design triage (2026-12-05, exploring)

Design run `dr-01a24531-88af-7a20-b1c1-5310837b7339`. The map: `doctrine design tree SL-010`.

### Constraining governance

- ADR-005: cell matrix; a window at most once per cell; one current context,
  read through one accessor; a window in no cell stays alive.
- ADR-004 §5, §6: focus memory derived from history; the applier reads the
  stored plan only. Tension with switching: see inq-2.
- ADR-003: decisions pure in L1, L2 thin. Its revisit trigger fires here:
  "reassess the strict functional core when IMP-003 starts" (inq-11).
- PRD-001 invariants: every window reachable (a context, a scratchpad, or an
  explicit "show orphaned windows" command); no client closed unasked; one
  context current. REQ-006/007/008 acceptance; REQ-023 (switch in 50 ms p95).
- POL-001: zero warnings.
- SL-009's accepted decisions, read as inputs: DEC-084 (ids stamped by
  edit-tree), DEC-085 (one WM-owned minter, one namespace), DEC-086 (lookup
  derived, no registry), DEC-087 (mechanical container identity), DEC-088
  (bar key is the container id; a context switch destroys and creates bars).

### Evidence, not canon

- RFC-001 (open): recs. 1-3 are design inputs (child as occurrence record,
  minted context ids, the closed operation set).
- `research/research.md`: load-bear its ✓ rows only (X1 render cannot hide a
  cell it does not draw; X2 reap reaches one cell; X3 argen keeps focus order
  per cell; X4 OQ-2's governed escape hatch).

### Open questions (inquiry nodes)

- inq-1 context model and where it lives; inq-2 switching and hiding;
  inq-3 focus history scope; inq-4 memberships and the operation set;
  inq-5 OQ-2 close; inq-6 naming; inq-7 borrow; inq-8 per-occurrence state;
  inq-9 window lifecycle across cells; inq-10 commands and bindings;
  inq-11 verification and ADR-003's trigger; inq-12 coupling with SL-009 and
  SL-008, reconcile-time revisions.

### Risks

- Per-window against per-membership state sorted wrongly (ADR-005 § Negative).
  argen's instance: visibility kept on the window, so a shared window is
  hidden by another context's close.
- SL-009 is still in design (inq-4, inq-6, inq-7 open there); SL-008 and
  SL-007 change `seat-stored-history`, the selection and the test WM before
  this slice's code starts.
- No text entry exists; naming may pull in a prompt or wait on QUE-002.

### Assumptions

- One output: (seat, cell) and (seat, context) history scopes coincide until
  IMP-004.
- river's show/hide is enough to hide a non-current window.
- A new window joins the current context only.

## Inputs from docs/GLIVER-VS-ARGEN.md (user-supplied digest, 2026-12-05)

Evidence, not canon; ADR-005 and RFC-001 already cite the note. Sections that
bear: §5.1, §5.4, §5.11, §7.3, §8 (QUE-002, OQ-2, OQ-4). Carried into the
inquiries:

- inq-2: hide/show is a render operation derived from the plan, never state
  on the window (§5.11). Checked in argen: layout visibility is on the
  occurrence (`ContextWindow.zig:27`), but `hideAll` writes a render intent on
  the Window for a whole outgoing context (`ContextOutput.zig:521-527`); that
  per-window write is what hides a shared window. The digest and
  research.md's pitfall row each state half of this.
- inq-4 / inq-5: the reachability mechanism for a window in no context is
  unbuilt and unrequired (PRD-001 §4 invariant, §6 "reported to the user"; no
  REQ, backlog item or code). If this slice creates the detached state it
  must ship a testable way back (a command), or escalate. Policy for OQ-2 is
  separate from that mechanism.
- inq-6: argen's split as a v1 default: switch by name through a picker over
  the existing list; create and rename from Lisp only.
- inq-8: argen keeps mode, layout_index, label_group and floating_rect on the
  occurrence; wrongly sorted state is silent and the property suite cannot
  see it: a reason to decide now.
- Follow-up, not designed here: session-scoped ids do not survive a restart
  (PRD-001 OQ-3; DEC-085).
- Superseded: the note's §8 "one stored rectangle per window as cache"
  (ADR-004).

## Inquiry notes

- 2026-12-05, user: `attach-orphans` (DEC-096) discharges the PRD-001
  invariant at `spec-001.md:118` (every window reachable "in some context, as
  a scratchpad, or by an explicit 'show orphaned windows' command"). Record
  the coverage at audit; the property test is its verifier.

## Coupling and reconcile-time revisions (inq-12, confirmed 2026-12-05)

Relied on from SL-009 (design locked): one WM minter and namespace (DEC-085);
`make-cell` needs a minter and stamps its root; lookup without a registry
(DEC-086); a bar's key is its container id (DEC-088).

Not yet implemented, named in their final form: SL-008's selection validity
(DEC-083; unchanged, eq on the seat's full stored list); SL-007 PHASE-10's
stepped test WM; SL-007's rename `*new-window-position*` → `*new-window-policy*`.

Revise at reconcile:

- ADR-004 §6: the applier reads the plan and the live window list (DEC-094).
- ADR-003 § Negative: the sentence on whole-WM simulation tests (DEC-102).
- PRD-001: OQ-2 answered (DEC-098); REQ-006 "create" and "returns to the
  context current before the last switch" (DEC-099, the inq-15 decision);
  REQ-007 "from another context" (DEC-103); §7 "against headless river".
- DEC-008's note; SPEC-002 glossary "focus history: one per seat" (DEC-095).
- SPEC-001, SPEC-002, CPT-001: "one cell today" wording.
- RFC-001 rec. 1: DEC-100's wording.

Governance accepted during the design: POL-002, STD-001, STD-002, STD-003.

## Drafting proposals (superseded 2026-12-05)

The first author's tier-4 proposals were weighed while drafting sec-03 to
sec-10. The design is the current account; where it differs (the pending
switch over occurrences, `equal` as the fixed comparison, `tidy-sequence` in
`lists.lisp`, the L2 operation names) the design holds.

## Further review (2026-12-05, after RV-040's repairs)

RV-040's pass is stale: the repairs to its seven findings changed seven
sections after it concluded. One further pass is needed: the raiser
re-verifies and concludes RV-040 again. It would probe:

- F-1, F-2 (blockers): the context and window eligibility gates. Can any
  retained designator or explicit window argument still reach a removed cell
  or a window whose proxies are destroyed?
- F-3: render's live contract. Does a dead window stay out of every render
  path, not only the hide loop?
- F-4: a secondary seat's attach. Can it focus a window the primary seat's
  plan hides?
- F-6: shared-window rings under the chrome applier.
- F-7, DEC-105: last-context reaches only visited contexts that still exist.

F-5 (routed control) stays answered past the lock; its criterion goes onto a
phase at /plan and is verified after `slice phases`.

No pass beyond RV-040's re-verification is planned. The slice scope was
reconciled with DEC-104 and DEC-105 in the same sitting.

## Implementation run

Seat: /super-orchestrator, 2026-12-05/06. Charters per `orchestration.md` (C1 PHASE-01+02, C2 PHASE-03, C3 PHASE-04, C4 PHASE-05, C5 PHASE-06, C6 PHASE-07). Main worktree, jj. Halt before audit.

- **Baseline at parent 4a74dcef** (host, = PHASE-01/EN-3 baseline): `just test` 3553 checks, 0 failures; `just lint` 0 warnings; `just integration` 444 checks, 0 failures; `just style-independence` pass. Same as SL-009's PHASE-04 gate.
- **Host gate command**: plain `just test`, `just lint`, `just integration`, `just style-independence` from the repo root (direnv supplies the tools).
- **pi forms** (re-probed): write form has sbcl, just, git (guarded), rg; no jj, no nix; root writable. It runs `just test` (3553, 0 fail) and `just lint` (0 warnings) green. **Sandbox-only**: `just integration` and `just style-independence` (headless river hangs in the jail): host only, run by the sub-orchestrator. Known noise: the `TEST-EXIT-RULE` run-time warning; ISS-008 (cold-cache lint: run twice).
- **Background tasks**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset, so spawns run in the background and wake the parent. **Spawn depth**: `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset (ok). Permission mode: auto, as in SL-009's run.
- **Other writers' dirty paths at start** (never commit, edit or revert): `.doctrine/observations/records/b3/…`, `…/e4/…`, `.doctrine/review/031/review-031.toml`. `src/` and `t/` clean.
- **Operator inputs**: none needed.
- **User rulings (2026-12-05)**: start now, before SL-009's VH-1 and audit; 6 charters. Update from the user mid-preflight: SL-009 has since passed VH-1 and is in reconcile, so the ordering question is moot. A fix landing from SL-009's reconcile in a file a phase owns is still the "other writer" interrupt.
- **User constraints**: pi for directed implementation; Sonnet for tests transcribed from the design and ledger bookkeeping; Opus only for real judgement, each spawn with a reason. Cite file and function, never a line. PHASE-07/VH-1 (REQ-022 by hand) is the human's: record it pending. REQ-023 over 50 ms p95 is an interrupt.
- **PHASE-01 completed** (C1, code xkpprxnv e152b1f5). Gate: `just test` 3588/0 (+35), `just lint` 0 warnings, `just integration` 444/0, `just style-independence` pass. `verify-vt` PHASE-01 VT-1..7 PASS. VA-1: every EX-7 case has a test; mutations in scratch copies each turn the suite red (`mru-raise` returning its argument when the item is first: 2 fail; `tidy-sequence` dropping a blank current: 1; `render-operations` hiding every live window: 3; filtering the plan by LIVE: 16); no `eq` in `src/model/switch.lisp`; `focus-history.lisp` reads no cell. Ledger staleness check: design.md unchanged since the ledger's commit, 0 quotes missing. Runs: Sonnet tests (red, 15 tests; one weak render assertion tightened by C1); pi `implement` code ($0.04, 25 requests, green first pass). `t/layers.lisp` needed no pin change: it pins only the `ORRERY` facade, and the new names are orrery.model exports.

- **PHASE-02 completed** (C1, code ytstrpku 6fa32484; delta recorded as that one commit with `--force`: the default range would have swept in two foreign IMP-005 doctrine commits). Gate: `just test` 3588/0 (net 0: +5 EX-8/remember-window tests, −3 tests of the removed `history-raise`/`history-remove`, check counts shifted), `just lint` 0 warnings, `just integration` 444/0, `just style-independence` pass. `verify-vt` PHASE-01 VT-1..7 and PHASE-02 VT-1..4 PASS. VA-1: `forget-window`, `history-raise`, `history-remove` absent from src/ and t/ (one test name contains the substring); every reader/`focus-window` call passes a cell (lint 0, so no arity mismatch); `current-cell` in seat.lisp only in `send-focus`, which takes the WM; `reap-closed-windows` calls `forget-occurrences` before the node/window destroys. Negative controls in scratch copies: `send-focus` without clear_focus fails `clear-focus-is-sent-once-when-the-last-window-is-reaped`; committing only the committed cell's occurrences fails `committing-a-switch-keeps-every-other-cells-history`; forgetting after the proxy destroys failed nothing until C1 made the reap test record history state at `:destroy-node` (now fails). pi `judgement` review of the t/ diff: no literal expectation changed; vacuity check (a seat whose history is in `*bare-cell*` inside a WM reads no focus) found the cases the lanes had rerouted plus `t/chrome.lisp` `outline-wm`, which C1 fixed (`:focus '(c)`; the non-primary seat focuses in the WM's cell). Runs: Sonnet sheet + call-site inventory (218 t/ sites, 15 files); Sonnet EX-8 tests (4); pi `implement` step 1 src+fixtures ($0.07), lanes A seat ($0.11), B selection/focus-history/chrome/switch ($0.04), C cell/commands/layer-shell/properties ($0.07), D integration files ($0.02); pi `judgement` review. pi total ≈ $0.35 incl. PHASE-01.

- **PHASE-03 completed** (C2, code zxxqnqtz 96f7c2ca; delta recorded as that one commit with `--commit --force`: the default range caught a foreign IMP-005 doctrine commit). Gate: `just test` 3696/0 (+108 checks: 19 context tests, the chrome-across-a-switch test, minter tests at the new draws), `just lint` 0 warnings, `just integration` 444/0, `just style-independence` pass. `verify-vt` PHASE-01..03 all PASS. VA-1: `wm-contexts` written only in context.lisp (`add-context`, `tidy-contexts`, `enter-context`, `remove-context`); `initialize-instance :after` only calls `initialize-contexts`; one `check-context-member`, called by `switch-to-context`, `name-context`, `remove-context` and `enter-context`; src/model unchanged; no context accessor outside context.lisp; the REQ-008 test compares `cell-form`/`primary-focus` with literals; chrome.lisp unchanged. Negative controls in a scratch copy: `enter-context` without the per-seat raise fails the selection-void test; `manage` without `tidy-contexts` fails the reap-collects test (2); reap over the current cell only fails 6 (reap, REQ-031 plan, hidden-close selection, collection); a no-op membership check fails the removed-context test (6). Runs: Sonnet sheet + ledger (122 rows; staleness: design unchanged since 4c9c9ed8, 0 quotes missing); Sonnet T1 tests (red: 24 failures on undefined names and draws); pi `implement` src ($0.10, green but one chrome-applier assertion wrong: the switch's apply only unmaps, destroys come at `destroy-unmapped-chrome`; C2 fixed the test); pi `implement` helper move to t/fixtures/ ($0.05); pi `judgement` review ($0.03: all PASS, one low finding fixed). `style-independence` first failed: the new `live-chrome-keys (wm kind)` in t/chrome-applier.lisp redefined t/chrome-headless.lisp's `live-chrome-keys ()` when the integration system loads both; renamed `live-chrome-keys-of`. Ledger: 3 realisation variances at PHASE-03 (C-182 `context-cells`, C-45 `add-context`/`initialize-contexts`, C-129 `window-contexts` defined early).

- **PHASE-04 completed** (C3, code owpuvyyo 58f7ad5b; delta recorded as that one commit with `--commit --force`). Gate: `just test` 3786/0 (+90 checks: 21 membership/adoption/A-B-A tests in t/context.lisp, the rewritten property case), `just lint` 0 warnings, `just integration` 444/0, `just style-independence` pass. `verify-vt` PHASE-01..04 all PASS (05-07 FAIL/UNATTRIBUTABLE as expected). VA-1: `rg -i adopt-window src t` empty; `place-in-context` exported only under the test hooks, its src callers `attach-to-context` and `adopt-new-windows`; in `adopt-new-windows` the `new-p` write follows both requests (by reading: no test can observe it without a signalling request); no slot added to window or child over the slice (only `context` is a new defstruct). Negative controls in a scratch copy, each fails its tests: `render` reading the first context's plan while B is current (A to B to A test + 1); move detaching before attaching (2); detach forgetting every cell's occurrences (1, after strengthening the test: review finding); placement anchored on the current cell's focus (1); placement always focusing (2); `new-p` cleared before placement (6); adoption placing a window already in a cell (2). Runs: Sonnet sheet + ledger (67 rows; staleness: design unchanged since 4c9c9ed8, 0 PHASE-04 quotes missing); Sonnet T1 tests (red: 24 failures); C3 bound `*new-window-policy*` in two tests that read the default (STD-001) and added a plain move test; pi `implement` src + migration ($0.09, green first pass; it fixed a T1 property assertion that could not hold: a split with no focus sets no hint, so it added the sheet's `(:focus :nth 0)` step, no expected value changed); pi `judgement` review ($0.02): 1 high (detach test blind to the other cell's history: fixed), test gaps fixed (attach refusal test added; move test renamed), duplicated checks across move/attach/place accepted (each entry point guards itself, D1). Scratch-copy friction: `rsync -a` preserved source mtimes older than the mutated fasls, so ASDF loaded a stale mutant; `touch` the sources after syncing. Ledger: 4 realisation variances at PHASE-04 (C-128 `cell-holds-p`, C-134 check order + `check-attachable`, C-139 NIL seat, C-133 renames).

- **PHASE-05 completed** (C4, code utmluzru 8fca851d; delta recorded as that one commit with `--commit --force`: the default range caught a foreign IMP-005 doctrine commit). EN-2: `src/commands/commands.lisp` had no uncommitted edits at charter start, so nothing to ask. Gate: `just test` 3919/0 (+133 checks: 22 command tests in t/context.lisp § Commands), `just lint` 0 warnings, `just integration` 444/0, `just style-independence` pass. `verify-vt` PHASE-01..05 all PASS. VA-1: no test reads `*root-keymap*` (only the fixtures that bind it) or a default (each placement-asserting test binds `*new-window-policy*`); commands.lisp calls no context accessor, only `find-context` and orrery.wm functions, and wm/seat/chrome.lisp none; `focus-next`, `focus-previous`, `swap-next`, `swap-previous` still defined and exported (commands + facade); README key rows match EX-3. Negative controls in a scratch copy, each fails its tests (counts after T3): `last-visited-context` ignoring visited (4); `adjacent-context` wrapping (4); adjacency by recency order (6, before T3); no string path in `switch-context` (9); `move-window` as detach-then-attach (9, after the review's strengthening of the same-source test); `with-contexts` running its body on a NIL context (1); `move-to-next-context` attaching (2, before T3); `attach-window` with no seat (1, before T3). Runs: Sonnet sheet + ledger (63 rows; staleness: design unchanged since 72717491, only C-326 quotes RV-040 not design); Sonnet T1 tests (red: 24 tests, undefined functions and the facade pin, 0 other errors); pi `implement` src+keys+exports+README ($0.07, green first pass); pi `judgement` review ($0.05): 2 high (warning helper spelt four ways; same-source move test blind to detach-then-attach), 2 medium (two WM helpers for one idea; repeated resolve-and-stop in the commands), 4 low, all fixed; pi `implement` refactor ($0.06): `trailing-context` moved to orrery.wm and used by `remove-context` and `switch-context`; `with-contexts` macro; `contexts-wm` in t/fixtures/wm.lisp; `calls-named` and `warning-names-p` moved to t/fixtures/requests.lisp. Ledger: 2 realisation variances at PHASE-05 (C-213, C-22: `last-visited-context` in L2).

- **PHASE-06 completed** (C5, code qtsxorux 46cbdfbc; delta recorded as that one commit with `--commit --force`). Gate: `just test` 3968/0 (+49 checks: the context property, 10 checker tests with good and bad observations), `just lint` 0 warnings, `just integration` 444/0, `just style-independence` pass. `verify-vt` PHASE-01..05 all PASS; PHASE-06/VT-1 FAIL on keyword `remove-context` only: the suite reaches it through the `close-context` command (the real entry point), so the keyword is not added to a comment (SL-009 PHASE-04/VT-6 precedent) — keyword variance for audit. Suite: `the-context-invariants-hold-after-every-step` in t/properties.lisp, 300 trials of 1-4 opens then 0-40 steps (16 step kinds: river's window and closed handlers via `announce-through-river`/`report-closed-through-river`; every other step its command posted through `manage-after-posting`, then `rendered`); raw integers resolve modulo against the WM and the run's own live/closed record when the step is taken; ~0.2 s. 15 event counters each asserted positive (default seed: lowest orphans-attached 61, collections 103, removals-orphaning 102, refused-names 104, detaches-with-history 128). VA-1 seeded defects in scratch copies (sources touched after rsync), each fails the property at the intended invariant: `tidy-contexts` keeping blank middles → 4 (67 fails overall); `detach-from-context` without `forget-occurrences` → 5 (10); `render-operations` without the hide loop → 8 (23); `remove-context` dropping its sole-held windows from `wm-windows` → 1 (6). Every step calls the command or river handler (pi review's step table). Runs: Sonnet sheet + ledger (35 rows; staleness: design unchanged since b895b46, 0 PHASE-06 quotes missing), continued for the suite (green first pass on untouched src: no real bug found); pi `judgement` review ($0.05): 3 medium (`:two-names`/`:named-empty-kept` satisfied by seeded names alone; `:switches` reachable by close-context alone; the current cell read by list position) fixed by tying the events to their steps and adding `current-cell` to the observation; low: render now rejects a window both shown and hidden, invariant 7 checks render requests too (C5's own finding); unfalsifiable cell-count clause, nil-id exemption, stored-history-only (pending switch snapshot unchecked) and the command-not-key path accepted. Ledger: 1 realisation variance at PHASE-06 (C-263: `take-world-step` beside `step-wm`).

- **PHASE-07 completed, EX-5 pending VH-1** (C6, code vukrwmlu 8806000e, t/ and orrery.asd only; delta recorded as that one commit, `--start 8806000e^ --end 8806000e`: the default range caught two foreign RV-045 doctrine commits). The CLI accepted `completed` with VH-1 pending. Gate (host, after the commit's tree): `just test` 3968/0, `just lint` 0 warnings, `just integration` 507/0 (+63: t/context-headless.lisp), `just style-independence` pass (POL-002 default-perturbation run, slice end; VA-2). `verify-vt 10`: PHASE-01..05 and PHASE-07 all PASS; PHASE-06/VT-1 FAIL is the known keyword variance (`remove-context` via `close-context`). **REQ-023 evidence (EX-4, VA-1)**: `switch-timing-is-under-the-bound`: p95 = 1.3 ms (min 0.8, max 6.9) over N = 30 samples (10 rounds of three timed `next-context` hops 1→2→3→4), 20 foot windows in 4 populated contexts plus the trailing blank, chrome on (`chrome-test-style`); two earlier Sonnet runs gave p95 1.3 ms each. Interval: receipt of river's `pressed` for the test's `next-context` binding (a `:before` method on `river-xkb-binding-v1-pressed`) to after the `render_finish` send (`recording-request` stamps after the original call) of the first render bracket that shows exactly the incoming context's windows and hides the outgoing ones, monotonic clock in µs. This is orrery's share only, a lower bound on REQ-023's key-to-visible interval; it does not verify REQ-023 (DEC-107). No timing claim for the focus move (IMP-050). Controls, same harness with the candidate bound to F5: `timing-rejects-a-slow-switch` p95 60.9 ms (min 60.7) over 6 samples, rejected for p95 over the bound, and asserts min ≥ 60 ms; `timing-rejects-a-no-op-switch` failure "no render matched within 1 s after pressed for F5", 0 samples. Mutation (Sonnet, reverted): a matcher accepting any show/hide after the press turns the no-op control red (7 integration failures). VA-1 by reading (C6): expected sets are the windows the test spawned into each fresh context, read from the tree right after spawning and then installed by the test as that context's `share-h` root, never a plan; the start is at pressed receipt, before orrery posts the command (the slow control's 60.7 ms minimum confirms the sleep is inside); the finish is after the send; each control binds its candidate on F5 in place of `next-context` via the test's own keymap (`with-test-switcher`), and would pass vacuously only if the start were stamped after the command or the matcher accepted any render (pure matcher test `a-switch-render-shows-the-incoming-and-hides-the-outgoing` pins the latter). EX-1 `switch-hides-outgoing-shows-incoming` (two contexts, one shared window via `attach-window`); EX-2 `empty-context-takes-the-keyboard` (a recording foot window gets "a" and "c", not "b" typed in the empty context). VA-3 (pi `judgement`, $0.06, over e152b1f5, 6fa32484, 96f7c2ca, 58f7ad5b, 8fca851d, 46cbdfbc; C6 checked 8806000e: t/ and orrery.asd only): all 20 items PASS — every EX-6 exclusion; `src/wm/cell.lisp`, `src/wm/chrome.lisp`, `src/model/chrome.lisp` untouched (also empty over the range diff 4a74dcef..46cbdfbc); no test reads `*root-keymap*`; placement-dependent tests bind `*new-window-policy*` (the one unbound attach test asserts visibility, probed identical under three policies); no car/cdr on occurrences; no context slot accessor in t/ outside `context-names`/`context-ids`; one several-context builder. Spot-checked by C6 (`rg` over src/model, `*root-keymap*`, `add-context`). Runs: Sonnet sheet + ledger (34 PHASE-07 rows; staleness: design unchanged since 4f7e02e, 0 quotes missing; C-326 quotes RV-040), continued for T1/T2 (green first run; red shown by mutation); pi `judgement` VA-3 ($0.06).
- **VH-1 (REQ-022 by hand), pending: the human's.** No agent can pass it. To check: `just nested` (prints its WAYLAND_DISPLAY); in a SLY REPL from the repo root, `(asdf:load-system "orrery")`, `(orrery:start :display "wayland-1")` with the printed name. Spawn three foot windows (Super+Return); give the context a visible arrangement (e.g. Super+w until one container is `tabbed`, so a tab bar shows: chrome on). Super+Page Down to the next (blank) context; spawn two windows there and leave a different arrangement (e.g. side by side). Switch back and forth with Super+Page Up / Super+Page Down several times, watching each switch: **no frame may show a partial arrangement** — no overlapping windows, no gap where a window was, no tab bar or ring of the other context lingering. Then attach a window to both (in context 1, focus a window, Super+Ctrl+Page Down attaches it to the next context) and repeat the switches: the shared window must move to its place in the other arrangement in the same frame as the rest. Record "VH-1 passed/failed, date, what was seen" under this section; a failure goes back as a bug against the slice.
- PHASE-07/EX-5 (VH-1): **passed**, 2026-12-06. The human ran the manual look and replied "VH pass". Recorded by the seat on that reply.
- **Post-run, user-directed (2026-12-06)**: default keys for the four commands PHASE-05 unbound, so a hidden overlay tab is reachable again: Super+n / Super+p focus-next / focus-previous, Super+Shift+n / Super+Shift+p swap-next / swap-previous (`*root-keymap*`, README). Keys were free; the user will tune them. Gate after: `just test` 3985/0, `just lint` 0, `just integration` 514/0, `just style-independence` pass (counts rose from other sessions' IMP-005 commits). For audit: design said the user picks these keys later; this is that choice.

## Autonomy log

(sub-orchestrators append: phase · what · why · decided / deferred / escalated)
- PHASE-01 · Sonnet (capsule-worker) for the EX-7 tests · design-transcribed contract tests need close adherence · decided

- PHASE-02 · Sonnet (capsule-worker) for the sheet and call-site inventory, and for the EX-8 tests · precision-critical inventory of a ~250-site migration; design-transcribed tests · decided
- PHASE-02 · EX-8 tests written in parallel with the src step (disjoint files), red shown by negative controls afterwards rather than a red run first · saves a sequential round; the controls prove each test bites · decided
- PHASE-02 · deleted t/focus-history.lisp's tests of history-raise/history-remove (sheet item 7) · subjects removed; t/lists.lisp mru-raise and the history-drop tests cover the behaviour · decided
- PHASE-02 · added `remember-window-appends-an-absent-occurrence-and-keeps-the-focus` (t/seat.lisp) · EX-1 defines remember-window but no EX-8 case tested it; its first src caller is PHASE-04 · decided
- PHASE-02 · strengthened the EX-8 reap test to check seat histories at the first proxy destroy · the request list alone cannot observe forget-occurrences' place in reap's order · decided
- PHASE-02 · left `focus-seats-in-cell` local to t/commands.lisp (review: minor; single-seat callers could use make-test-wm :focus) · one file uses it; not worth a fixture now · decided
- PHASE-03 · Sonnet (capsule-worker) for the sheet + ledger rows, and for the T1 tests · precision-critical inventory and quote copying; design-transcribed contract tests · decided
- PHASE-03 · `context-cells (wm)` added, exported from orrery.wm (R1) · wm.lisp's reap may not call `context-cell` (load order) and tests must not read context slots; ledger variance on C-182 · decided
- PHASE-03 · `add-context (wm &optional cell)` the one writer that appends; construction via `initialize-contexts`; the fixture calls `add-context` (test hook) rather than writing the slot (R2, replacing the sheet's D2) · keeps VA-1's single writer true for t/ too; ledger variance on C-45 · decided
- PHASE-03 · `name-context` with "" or a non-string warns and changes nothing (R4) · EX-6 states only the valid domain; a warning matches the taken-name refusal · decided
- PHASE-03 · PHASE-04's `window-contexts` defined now (R5) · `remove-context`'s orphan count is the same question; one implementation; ledger variance on C-129 · decided
- PHASE-03 · case 15 (selection void after a close in a hidden context) closes the window without a switch back · the sheet's order would pass on the switch alone (case 14) · decided
- PHASE-03 · `enter-context` also runs the membership check (review F-4) · EX-5 says every operation taking a context checks · decided
- PHASE-03 · moved `sized-window`, `wm-with-minter`, `manage-sent`, `with-test-root`, `with-test-cancel-keys`, the outline helpers into t/fixtures/; `outline-wm` gained `:contexts` · STD-003: t/context.lisp reused them across files · decided
- PHASE-03 · chrome-applier switch test binds `*style*` to its own style around `select-parent` · the selection replans from `*style*` (STD-001) · decided
- PHASE-04 · Sonnet (capsule-worker) for the sheet + ledger rows, and (continued) for the T1 tests · precision-critical inventory and quote copying; design-transcribed contract tests incl. EX-9 by hand · decided
- PHASE-04 · D1-D6 + R1-R4 (sheet): check order membership then attachability; NIL seat tolerated; adopt-window renames everywhere; `adopted-window` and new `register-windows` in t/fixtures/wm.lisp; context policy set on the test's own context · plan states only the domain; ledger variances C-128/C-134/C-139/C-133 · decided
- PHASE-04 · accepted pi's added `(:focus :nth 0)` step in the EX-4 property block · Sonnet's block asserted a hint a split without focus never sets; no expected value changed · decided
- PHASE-04 · new-p-after-both-requests left to VA by reading, no test · observing it needs a request that signals; the plan routes it to VA-1 · decided
- PHASE-04 · ledger variances written by C3, not Sonnet · four rows; a spawn would cost more than the rows · decided
- PHASE-05 · Sonnet (capsule-worker) for the sheet + ledger rows, and (continued) for the T1 tests · precision-critical inventory and quote copying; design-transcribed contract tests incl. the mailbox-batch cases · decided
- PHASE-05 · D1 `last-visited-context (wm)` added to context.lisp, exported from orrery.wm · commands read no context slot and decide nothing; ledger variances C-213, C-22 · decided
- PHASE-05 · D2 `switch-context` names the trailing context then re-resolves, so a refused name (empty string) switches nothing · design states only the valid domain · decided
- PHASE-05 · D3 window commands with no focused window and none given do nothing silently (test pins it); an explicit unattachable window warns via the L2 gate · matches the existing focus commands; design's warning is for a window argument · decided
- PHASE-05 · D7 (an SL-010 fresh-image paragraph in the ORRERY docstring) declined · not in PHASE-05's EX; reconcile may take it · decided
- PHASE-05 · `trailing-context` moved from t/context.lisp into orrery.wm (exported, not in the facade); `with-contexts` macro in commands.lisp · review: one spelling of the trailing context across src and t; one resolve-and-stop form · decided
- PHASE-05 · `contexts-wm` (t/fixtures/wm.lisp), `calls-named`/`warning-names-p` moved from t/chrome-applier.lisp to t/fixtures/requests.lisp · STD-003, review finding · decided
- PHASE-06 · Sonnet (capsule-worker) for the sheet + ledger rows, and (continued) for the suite · the step generator design is the subtle part; quote copying needs adherence · decided
- PHASE-06 · D1 context steps in `take-world-step`/`run-world` beside `step-wm`, not inside it; ledger variance C-263 · they need real windows through river's handlers and the run's own live/closed record; step-wm's tree properties unchanged · decided
- PHASE-06 · D2 `context-names`/`context-ids` read `orrery.wm::context-name`/`context-id` once in t/fixtures/wm.lisp, no export · invariant 6 needs them; t/ precedent for `orrery.wm::`; no src change · decided
- PHASE-06 · close request recorded via the suite's own `*world-manage-requests*`, not a row in the shared `*manage-requests*` · other tests compare recorded lists · decided
- PHASE-06 · D6 no `close-window` step: invariant 7 is every close/destroy request names a window the suite reported closed · close-window asks river to close by design; the invariant guards context operations · decided
- PHASE-06 · D9 harness check (invariant 0): no recorded error and no " failed: " warning from `run-contained` · a command error is otherwise swallowed into a warning and the suite would pass vacuously · decided
- PHASE-06 · VT-1 keyword `remove-context` left absent (reached via `close-context`) · no keyword in comments (SL-009 precedent); keyword variance for audit · decided
- PHASE-06 · review fixes applied by C5 directly (events tied to their steps, `current-cell` observed, show∩hide rejected, invariant 7 over render requests) · smaller than a brief · decided
- PHASE-07 · Sonnet (capsule-worker) for the sheet + ledger rows, and (continued) for the headless tests and timing harness · the two timestamps and both negative controls are transcribed from the design and RV-040 F-5; a vacuous control is the main risk · decided
- PHASE-07 · D3 each round times three `next-context` hops (1→2→3→4) and returns 4→1 untimed by a test command `to-first-context` (matched, not timed) · `next-context` does not wrap and the sequence ends in a trailing blank; the design times "a context switch", not a wrap · decided
- PHASE-07 · monotonic clock in µs (`now-microseconds`, `sb-unix:clock-gettime`) instead of `get-internal-real-time` · the latter ticks about once a millisecond here, too coarse for a ~1 ms interval; bound unchanged · decided
- PHASE-07 · D4 `chrome-test-style` moved verbatim to t/fixtures/styles.lisp · shared by chrome-headless and context-headless (STD-003) · decided
- PHASE-07 · red shown by mutation (matcher accepting any render turns the no-op control red) rather than a red-first run; slow control's teeth by reading plus its min ≥ 60 ms assertion · harness and tests were written together; VA-1 is by reading · decided
- PHASE-07 · flipped `completed` with EX-5 (VH-1) pending; the CLI accepted it · SL-009 precedent (EX-12 pending VH-1); every non-VH exit holds · decided
