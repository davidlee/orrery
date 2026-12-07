# Notes SL-018: Move a container, with every window in it, to another context

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-08 · done (closed; IMP-077 resolved)

### Produced
- Design locked rev 47; RV-078 concluded. Plan PHASE-01, 02, 05, 03, 04; ledger 169 rows; RV-079, RV-080 concluded
- Code on the line: PHASE-01 d3ba3e30; PHASE-02 0c3759f9 + b11a4ec2; PHASE-05 a2348951; PHASE-03 15297c55; PHASE-04 ecd0d3bb (deltas recorded)
- RV-084 (Codex, PHASE-02 code review) concluded; F-8 fixed in source
- RV-086 (audit): § Synthesis and § Reconciliation Brief written; gates on the line green (perturb on rerun)
- ISS-023 (perturbation-run flake); CHR-028 (integration suite over budget); orchestration.md (run sketch)

### Learned
- mem.pattern.doctrine.route-severe-findings-before-verify
- mem.pattern.jj.rebase-moves-worktree-bookmarks · mem.pattern.jj.git-branch-delete-hides-unpromoted
- planning re-grep: `cell-holds-p` is `cell-holds-window-p` (variances C-063, C-123)
- VT keywords must name what tests call, never a comment (Autonomy log)
- status flips from the main copy record its HEAD; forks need `record-delta` (§ Implementation run)
- audit gates: another session's uncommitted red tests break gates in the main copy; run them on the committed line in a detached scratch worktree (§ Audit)

### Open
- CHR-027 / CHR-028 suite budgets; ISS-023 perturb flake
- bookmarks sl-018, sl-018-b and worktrees .worktrees/sl-018, -b: remove only after main/stable pass ecd0d3bb

## Implementation run

Plan: `orchestration.md`. PHASE-01 driven directly by the seat (Opus 5.5), no
sub-orchestrator (user deferred to the seat, 2026-12-07). Rulings (user,
2026-12-07): the user says when SL-017 PHASE-07 is done, then the seat merges
`sl-018` onto the working line and starts PHASE-02; Codex available, used
judiciously (planned: PHASE-02 review).

Preflight:
- Fork: `.worktrees/sl-018`, branch `sl-018`, base `0d95e7ed` (git worktree
  via `doctrine worktree fork`; inside the quotient root). Never gc it, delete
  its branch, or remove the worktree during the run
  (mem.pattern.jj.git-branch-delete-hides-unpromoted).
- Commit-before-spawn guard: the main copy is dirty with other sessions'
  files only (SL-017 src/ edits; foreign .doctrine records); the fork is at an
  explicit committed base, so nothing of ours is absent. Proceeded.
- EN-2: SL-017 holds an uncommitted `src/packages.lisp` in the main copy; the
  fork isolates PHASE-01 from it; merge point at landing.
