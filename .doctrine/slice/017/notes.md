# Notes SL-017: Survive an orrery restart: contexts, trees and membership restored under the same river session

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · ready (plan approved by the user; orchestration sketched, 92c6f557); next: /super-orchestrator preflight

### Produced
- plan.toml / plan.md — 12 phases, bottom-up by layer (codec 01-02, drain 03, publish 04, paths/identity 05, saver 06, restore 07, hold 08, reading 09, composition 10, headless restart 11, kill + closure 12); phase sheets materialised
- orchestration.md — nine-charter sketch for /super-orchestrator; Opus reviews for 03, 04, 07 proposed, to confirm at preflight
- commitment-ledger.toml — 458 rows (448 design, 10 RV-074 routed), satisfaction and proofs filled, 13 deferred (reconcile records, ISS-021, the accepted gap limit); four realisation variances (runtime-file-path in its own file; failed-restore report split WM/saver; reader's handler from lstat; reader takes a set-aside function, not the saver)
- RV-076 (commitments, 11 findings) and RV-077 (sequencing, 22) — plan reviews by two pi judgement sessions over three rounds; all repaired and verified, RV-076 F-6 tolerated; both concluded
- design.md — eight sections; LOCKED at design-run rev 114 (user: "conducted, design accepted, lock it"; review-disposed conducted RV-074; adversarial attestations from RV-074, human attestations on the user's acceptance). Revised to rev 108 in review. Revs 81-92: the F-16/F-17 repair in the simpler shape the user chose (mailbox `drain`; `build-restore` handled, `install-restore` in `:no-error`), three pi rounds, and Codex's rev-88 pass (commits 6e5b7868..c1d794be). Revs 93-98: the drain owns the wakeup (`on-stranded` on an item's abnormal exit, bounded by progress; `send-manage-dirty`), replacing `request-manage-after-unwind`, after Codex's rev-92 contest of F-18; two pi rounds (seam adversary)
- DEC-201..DEC-204 — settled earlier; amendment notes appended to DEC-193, DEC-195, DEC-196, DEC-197, DEC-199, DEC-200
- DEC-196 — the user accepted the design's three refinements (focus list by value; late subscriber called with `(nil last)`; window facts copied, no slot read off-thread); refinement note appended to DEC-196
- held control-socket edits — the user ruled "whatever simplifies the design": kept as a documented limit (refusing needs a WM-thread error path and would also refuse startup queries); README says the release is the boundary
- RV-074 — Codex verified F-16 and F-17 at rev 88 and raised F-18 (major) and F-19 (minor); both answered at rev 92 (F-18: the user chose option A, withdrawing the stop-recovery promise). Codex's rev-92 final verify: F-19 verified; F-18 contested (pre-drain fault spins the queue-only wakeup), answered at rev 98 with the drain-owned wakeup the user chose; Codex verified F-18 at rev 98 and raised F-20..F-22 (minor), answered at rev 100; pi consistency sweep folded in at rev 102; Codex verified F-20, F-22, contested F-21 (release timing) and raised F-23 (nit), both answered at rev 104 (FIFO retention only); pi wording residue at rev 106; Codex verified F-21, F-23 and raised F-24 (minor: hold window documented as ending at the next sequence), answered at rev 108; Codex verified F-24. The ten earlier answered findings (F-1, F-2, F-5, F-6, F-10..F-15) were verified by two pi judgement threads at the user's direction (Codex budget), citations spot-checked, recorded `--as raiser`. RV-074 done: 24/24 verified
- ISS-021 — minted: an unwind in a stop sequence strands river's stop (predates this slice), with the constraints a fix must meet; related ISS-020
- slice-017.md scope reconciled with the review (scope 4: release as a mailbox item, held edits documented; new scope 7: the mailbox drain; affected surface; README; ISS-021 follow-up); run steps review.scope and review.selectors discharged (5 design-target selectors added)
- no code changed; no gate run needed
- `.doctrine` for SL-017 committed separately from code; the working copy holds another session's SL-016 source edits and observation records, left alone

### Learned
- design-apply-section-body-trailing-newline (memory) — a section body sent with its trailing blank line materialises with a doubled blank line
- Codex companion runs can exit status 1 mid-turn; resume recovers (memory: codex-exits-mid-turn)

### Open
- Further review passes (run step review.passes, written after RV-074's last pass): none needed before lock. RV-074 ran 101 rounds over 24 findings, all verified; the last three Codex rounds found only wording overclaims. What a further pass would probe, left to implementation and audit instead: (a) a nonlocal `throw` or async interrupt inside a state subscriber still leaves `publish-state` abnormally (pi, F-6 residual; inference); (b) the drain's bound rests on "no mailbox item posts to the mailbox" — a code review should hold any new `post` to it; (c) the kill test's launch helper needs an `XDG_RUNTIME_DIR` argument (pi, F-5; inference).
- notes § Open (a)-(c) are now plan criteria: (a) PHASE-04/VA-1, (b) PHASE-03/EX-6 and PHASE-10/VA-1, (c) PHASE-12/EX-1
- Weak verdicts accepted in the commitment ledger: C-098, C-122, C-184, C-219, C-220 (inventory at reconcile), C-292
- `review_pass STALE` in the design envelope is RV-074's source-file cache (another session's edits), not the design
- DEC-195, DEC-200 — the design now refines how the release reaches the WM (a single post; survives an earlier item's unwind through `drain`); note owed at reconcile with the other refinements in design.md § Code impact and governance
- SL-016 — implementation in progress in another session; the codec's cell shape rests on its locked design

## 2026-12-07: design surface triage (exploring)

Inputs read: SL-017 scope, REQ-039, research/research.md (restamped; drift was
only the scope absorbing Q4/Q6 answers), ADR-002/003/004/005, SPEC-001
§ Manage sequence, § Shutdown, § Concerns, IMP-008, DEC-173, SL-016 design
(via research). Code: `src/wm/{wm,context,cell,seat}.lisp`.

### Answered by REQ-039 before design (evidence → the design must honour)

- Q2 cadence: "at most a few seconds old" after a crash → write during the
  run, not only at stop.
- Q3 thread, in part: "saving never delays window management" → encode or
  write off the manage path; the open part is how a snapshot crosses threads
  without breaking REQ-027.
- Focus is in scope (criterion 3): the focused window and each container's
  active child. That pulls each seat's occurrence MRU (DEC-095) into the
  persisted form, not just trees.
- "Which one is current" → the context MRU order (DEC-091).

### Open questions (→ inquiries)

1. What the persisted form holds (contexts incl. `visited-p`; cell = tree +
   SL-016 floating list; per-window facts; seat histories).
2. Codec: form, layer, ids kept, window mapping, versioning (Q1, Q5).
3. Restore: pending at construction, applied at the first manage; matching,
   pruning, minter seeding; seats reattaching their history.
4. Publish point: where it fires, registration, what it carries for IMP-008;
   relation to DEC-173 (proposed, attribute-write funnel) (Q8).
5. Thread and cadence: snapshot handoff, debounce, final write at stop;
   ADR-002/REQ-027 vs ADR-004 off-thread reads (Q2, Q3).
6. Session identity, file location, atomic write, permissions (Q7).
7. Degradation and reporting (each bad-file case; river below v4).
8. Verification strategy (pure units; one restart integration test).

### Risks / assumptions

- R1: SL-016 is planned, not implemented. Design against its locked design
  (cell = tree + floating; window carries floating-box).
- A1: river ≥ v4 wherever orrery runs. Below v4: no identifiers → all
  windows are new; a degraded start, not a failure.
- A2 (new, unverified): `wl_seat.name` (e.g. "seat0") is stable across WM
  restarts and can key a seat's history. river's `river_seat_v1` has no
  identifier of its own; it hands out the `wl_seat` (protocol l.1596).
- R2: the persisted file becomes a second holder of the id format (DEC-090).

### Constraining governance

ADR-002, ADR-003, ADR-004, ADR-005; REQ-039, REQ-027, REQ-023 (50 ms p95 key
paths), REQ-026 (feed; a stalled subscriber never delays the WM), REQ-021
(bad input reported, start fresh); DEC-085 (seed minter), DEC-092 (window id ≠
river identifier), DEC-095, DEC-091/099/104, DEC-096, DEC-097, DEC-121
(runtime dir precedent); POL-001, POL-002; STD-001, STD-002, STD-003.

## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-07. Nine charters, serial: C1 PHASE-01+02 · C2 03 · C3 04 · C4 05+06 · C5 07 · C6 08+09 · C7 10 · C8 11 · C9 12; halt before audit (next: `/audit SL-017`). Charter plan, per-phase tiers, standing facts, consult points and parking: `orchestration.md`.

User rulings (2026-12-07, tier 1): Opus reviews PHASE-03, 04 and 07 only, plus one Opus diagnosis if PHASE-11's identifier premise fails; every other review is pi `judgement` or the sub-orchestrator's own read; no Codex this run (budget). Nine charters as sketched, with latitude to merge C8+C9 or split C5; aim for each charter to close at about 200-250k context. Commit SL-017's own doctrine paths only (incl. the RV-076/RV-077 slug links). Carried from the plan stage: ISS-021 out of scope; RV-074, RV-076, RV-077 concluded, not reopened; PHASE-12/VH-1 (restart by hand in the daily session) is the user's and stays open.

Preflight:
- SL-016 settled: `doctrine show SL-016` → done; `jj st` shows no uncommitted change under src/ or t/ (§ Open 1 closed).
- Premise sweep (Sonnet, read-only): every existing symbol design § Code impact names holds (`window` ends with `floating-box`, `id` read-only, no identifier slot; `take-all`/`run-contained` in src/model/mailbox.lisp; `attribute-value-p`; `policy-position`, `tree-remove-windows`; `place-in-context`, `add-context`, `window-arrived`; `cell-windows`, `cell-floating`; `default-socket-path`; `start (&key display)`; `main`). `identified-window` (t/fixtures/wm.lisp) sets the orrery id, not a river identifier (PHASE-04/EX-1 owns it). `river_window_v1.identifier` exists in the protocol XML (since 4); src/river/river.lisp has no handler yet. Differs, usable: `make-context (id ordinal cell)` already exists positionally (src/wm/context.lisp) — reuse it; `make-cell` takes `:minter :tree :plan` only, so a floating argument is a real change. `recurse-forever` is defined only in t/skipping.lisp but also called from t/bindings.lisp (integration): PHASE-03's move to t/fixtures/ must keep that caller. New test files (t/restart-state, restore, handoff, saver, restart-headless) do not exist yet; t/restart-headless.lisp registers under `orrery/integration`. Ledger highest id C-458 (458 rows).
- **Clash (decided, C1's first task):** t/properties.lisp defines `(defstruct (snapshot (:constructor snapshot (tree focus hint))))` (accessors `snapshot-tree/-focus/-hint`) for its `snapshots` fold; PHASE-01/EX-3 exports a `snapshot` struct from orrery.model and the test package `:use`s every layer. Rename the test struct (e.g. `edit-snapshot`) before any PHASE-01 test, `rg '\bsnapshot\b' t/` clean of it before the model type exists (SL-016's `entry-position` precedent).
- Host gate command: `nix develop -c just <recipe>` from the repo root (test, lint, integration, style-independence, perturb). A fresh `nix develop`, not the inherited direnv env (`flake.nix` carries another session's uncommitted edit).
- Host baseline (pre-C1): `just test` 6806 / 0; `just lint` 0 warnings (run twice); `just integration` 967 / 0 (77.5 s, over its 75 s budget message but exit 0: watch, not a failure); `just style-independence` pass; `just perturb` exit 0, 19 rows pass. Known noise: the `#:TEST-EXIT-RULE` warning after `just test`'s summary; ISS-008 (lint on a cold cache: run twice); occasional "Headless river did not start" (rerun once).
- pi jail (quotient, probed this session, no form change needed): read form has sbcl, just, rg, river, foot, wtype, shellcheck, socat, stat, mkfifo; no jj, nix, direnv, python3, nc; root read-only; network reachable. Write form: `just test` 6806 / 0 (equals the host); `just lint` 0 warnings. SL-017 syscall probe (`.doctrine/state/slice/017/probe.lisp`, gitignored; host and write form both all OK): Unix socket bind+listen+connect in a temp dir; `mkfifo`; `mkstemp`+`link`+`rename`; symlink to a socket; `statx` via `sb-alien` (follow: inode equals `sb-posix:stat`'s; `AT_SYMLINK_NOFOLLOW` sees the link; the jail's private /tmp is a tmpfs and still reports a birth time); stack exhaustion caught as `storage-condition` and recovered twice in one image. So PHASE-03..09's tests can run in the jail; integration, style-independence and perturb stay host-only. The jail shares `~/.cache/common-lisp` with the host: never run a host gate and a jail compile at once.
- **Sharp edge (standing fact):** `sbcl --script` implies `--lose-on-corruption`, so control-stack exhaustion there is a fatal error, not a `storage-condition`. The test recipes use `--non-interactive` and perturb's children do too, so the suites are safe; never run a stack-exhaustion test or probe under `--script`.
- Struct offsets used by the probe (x86-64 `struct statx`, 256 bytes): `stx_mask` u32 @0, `stx_ino` u64 @32, `stx_btime` @80 (tv_sec i64), `stx_dev_major`/`minor` u32 @136/@140; `AT_FDCWD` −100, `AT_SYMLINK_NOFOLLOW` #x100. PHASE-05's review still checks its binding against `<linux/stat.h>`.
- Env: CLAUDE_CODE_DISABLE_BACKGROUND_TASKS unset (spawns run in the background; the parent is woken by a notification); CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH unset (Sonnet/Opus spawns available). Permission mode not visible to the seat (inference: auto, as SL-016's run). If a child's prompt surfaces here while the user sleeps, the run stalls.
- Other writers at preflight (`jj st`): `flake.nix`; `.doctrine/knowledge/decision/085` (modified) and `205`..`214` (new); `.doctrine/backlog/chore/024`; three observation records; `.doctrine/slice/019/slice-019.md`. Never touch or commit them. SL-018/SL-019 may reach `src/wm/` or `src/model/` during the run: a write to a file the current phase owns is an interrupt.
- Push: the user pushes.

### PHASE-01 (C1, 2026-12-07) — completed, code 4d56f05d

- Prep: the `edit-snapshot` rename (25e27d5f, 6806 / 0). Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/017/p01-spec.md`, clarifications D1-D14); ledger quotes copied (91 rows; not stale: fingerprints equal, design.md unchanged since 716acff5).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria with three negative controls depending on them): t/restart-state.lisp 43 tests (attribute records, header, round trips, `:gone` leaves for both causes, four out-of-domain params, nil rule, F-15 trait change, one malformed case per decode check, truncated text, `#S`/`#1=`/`#.` with a probe special, depth 64 / 65, ids); fixtures t/fixtures/restart-state.lisp (body literals, `saved-state-of` and its inverse, `snapshot-of`, `round-trip`), `alphabet-minter` in t/fixtures/ids.lisp. Red: 42 failures, all undefined codec names. Fixed by the sub-orchestrator: default context ids `c1`.. were not minted ids.
- Code (pi `implement`, two runs, the first stopped at its 60-request ceiling; ~$0.18). Refactor (sub-orchestrator): flattened the problem ladders in `saved-window` and `saved-context`.
- Review (pi `judgement`, ~$0.07): dispositions in the Autonomy log.
- Interruption: another agent's `doctrine worktree gc` moved the working copy to another line mid-phase (observation recorded); the user restored it; two post-review edits were lost and re-applied.
- Negative controls (`just test`, each restored byte-identical): (A) readtable without the `#` refusal → 1 failed, `the-reader-refuses-a-structure-literal-and-runs-nothing`; (B) encoder skipping a one-child transparent container → 1 failed, `encoding-reads-no-rule-traits`; (C) `register-id` without the duplicate check → 14 failed (10 `each-id-check-is-made`, 2 context, 2 window).
- EX-9 host gate (fresh `nix develop`): `just test` 7134 / 0; `just lint` 0 warnings (twice, and after the last test); `just perturb` exit 0, 19 rows pass. VA-1 (sub-orchestrator read): no control.lisp name, no package above orrery.model, types hold only saved facts; encoder and decoder share `param-entry-p`/`restart-datum-p`.
- `doctrine slice verify-vt 17`: PHASE-01 VT-1..VT-3 PASS (VT-2/VT-3 needed a test calling `encode-restart-state`/`decode-restart-state` directly: added the header-then-body-on-one-stream test). record-delta `--commit 4d56f05d --force`.

### PHASE-02 (C1, 2026-12-07) — completed, code 0d5649e9

- Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/017/p02-spec.md`, clarifications D15-D18); ledger quotes copied (27 rows; not stale).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria, the round-trip invariant and RV-074 F-14, with two negative controls depending on them): the round trip over every built-in rule with ids, params, weights and marks; rule fallback (missing package, missing symbol, saved nil); dropped and `:gone` leaves; no normalise; F-14 flat and nested against `tree-remove-windows`; `snapshot-equal` equal under a fresh copy and unequal per field. Fixtures: resolvers, `rebuild-context`, detailed tree forms, snapshot editors, `fresh-copy`. Red: 16 failures, all undefined `tree-from-saved`/`floating-from-saved`/`snapshot-equal`. Fixed by the sub-orchestrator: the vacuous unequal helper.
- Code (pi `implement`, ~$0.04, 37 requests). Refactor (sub-orchestrator): `pairwise-equal-p`.
- Review (pi `judgement`, ~$0.02): dispositions in the Autonomy log.
- Negative controls (`just test`, each restored byte-identical): (D) encoder omitting the `:gone` leaf → 5 failed (both F-14 tests, both PHASE-01 `:gone` tests); (E) `snapshot-equal` comparing focus with `eq` → 2 failed, `snapshots-that-differ-only-in-identity-are-equal`.
- EX-6 host gate (fresh `nix develop`): `just test` 7259 / 0; `just lint` 0 warnings (twice); `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 17`: PHASE-01 VT-1..3 and PHASE-02 VT-1..2 PASS. record-delta `--commit 0d5649e9 --force`.

### PHASE-03 (C2, 2026-12-07) — completed, code 1c0bd6ae

- Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/017/p03-spec.md`, clarifications D19-D28); ledger quotes copied (33 rows, all verbatim; not stale: design.md unchanged since 716acff5).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria with three negative controls depending on them): 10 pure `drain` tests in t/mailbox.lisp; t/restore.lisp (new, registered) with the six EX-5 manage-level cases, `leave-for-stop`'s one request, and the `call-guarded`/`report-guarded` cases. Fixtures: t/fixtures/stack.lisp (`recurse-forever`, `exhausted-stream`, moved from t/skipping.lisp; t/bindings.lisp unchanged), t/fixtures/mailbox.lisp (`queued-items`, `noting-item`); `*exit-session-requests*`/`session-wm` moved from t/commands.lisp. Red: 31 failed checks, undefined names plus the three behaviour cases (unwound item lost, :stopped items lost, escaping report). Four over-sending guards were green before code by design. Fixed by the sub-orchestrator: t/restore.lisp called `noting-item` from t/mailbox.lisp (load-order dependence) → moved to the fixture.
- Code (pi `implement`, 25 requests, ~$0.03): `call-contained`, `take-oldest`, `drain`; `send-manage-dirty`, `leave-for-stop`, `manage`; src/wm/restore.lisp last in the wm module, ftype declaim in wm.lisp. Refactor (sub-orchestrator): `prog1` → `progn` in the item's run.
- Review (Opus `capsule-worker`, read-only; reason: user ruling, unwind semantics across `skip-event`, the bound on requests, `main`'s one-shot release). Seven findings; dispositions in the Autonomy log. F-1 (major) verified by control: the bookkeeping test broke the lock, which also broke a whole-drain wrapper's emptiness check, so the wrapper passed; replaced by `take-oldest` failing on its 1st and 2nd call with the lock sound. Control (F) bookkeeping inside the item's run → 2 failed (both bookkeeping tests).
- Negative controls (`just test`, each restored byte-identical by `cmp`): (1) `manage` keeps `run-contained (take-all …)` → 5 failed (`an-item-after-one-that-unwinds-still-runs` ×2, `no-request-after-the-stop-is-sent`, `a-report-that-escapes-still-requests` ×2); (2) on-stranded passed in a `:stopped` sequence → 1 failed, `no-request-after-the-stop-is-sent`; (3) on-stranded called whatever is queued → 2 failed, `an-unwind-that-leaves-nothing-queued-requests-nothing`, `drain-calls-no-on-stranded-when-none-remain`.
- **Perturb found a premise change in an existing test.** First `just perturb`: 7 rows failed on `requests-failing-before-the-call-post-nothing` (t/control-headless.lisp): `(take-all (wm-mailbox *wm*))` held a `river-seat-v1-pointer-position` item. Inference: the held WM thread sits inside a mailbox item; an event's work posted before the hold but behind it used to be taken by `take-all` with the holder, and now waits in the mailbox (one item at a time, as designed). The plain integration run passed (timing). Fixed the test: the held WM dispatches no river event, so it compares the queue before and after the failing requests instead of expecting it empty (as strong: a post by a failing request still fails it). Not one of EX-7's named suites. Then perturb exit 0, 19 rows pass.
- EX-7 host gate (fresh `nix develop`): `just test` 7332 / 0; `just lint` 0 warnings (twice, and after the last test edit); `just integration` 967 / 0 (72.5 s); `just perturb` exit 0, 19 rows pass.
- EX-6 / VA-1 (grep every `post` in src/): 12 in src/river/river.lisp, each in a river event method (`session-locked`/`-unlocked`, `activate-requested`, seat `pointer-position`, `window-interaction`, `op-delta`, `op-release`, `ate-unbound-key`, `modifiers-update`) or `post-press` (called only from the two `pressed` methods); 1 in src/session/session.lisp `call-in-wm`, which posts only off the WM thread (on it, it calls directly). No mailbox item posts. `report-guarded`: no `warn`, prints WHAT and `(type-of condition)` only, `*print-pretty*` nil.
- `doctrine slice verify-vt 17`: PHASE-01..03 all PASS (VT-2 needed a test that calls `send-manage-dirty` directly: added `send-manage-dirty-asks-the-wm-s-manager-for-one-sequence`, folded into the phase commit). record-delta `--commit 1c0bd6ae --force`.

### PHASE-04 (C3, 2026-12-07) — completed, code 22fb89d1

- Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/017/p04-spec.md`, clarifications D29-D41); ledger quotes copied (83 rows; not stale: design.md unchanged since 716acff5; the two non-verbatim rows are RV-074 F-6/F-10 review rows).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria with three negative controls depending on them): 33 tests in t/restore.lisp (publish point, subscribing, unsettled, every stop phase, failing / exhausted / deep-report sequences, snapshot contents, F-10 partial adoption, `cell-holds-window-p`, `cell-context`, identifier via `deliver-window-event`); t/fixtures/publish.lisp (`publish-recorder`, `snapshot-names`), `with-manage-config`, `deeply-nested-list`, `make-test-wm` restore keys, `identified-window :identifier`. Red: 32 failed checks, all undefined names / initargs. Read before trusting: added a facts assertion to the F-10 test's first publish (the `window-arrived` case otherwise checked facts only after the window was adopted); `make-test-wm` forwarded the new keys only when non-nil (Sonnet's red-phase workaround) → forwarded directly once the slots existed.
- Code (pi `implement`, 56 requests, ~$0.07): green first run (7484 / 0, lint 0).
- Review (Opus `capsule-worker`, read-only; reason: user ruling, code in a cleanup after stack exhaustion with the guard page unarmed). Eight findings; dispositions in the Autonomy log. VA-2 and VA-3 pass (Opus traced every call from the cleanup; `equal` reaches only attribute alists, depth ≤ 3; no shared datum is mutated in place). Opus probe: a second deep recursion in an `unwind-protect` cleanup after an exhaustion is fatal ("Control stack exhausted, fault"), confirming the design's premise.
- Negative controls (`just test`, each restored byte-identical by `cmp`): (a) publish moved after the ordinary steps (no cleanup) → 24 failed checks in 9 tests incl. `an-edit-in-a-failing-sequence-is-published`, `an-edit-in-the-stop-s-last-sequence-is-published`, `a-publish-after-stack-exhaustion`; (b) `warn` in `report-guarded` → 19 failed in 6 tests incl. `an-outer-warning-handler-cannot-break-the-publish`, `the-step-s-condition-survives-a-failing-publish`; (c) `report-guarded` printing the condition with `~A` → the image dies in `the-cleanup-survives-a-deep-report` (fatal control-stack exhaustion; the charter's "kills or red"); Opus notes `a-failing-subscriber-is-contained` alone turns (c) red without the crash.
- VA-1 (probe `.doctrine/state/slice/017/va1-probe.lisp`, a subscriber that `throw`s): (1) to a catch outside `manage` in a normal sequence → `manage` exits by the throw, `wm-published-state` already holds the new snapshot, the later subscriber is skipped for that publish and next sees a later state with an `old` it never received; WM state otherwise intact; `manage_finish` is still sent (src/river/river.lisp wraps `manage` in its own `unwind-protect`); (2) no catch for the tag → `control-error`, contained by `call-guarded` and reported, later subscribers run; (3) to a catch outside `manage` while a step's `error` unwinds the sequence → the throw replaces the step's condition, so skip-event never reports it. Verdict: no WM state inconsistency beyond skipping the later subscribers and the publish (the plan's VA-1 test), so no /consult; case (3) also loses the step's report, flagged to the seat.
- EX-10 host gate (fresh `nix develop`): `just test` 7487 / 0; `just lint` 0 warnings (twice, and after the last test edit); `just integration` 967 / 0 (72.4 s); `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 17`: PHASE-01..04 all PASS (VT-1 needed a test that calls `publish-state` directly: added `publish-state-outside-manage-publishes-a-change-once`). record-delta `--commit 22fb89d1 --force` (the default range swept four SL-018 doctrine commits).

### PHASE-05 (C4, 2026-12-07) — completed, code 7532cf2e

- Flipped in_progress before any test. Spec by the sub-orchestrator (`.doctrine/state/slice/017/p05-spec.md`, D42-D48); ledger quotes copied (21 rows, all verbatim; not stale: design.md last changed e8078660).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria, a struct-offset cross-check and the `AT_SYMLINK_NOFOLLOW` control depend on them): t/saver.lisp (new, registered after `control`), 9 tests: state-path matrix (dir × display incl. "a/b"), trailing slash, socket extension equals `default-socket-path`, identity cross-checked against `sb-posix:stat` (device, inode, seconds), F-2 with real listeners behind a stable link (followed identities differ, lstat `path-identity` equal), no identity for regular file / directory / dangling link / missing / unset, `file-status` types. Red: 9 failed, all undefined names. Read before trusting: the F-2 test passed vacuously if both identities were NIL → asserts both are non-NIL.
- Code (pi `implement`, 23 requests, ~$0.04, green first run): src/foreign/statx.lisp (`defcstruct` with explicit offsets, load-time 256-byte check, `file-status` → type device inode ctime-s ctime-ns, glibc `makedev` device encoding), src/session/runtime-files.lisp (`given-string`, `runtime-directory-file`, `runtime-file-path`), src/session/restart-state.lisp (`default-state-path`, `session-identity`), `default-socket-path` = `(or (given-string orrery-socket) (runtime-file-path … "sock"))`. Refactor (sub-orchestrator): `file-status` passes the string, not `(namestring path)` (a pathname parse of `*`/`\\` in a display name); docstrings.
- Review (pi `judgement`, ~$0.05; stopped at its request ceiling, answered on a 1-request continuation): struct statx, statx_timestamp, STATX_*, AT_*, S_IF* checked against linux-headers-7.3 `include/linux/stat.h` and `fcntl.h`; `device-number` against glibc-2.44 `bits/sysmacros.h`; an mtime set to `.123456789` read back exactly. Dispositions in the Autonomy log.
- **Perturb found a helper clash.** t/saver.lisp's local `directory-of` (with slash) was redefined by t/control-headless.lisp's `directory-of` (without slash) when the integration system loads, so perturb's children (which load `orrery/integration`) got NIL identities: 19 rows failed on 3 saver tests; `just test` alone passed. Moved `directory-of` to t/fixtures/directories.lisp (one helper, STD-003); t/saver.lisp uses a local `beside`. Then 19 rows pass.
- Negative controls (`just test`, each restored byte-identical by `cmp`): (1) `AT_SYMLINK_NOFOLLOW` → 5 failed checks in 3 tests incl. `a-listener-replaced-behind-a-stable-link-changes-the-identity` (a link is not a socket: no identity); (2) `stx_ino` read at offset 40 → 1 failed, the cross-check; (3) `tv_nsec` read at offset 12 (`__reserved`, always 0) → 2 failed: the coreutils `%.9Z` cross-check, and F-2 itself — evidence that tmpfs reused the inode within the second, so only the nanoseconds told the two listeners apart (DEC-198's premise, observed).
- Host gate (fresh `nix develop`): `just test` 7529 / 0; `just lint` 0 warnings (twice, and after the last edit); `just perturb` exit 0, 19 rows pass; `just integration` 967 / 0 (72.6 s; run because t/control-headless.lisp changed).
- `doctrine slice verify-vt 17`: PHASE-05 VT-1, VT-2 PASS. record-delta `--commit 7532cf2e --force`.

## Autonomy log

One line per envelope decision: phase · what · why · tier (decided / deferred / escalated). `/audit` reads it.

- preflight · rename t/properties.lisp's test struct `snapshot` before PHASE-01 exports `orrery.model:snapshot` · name clash through the test package's `:use` · decided
- C1 · renamed t/properties.lisp's test struct to `edit-snapshot` (25e27d5f), 6806 / 0 · preflight ruling · decided
- PHASE-01 · contract clarifications the design leaves to the implementer, `.doctrine/state/slice/017/p01-spec.md` D1-D14: header then body read from one stream, reader error / EOF a problem in both (storage-condition left to the session); root container is depth 1 (64 decodes, 65 refused); box a `rect` in both shapes; exact key sets per form; floating entry item always an identifier; flags exactly t/nil; `param-entry-p (key value)`; a window without facts left out silently (no note) · keep scope; no contract changed · decided
- PHASE-01 · test fixture's default context ids `c1`.. are not minted ids (digit 1 is outside the alphabet); changed to `ctxa`.. · Sonnet defect, fixed before code · decided
- PHASE-01 · review (pi judgement) fixed: `encode-rule` wrote a bogus note for a nil (default) rule; header test gains "session not plain data"; a header-then-body-on-one-stream test (D1) · decided
- PHASE-01 · review rejected: "a base string never prints as #A" — probed: `(format nil …)` is a SIMPLE-BASE-STRING and prints `#A((4) BASE-CHAR . "ctxa")` under readable printing, so the encoder binds `*print-readably*` nil · decided
- PHASE-01 · review accepted unfixed: a live context policy outside `new-window-policy`, a zero-size box or a non-minted id makes every decode-before-write refuse (design § The codec, Encoding gives inconsistent state to the saver's check; only an init file's `setf` can set a bad policy); quote/backquote/comma test is defence in depth (the `#` cases carry probes); `attribute-record-p` reaches control.lisp's `encode-reply` through the pre-existing `within-record-bounds-p`, which the design names (VA-1 caveat); no trailing-data check after the body (design silent); `tree-identifiers`/`saved-tree-ids` two walks, `nconc` accumulation (nits) · decided
- PHASE-02 · clarifications `p02-spec.md` D15-D18: the default rule comes through `resolve-rule` called with (nil nil) (the model cannot read `*rules*`); a saved nil rule falls back and is noted; dropped leaves set the flag without a note; `snapshot-equal` compares strings case-sensitively · keep scope and signatures · decided
- PHASE-02 · Sonnet's `is-snapshots-unequal` built its own base snapshot (new trees), so every "unequal" case passed vacuously; changed to take the caller's base · test defect, fixed before code · decided
- PHASE-02 · review (pi judgement) fixed: the rule-fallback test now asserts the note names both the container and the rule (was `or`); `rule-from-saved`'s two note branches merged into one format. Refactor (sub-orchestrator): `pairwise-equal-p` replaces three length-and-every helpers in `snapshot-equal` · decided
- PHASE-02 · review accepted unfixed: test windows are symbols, so `eq` vs `equal` on a window is not distinguished (real windows are structs, where `equal` is `eq`); one-funcall leaf-resolution overlap between `child-from-saved` and `floating-from-saved`; `resolved-default-rule` kept as the named D15 concept; `saved-tree-form`/`comparison-snapshot` local to t/restart-state.lisp (one user); repeated rebuild call shape in tests (nits) · decided
- PHASE-03 · clarifications `p03-spec.md` D19-D28: count at start then take the oldest one at a time under the lock (no put-back); on-stranded from an `unwind-protect` around the item's run only; `call-contained` shared by `drain` and `run-contained`; report line `orrery: WHAT failed: TYPE`; src/wm/restore.lisp last in the wm module; recurse-forever to t/fixtures/stack.lisp · keep scope and signatures · decided
- PHASE-03 · t/restore.lisp used `noting-item` defined in t/mailbox.lisp (load-order dependence, EX-8); moved to t/fixtures/mailbox.lisp · Sonnet defect, fixed before code · decided
- PHASE-03 · review (Opus) fixed: F-1 bookkeeping test replaced (fault in `take-oldest`, lock sound, 1st and 2nd call; verified by control); F-2 `drain` stops if `take-oldest` returns NIL; F-3 `nbutlast` for `butlast`; F-5 `drain` docstring; F-7 `report-guarded` binds `*print-pretty*` nil · decided
- PHASE-03 · review accepted unfixed: F-4 `queued-items` reads the mailbox's internal list (one fixture peek; the lock mutation went with F-1); F-6 `manage-recorded` in t/restore.lisp overlaps `manage-sent` (adds stack-exhaustion containment, `:around`, `:results`, bound `*error-output*`; PHASE-04 may promote it to t/fixtures/requests.lisp when a second file needs it) · decided
- PHASE-03 · t/control-headless.lisp `requests-failing-before-the-call-post-nothing` compares the queue before/after instead of expecting it empty: one-at-a-time drain leaves an event's work queued behind the holding call (perturb, 7 rows); assertion as strong · local correction of a test premise the design changed · decided
- PHASE-03 · VT-2 keyword `send-manage-dirty` absent from t/restore.lisp; added a behaviour test of `send-manage-dirty` (request to the WM's manager), no comment keyword · decided
- PHASE-04 · clarifications `p04-spec.md` D29-D41: identifier slot last on `window`; WM initargs `:subscribers :pending-restore :held-p :on-restore-failed` (a function of no arguments); a late subscriber's call guarded; `cell-context` a `find`; snapshot policy is the context's own (never `context-policy`); exports listed · keep scope and signatures · decided
- PHASE-04 · Sonnet tests: F-10 `window-arrived` case gained a facts check on the first publish; `make-test-wm` forwards the new keys directly · test defects, fixed before trusting green · decided
- PHASE-04 · review (Opus) fixed: F-1 one membership predicate — `cell-holds-window-p` (iterative, the plan's name) replaces the recursive `cell-holds-p` at all 7 callers, `state-snapshot` uses `window-contexts`; F-4 focus-act test asserts the history is a new list; F-5 `with-drag-session` builds on `with-manage-config` (moved to t/fixtures/wm.lisp); F-7 docstrings (`state-snapshot` "river has identified", `publish-state` states guard and unsettled rule); F-8 snapshot-facts test passes the current cell to `floating-box` · decided
- PHASE-04 · review accepted unfixed: F-2 a subscriber that `warn`s or `signal`s a non-serious condition runs outer handlers (outside the subscriber contract: return at once, no I/O); F-3 control (c) kills the image rather than reporting red (expected by the charter); F-6 `wm-published-state`/`wm-state-subscribers` exported accessors though only `publish-state`/add/remove write them (house style: `wm-stopping` likewise); F-8 `a-wm-made-with-a-restore-failure-function-keeps-it` is a slot round trip until PHASE-07 adds behaviour · decided
- PHASE-04 · VT-1 keyword `publish-state` absent; added a behaviour test calling `publish-state` directly · decided
- PHASE-04 · VA-1: a throw from a subscriber skips later subscribers and the publish, leaves WM state consistent, and still sends manage_finish; while a step's error unwinds, the throw replaces it and its report is lost · within the plan's VA-1 bound; flagged to the seat, no /consult · decided
- PHASE-05 · clarifications `p05-spec.md` D42-D48: `runtime-directory-file` the one DIR/NAME join and `given-string` the one emptiness predicate (both in runtime-files.lisp, `default-socket-path` reuses it); foreign entry point `file-status` answers five values incl. a type keyword; device in glibc `makedev` encoding so it equals `stat-dev`; `session-identity` joins DIR/DISPLAY, not the orrery file name · keep scope and signatures · decided
- PHASE-05 · F-2 test gained a non-NIL assertion on both identities (vacuous when both NIL) · Sonnet test defect, fixed before code · decided
- PHASE-05 · review (pi judgement) fixed: minor — nanoseconds were checked only for range, so a binding reading `__reserved` passed; added a cross-check against coreutils `stat -L -c %.9Z` (control 3 proves it); nit — socket-extension test compares against a literal too; nit — `file-status` docstring says PATH is a string. Sub-orchestrator: dropped `namestring` on the path · decided
- PHASE-05 · `directory-of` moved from t/control-headless.lisp to t/fixtures/directories.lisp (same definition; t/saver.lisp's same-named local helper was silently redefined when integration loads; perturb 19 rows red) · a fixture fix outside the phase's files, same behaviour, gates green; flagged to the seat · decided