- Host gate: in the fork, `nix develop -c just gate` and `just perturb`.
- Conformance boundary: status flips run in the main copy, so their HEAD is
  not the fork's; record the phase delta with `record-delta --commit <fork
  sha> --force`.
- Research advisory: drift only in the slice's own scope/design/plan files
  (added after the research stamp); no source drift; not refreshed.


### PHASE-01 (seat, 2026-12-07) — completed, code b92b5aaa on branch `sl-018`

- Baseline in the fork (fresh `nix develop`): `just gate` 7623 / 0, lint 0
  warnings; `just perturb` exit 0, 19 rows pass.
- Tests (Sonnet `capsule-worker`; reason: verbatim transcription of EX-5's
  case list into tree literals): 17 tests in t/tree.lisp, t/focus-history.lisp,
  t/selection.lisp; rename test follows `orrery.model::remove-item`. Red: 10
  failing checks, all undefined `remove-item` / `recent-first` /
  `arrived-selection`. Cases 1-8 passed at once (existing behaviour), as
  expected.
- Code (pi `implement`, one run, 11 requests, ~$0.01): rename, `tree-insert`
  parameter and docstring, `recent-first`, `arrived-selection`, exports.
- Negative controls (each restored byte-identical): (A) `collapsible-p` never
  true → 61 failed; (B) collapse drops the survivor's marks → 8 failed, incl.
  `a-transparent-container-holding-one-window-arrives-as-that-window`; (C)
  `arrived-selection` without `butlast` → 1 failed,
  `arrived-selection-stands-for-the-container-that-is-the-roots-only-child`.
- Gate (fork, fresh `nix develop`): `just gate` 7659 / 0, lint 0 warnings;
  `just perturb` exit 0, 19 rows pass. VA-1 (seat read): `rg -w remove-window
  src t` empty; `tree-insert` is `(tree item tree-position)`, check-type
  `tree-window`, docstring "a window or a container"; both new functions pure,
  in `orrery.model`, no WM reads. `doctrine slice verify-vt 18` (run in the
  fork): PHASE-01 VT-1..VT-3 PASS.
- record-delta `--commit b92b5aaa --force` (the completed flip ran in the
  main copy and recorded its HEAD).
- Not landed: stays on `sl-018` until the user says SL-017 PHASE-07 is done.

### Landing PHASE-01; PHASE-02 setup (seat, 2026-12-07)

- User: SL-017 PHASE-07 done (code 388d250f; SL-017 also at PHASE-08
  e28129f5). PHASE-01 rebased onto the line tip `9198b23c` with no conflict:
  now `00eff0a1` (bookmark `sl-018`); record-delta re-pointed. Undo point:
  `jj op restore a6b4fd513c53`.
- User ruling (2026-12-07): do NOT rebase SL-017's live `@` onto it now; that
  waits until SL-017 is between phases or done. Until then the SL-018 chain
  is a side head over the line; each phase's fork bases on its tip.
- PHASE-02 fork: `.worktrees/sl-018-b`, branch `sl-018-b`, base `00eff0a1`.
  Combined baseline there: `just gate` 7924 / 0, lint 0; `just perturb` 19
  pass. The old fork `.worktrees/sl-018` is spent: its branch moved with the
  rebase, so its checkout looks dirty. Leave it; never gc or delete it.
- Codex models listed: tiers current (strong gpt-6.2-sol).

### PHASE-01 landed on the line (seat, 2026-12-07)

- User: good time to rebase (SL-017 paused after PHASE-09). `jj rebase -r
  vumkwlku -A upknzxny`: PHASE-01 now `d3ba3e30`, directly under SL-017's
  `@`; no conflict; `rg -w remove-window src t` empty. Main copy `just gate`
  8114 / 0, lint 0. record-delta re-pointed to `d3ba3e30`. Undo point:
  `jj op restore a3103df2f507`.
- **Sharp edge:** the rebase also moved bookmark `sl-018-b` (it pointed at
  the rewritten commit), i.e. the git branch checked out in the live PHASE-02
  fork, so the fork's HEAD briefly carried SL-017 PHASE-09 changes its files
  lacked (a path commit there would have reverted them). Restored at once:
  `jj bookmark set sl-018-b -r 00eff0a1 --allow-backwards`. Change vumkwlku
  is now divergent (00eff0a1 at the fork base, d3ba3e30 on the line) until
  PHASE-02 is rebased onto d3ba3e30 at landing. Lesson: before a jj rebase,
  list bookmarks on the rewritten commits; a bookmark that is a live
  worktree's branch must not move.

### PHASE-02 (sub-orchestrator, 2026-12-07) — completed, code 6e73d2c0 + 3a750067 on branch `sl-018-b`

- EN-2: SL-017 PHASE-07 (388d250f) is in the fork. Main copy `jj st`: SL-017
  holds uncommitted `src/packages.lisp` (also src/session/*, t/restart-state,
  t/saver, fixtures); of PHASE-02's files only `src/packages.lisp` overlaps:
  a merge point at landing (exports). EN-3: every named function re-read in
  the fork after SL-017 PHASE-07/08; all premises hold (design's
  `cell-holds-p` is `cell-holds-window-p`, the known variance).
- Tests (Sonnet `capsule-worker`; reason: verbatim EX-5 transcription with
  STD-001/002/003 adherence): 13 tests in t/context.lisp, `container-move-wm`
  and helpers in t/fixtures/wm.lisp. Red: 13 failed, all UNDEFINED-FUNCTION
  move-container-to-context. Seat-side test fixes after green: fixture
  `history-names` collided with t/commands.lisp's (renamed
  `seat-history-names`); hints set on a keyword, not the window; trailing test
  read `*rules*`.
- Code (pi `implement`, one run, 37 requests, ~$0.07): faithful to the design
  bodies; it diagnosed the three test defects correctly without editing t/.
- Negative controls (each restored byte-identical): (A) two `edit-tree` stores
  with a mint between → 0 failed (expected: VA-1 read and PHASE-05's fault
  tests guard it); (B) arrivals remembered for every seat → 1 failed
  (second-seat test); (C) `expect-departure` skipped → 1 failed (source-hint
  test); (D, after RV-084) `take-hint` on the destination before the checks →
  4 failed (refusal, no-op, hint, all-overlap tests).
- Review RV-084 (Codex gpt-6.2-sol, three rounds; round 1 stalled in a probe
  and was cancelled, then resumed): 8 findings, all verified. F-2 (major,
  tolerated): a move into the *current* destination gives a seat with no focus
  there its first focus (remember-window into an empty history). Unreachable
  from the commands; same as a quiet attach. **For reconcile:** design §
  Boundary conditions "the focus is left alone" holds only when the seat
  already has a focus there. F-8 fixed in src (both cells type-declared in
  `store-edited-trees`, checked on entry); F-1, F-3..F-7 test hardening.
- Gate (fork, fresh `nix develop`): `just gate` 7969 / 0, lint 0;
  `just perturb` exit 0, 19 pass. VA-1 read: apply order 6→10 as designed;
  only `edit-tree` and `store-edited-trees` write `cell-%tree` (rg);
  `detach-from-context` and `cell-remove-windows` behaviour unchanged
  (existing tests green). verify-vt (in the fork): PHASE-02 VT-1 PASS.
- The fork's HEAD was detached (after the seat's landing restore); commits
  made detached, then `sl-018-b` fast-forwarded to them (`git branch -f`,
  ancestor-checked). record-delta `--start 00eff0a1 --end 3a750067`.

### PHASE-05 (sub-orchestrator C3, 2026-12-07) — completed, code 8631a667 on branch `sl-018-b`

- EN-2: `jj st` in the main copy shows no edits to t/context.lisp or
  t/fixtures/ids.lisp. Fork HEAD was detached at the `sl-018-b` tip
  (3a750067); committed detached, then fast-forwarded the branch
  (ancestor-checked), as in PHASE-02.
- Tests (Sonnet `capsule-worker`; reason: criteria transcription where a
  fault must fire for the right reason): `signalling-minter`, condition
  `minter-fault`, `minter-fault-call-of` in t/fixtures/ids.lisp;
  `container-move-wm :minter`, `seat-histories`, `stale-history-entries` in
  t/fixtures/wm.lisp; two tests in t/context.lisp. Both fault on call 11
  (build draws 10, probed): early = the `:beside` grouping's `stamp-ids` in
  prepare; late = `add-context`'s context id in the tidy. Green at once, as
  expected. Seat-side: helpers moved to fixtures (STD-003), renamed.
- Negative controls (src/wm/context.lisp, each restored, `git diff --quiet
  -- src/`): (A) remember before forget/stores → 0 failed; (B) destination
  stored after remember → 0 failed (A and B reorder steps 6-9, which no
  fault can interrupt; design § What an unwind leaves: no seam there, VA-1
  forbids a hook); (C) tidy before remember → 1 failed (late test); (D) a
  write (`forget-cell-windows`) before the destination tree is prepared → 1
  failed (early test). C and D re-run by the sub-orchestrator on the final
  tests.
- Review (pi `judgement`, 30 requests, ~$0.05): call 11 confirmed by
  instrumentation for both. F1 (medium) early fault's provenance only
  counted → fixed: the same move without the hint must mint nothing. F2
  redundant destination assertion and tautological `saved` check → removed.
  "Source focus order differs from tree order" is in the fixture
  (`(:b :d :c :g)` vs tree order b c d g), not asserted (a literal-vs-literal
  check would be a tautology). Accepted.
- Gate (fork, fresh `nix develop`): `just gate` 7984 / 0, lint 0, unit 4.8 s
  of its 5 s budget (close); `just perturb` exit 0, 19 pass.
- verify-vt (fork): PHASE-05 VT-1 FAIL, `encode-restart-state` absent — the
  tests reach the codec through the `round-trip` fixture; and
  `move-container-to-context` / `recent-first` match only PHASE-02's header
  comment and test name. Keyword fix proposed to the seat; no keyword added
  to a comment.
- record-delta `--commit 8631a667 --force`.

### PHASE-03 (sub-orchestrator C4, 2026-12-07) — completed, code 4842766f on branch `sl-018-b`

- EN-1: PHASE-01, -02, -05 completed. EN-2: main copy `jj st` lists none of
  src/commands/commands.lisp, README.md, t/context.lisp, src/packages.lisp;
  the named functions re-read in the fork (fork HEAD detached at the
  `sl-018-b` tip; committed detached, branch fast-forwarded, ancestor-checked).
- Tests (Sonnet `capsule-worker`; reason: EX-5 transcription, STD-001/002/003,
  existing tests untouched): 14 tests in t/context.lisp § "The move and carry
  commands on the selected item". Red: 11 failing (21 checks), all behaviour
  (focused window moved instead of the container; carry switched on a
  refusal); 3 green at once (previewed window, float, attach: unchanged
  behaviour). EX-5's "no outline" case is covered by existing, untouched tests
  (carry-to-next-context-moves-the-window-and-the-user-follows-it,
  move-to-next-context-from-the-last-used-context-…,
  attach-to-next-context-attaches-as-well-…); not duplicated.
- Code (pi `implement`, one run, 20 requests, ~$0.02): design bodies verbatim
  (`cell-holds-window-p` for the design's `cell-holds-p`); no export needed (no
  test calls a new name); keymap untouched.
- Refactor (seat): Sonnet's `outline-above-focus` / `start-preview` duplicated
  t/commands.lisp's `select-up` / `preview-candidate`; those two and `wm-seat`
  moved unchanged to t/fixtures/wm.lisp (STD-003), the duplicates dropped.
- Negative controls (src/commands/commands.lisp, each restored, `cmp`):
  (A) root check dropped from item-to-adjacent → 0 failed: the move's own
  root no-op (PHASE-02 EX-4) and carry's follow guard mask it; kept per design
  (VA-1 read places it), flagged for audit; (B1) outline-arrived before
  focus-in-context → 3 failed (second-carry test); (B2) focus before the move →
  30 failed; (C) follow guard removed → 6 failed (refusal tests);
  (D, after review F2) outline-arrived outside the guard → 2 failed.
- Review (pi `judgement`, 25 requests, ~$0.05): no blocker/major. F1 (minor)
  "no outline after move" check was vacuous → now asserts the seat's selection
  is the same object (nothing written, DEC-214). F2 (minor) refusals did not
  check the selection → added (control D). F3 nit: "focused-window read before
  the move" has no test weight (history unchanged by a move); accepted, for
  audit. F4 nit: no-outline case covered by existing tests (above). F5 nit:
  VT-2 keyword `start-switch` reached via fixture → keyword fix proposed. F6
  nit: outline-arrived's no-seat guard unreachable; accepted.
- Gate (fork, fresh `nix develop`): `just gate` 8045 / 0, lint 0, unit
  4.9 s / 5 s (runs vary 4.7-5.2 s; one run printed "over its 5 s budget",
  advisory, exit 0; CHR-027). `just perturb` 19 pass on 4842766f (an earlier
  run failed once in keymap-shape-mode on SENDERS-REFUSE-AFTER-RIVER-FINISHES
  and WINDOW-APP-ID-IS-THE-ONE-RIVER-ANNOUNCED, unrelated headless tests; rerun
  green).
- VA-1 (seat read): `rg -w carry-window src t README.md` empty; one carry path;
  root exclusion only in item-to-adjacent; `git diff 8631a667 -- t/context.lisp`
  additions only; key table and defaults unchanged; four docstrings and README
  per EX-4.
- verify-vt (fork): VT-1 PASS, but `select-parent` matches only a section
  comment and `outlined-container` only test names (tests call `select-up`,
  `selected-container`); VT-2 FAIL, `start-switch` absent (`preview-candidate`).
  Keyword fixes proposed to the seat; no keyword added to code or comments.
- record-delta `--commit 4842766f --force`.

### PHASE-04 (sub-orchestrator C4, 2026-12-07) — completed, code 8a799ed1 on branch `sl-018-b`

- EN-1: PHASE-03 completed (4842766f). EN-2: main copy `jj st` lists no
  t/context-headless.lisp; helpers re-read in the fork as they stand (SL-017
  PHASE-12 not yet in it: merge point at landing).
- Test (Sonnet `capsule-worker`; reason: needs host river, which pi's jail
  cannot run, and exact STD-001 adherence): one case,
  `an-outlined-container-moves-to-the-next-context-and-keeps-its-arrangement`,
  binding its own keys (F5 select-parent, F6 move-to-next-context, F7
  next-context); `call-with-bound-session` sets the new-window policy. Red
  evidence: without the select-parent press, 6 failures ("the container's
  windows were not hidden"); restored. No helper added.
- Gates (fork, fresh `nix develop`, on 8a799ed1): `just gate` 8045 / 0, lint
  0, unit 4.9 s / 5 s; `just integration` 979 / 0, 72.8 s of its 75 s budget
  (close: the next headless test will likely exceed it); `just perturb` 19
  pass. No "Headless river did not start" this run.
- verify-vt (fork): PHASE-04 VT-1 PASS (keywords are the bound commands).
- VH-1 (user's live try of select-parent then carry-to-next-context) open.
- record-delta `--commit 8a799ed1 --force`.

### PHASE-02..04 landed on the line (seat, 2026-12-08)

- User: landing it (SL-017 halted before audit; the main copy had no
  uncommitted source). `jj rebase -r '00eff0a1..8a799ed1' -A @-` (undo:
  `jj op restore 58557fcb536a`): no conflicts. Line now: PHASE-02
  0c3759f9 + b11a4ec2, PHASE-05 a2348951, PHASE-03 15297c55, PHASE-04
  ecd0d3bb (bookmark `sl-018-b`), under the working copy. The "hax on
  bindings" commit (969d79d6, the earlier foreign commands.lisp edit) merged
  cleanly. Worktree HEADs are all detached, so no checkout moved.
- record-delta re-pointed for PHASE-02 (`--start c3094719 --end b11a4ec2`),
  05, 03, 04 (`--commit … --force`).
- Host gates on the line (fresh `nix develop`): `just gate` 8235 / 0, lint 0
  (unit 5.4 s, over its 5 s budget: advisory, CHR-027); `just integration`
  1036 / 0 (79.2 s, over its 75 s budget: advisory, new CHR-028); `just
  perturb` 19 pass. `rg -w 'remove-window|carry-window' src t` empty.
  `doctrine slice verify-vt 18` on the line: all 8 VTs PASS.
- Abandoned the stale PHASE-01 duplicate 00eff0a1 (no children, no bookmark)
  in jj; divergence of change vumkwlku gone.
- Bookmarks `sl-018`, `sl-018-b` and worktrees `.worktrees/sl-018`,
  `.worktrees/sl-018-b` remain. Remove only after main/stable are promoted
  past ecd0d3bb (check reachability first; delete bookmarks via jj).
- Next: `/audit SL-018`. Open for audit/reconcile: RV-084 F-2 (design
  wording on focus), PHASE-02 control A and PHASE-03 control A (0 red,
  guarded elsewhere), VH-1 (the user's live try).

## Autonomy log

- PHASE-01 · decided · control B changed from "reitem keeps marks for
  containers" to "collapse drops the survivor's marks": an inserted
  container's child is built fresh by `child`, so the planned control could
  not turn any test red (Sonnet's finding, confirmed in tree.lisp).
- PHASE-01 · decided · forked although the main copy is dirty (foreign files
  only); the fork's base is an explicit committed revision.
- PHASE-01 · finding · pi's jail cannot run git in the fork (its `.git` file
  points to the main repo's `.git/worktrees/`, outside the jail); the seat
  runs git diff / commit itself.
- PHASE-02 · Sonnet · tests: reason, verbatim EX-5 transcription; resumed once
  for RV-084 test hardening.
- PHASE-02 · decided · fixed three test defects pi diagnosed (helper name
  clash, keyword hint target, `*rules*` read) as test fixes, not behaviour.
- PHASE-02 · decided · RV-084 F-2 tolerated (unreachable boundary; matches
  quiet-attach semantics); design wording flagged for reconcile.
- PHASE-02 · decided · named move-container-to-context in the test section
  header so VT-1's keyword check attributes the tests (called via a fixture).
- PHASE-02 · decided · fast-forwarded `sl-018-b` to commits made on a detached
  HEAD (ancestor-checked; no ref deleted).
- PHASE-02 · decided (seat) · VT-1 keyword `move-container-to-context` →
  `move-container`, the fixture the tests call (envelope: fix a VT's
  keywords). The header comment naming the function (3a750067) stays as
  documentation; it no longer carries the VT. PASS re-checked in the fork.
- PHASE-02 · flagged for reconcile · RV-084 F-2 (major, tolerated): a move
  into the current context gives a seat with no focus there its first focus;
  design says "the focus is left alone". Unreachable from the commands.
- PHASE-05 · Sonnet · tests: reason, criteria transcription with
  right-reason faults (exact minter call).
- PHASE-05 · decided · committed on the detached fork HEAD (at the branch
  tip) and fast-forwarded `sl-018-b`, per PHASE-02 precedent.
- PHASE-05 · decided · moved `minter-fault-call-of` and `seat-histories`
  (was `two-seat-histories`) from t/context.lisp into fixtures (STD-003).
- PHASE-05 · decided · RV-less pi review F1 fixed (no-hint twin proves the
  grouping mints); F2 redundant/tautological checks removed.
- PHASE-05 · decided · controls A and B (reorders within steps 6-9) turn no
  test red; accepted per design (no seam, no hook allowed), not reshaped.
- PHASE-05 · proposed (seat) · VT-1 keywords → move-container, :minter,
  signalling-minter, alphabet-minter, round-trip, seat-history-names,
  stale-history-entries (drop encode-/decode-restart-state, recent-first,
  move-container-to-context: reached via fixtures, or matched only by
  PHASE-02 text).
- PHASE-05 · decided (seat) · VT-1 keywords set to what the fault tests call:
  move-container, :minter, signalling-minter, alphabet-minter, round-trip
  (the codec round trip, encode then decode), seat-history-names,
  stale-history-entries. PASS re-checked in the fork.
- PHASE-03 · Sonnet · tests: reason, EX-5 transcription with the existing
  tests untouched.
- PHASE-03 · decided · moved select-up, wm-seat, preview-candidate from
  t/commands.lisp to t/fixtures/wm.lisp (STD-003) in place of Sonnet's
  duplicates.
- PHASE-03 · decided · review F1/F2 fixed (selection unchanged after a move
  and after a refusal); F3, F6 accepted; F5 → keyword proposal.
- PHASE-03 · flagged for audit · control A (root check dropped) turns no test
  red: redundant with the move's root no-op and the follow guard; kept per
  design.
- PHASE-03 · proposed (seat) · VT-1 keywords → carry-to-next-context,
  move-to-next-context, select-up, selected-container; VT-2 →
  attach-to-next-context, preview-candidate, window-closed-p,
  carry-to-next-context (`attachable` matched only pre-existing
  attachable-p tests).
- PHASE-04 · Sonnet · headless test: reason, host river needed (pi's jail
  cannot run integration) and STD-001 adherence.
- PHASE-04 · flagged · integration suite at 72.8 s of its 75 s budget; unit
  suite 4.7-5.2 s of 5 s (CHR-027).
- PHASE-03 · decided (seat) · VT-1 keywords → carry-to-next-context,
  move-to-next-context, selected-container; VT-2 → attach-to-next-context,
  preview-candidate, window-closed-p, carry-to-next-context (the names the
  tests call; select-parent/outlined-container matched only comments or test
  names; start-switch is reached through preview-candidate). All slice VTs
  PASS in the fork.

## Audit (seat, 2026-12-08) — RV-086

- Code read against every design body; matches. Conformance: 14
  conformant, 0 undelivered, undeclared t/commands.lisp and
  t/fixtures/ids.lisp (F-2).
- Gates in the main copy: `just gate` 8235 / 0, lint 0; `just integration`
  1036 / 0 (78.9 s). Then another session's uncommitted
  t/restart-state.lisp (calls undefined `restored-minter`) broke the style
  perturbation and `doctrine check gate` there. Re-run on the committed line
  f4157744 in a detached scratch worktree (git worktree add --detach, removed
  after): `doctrine check gate` exit 0; `just perturb` 18 pass,
  new-window-policy FAIL on a session-script test, then the row passed alone
  twice (F-9, ISS-023). `doctrine slice verify-vt 18`: 8 / 8 PASS.
- Dispositions: F-1..F-4 design-wrong (brief); F-5, F-6 tolerated (the
  zero-red controls); F-7, F-9 follow-up (CHR-027/028, ISS-023); F-8
  aligned: VH-1 met by the user ("works good. VH met") after the live
  runsheet. RV-086 concluded; slice status started → audit → reconcile.

## Close (seat, 2026-12-08)

- Rollup 5/5; RV-086 done · await=none; REV-022 done. `doctrine check gate`
  on the committed tip (detached scratch worktree, fresh `nix develop`):
  8249 checks / 0 failed, lint 0.
- Harvest: nothing new; the audit's two lessons were already memories
  (gate in a separate tree while another session is mid-edit; `just
  perturb` is the POL-002 gate).
- SL-018 → done; IMP-077 resolved (fixed).
- Still open: bookmarks `sl-018`, `sl-018-b` and worktrees
  `.worktrees/sl-018`, `-b` until main/stable pass ecd0d3bb; CHR-027,
  CHR-028, ISS-023.
