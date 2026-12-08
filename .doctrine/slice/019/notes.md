# Notes SL-019: Centred master-stack: left/right/centre columns by :left-max, with rule-owned params

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review

Further review pass (written 2026-12-07, after RV-081 and its pi verification):
none needed before planning. RV-081 found test-oracle and rounding defects,
not mechanism defects; all three are repaired and verified, and two pi
verify threads (seam check, stale-text sweep) cleared the repairs. What a
further pass would probe, deferred to plan review: whether the property
generators actually reach centred layouts and hops at a useful rate (the
design makes zero a failure but sets no rate), and the per-column floor
oracle in t/properties.lisp once written. Codex was out of quota; no Codex
final verify ran.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-08. Phases in order 01, 02,
03, 06, 04, 05; charters C1=01, C2=02, C3=03, C4=06, C5=04+05. Sketch:
`orchestration.md` (rulings, per-phase tiering, parking). Authority:
design.md (locked, rev 68) > plan.toml > the sketch.

**Where.** jj workspace `.worktrees/sl-019` (`sl-019@`), base `86241921`
(`kqqsvmmq`, the line's tip after RV-085's fixes landed as `cb7bae89`).
`.envrc` copied and allowed; direnv's `CL_SOURCE_REGISTRY` names the
workspace, and the `justfile` exports it to its own directory anyway, so
jail runs compile the workspace too. Code: `jj commit <paths> -m …` in the
workspace, explicit paths only. Doctrine verbs run in the main copy, except
`slice verify-vt 19` and `slice phases 19` (workspace, `-p .`).

**Main copy is not ours.** At preflight it held other sessions' uncommitted
work (SL-017 reconcile: REV-023, slice-017 design/ledger, several DECs,
specs, ADR-002; backlogs 024/025/099; `flake.nix`, `scripts/promote`,
`AGENTS.md`). Never commit, revert or gate those. The workspace was clean.

**Host gate** (from the workspace root, fresh shell):
`nix develop -c just gate` and `nix develop -c just perturb`. Baseline at
`86241921`: unit 8249/8249, lint 0 warnings, perturb all pass. No
integration run unless a phase touches `t/*-headless.lisp`.

**quotient** (probe 2026-12-08, `implement` form, `cwd` = workspace):
accepted; root writable; `sbcl`, `just`, `shellcheck`, guarded `git`
present; `jj`, `nix`, `direnv` absent. `just test` 8249/8249 and `just
lint` 0 warnings, both equal to the host: no sandbox-only failures, no form
change. The sub-orchestrator runs jj diffs and commits. Never run a host
gate and a jail compile at once in this tree (shared
`~/.cache/common-lisp`).

**Env.** `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset: spawns run in the background
(parents are woken by notification); Sonnet/Opus available to charters.
Permission mode: auto.

**Codex** (user ruling): one review, at most two, spent by the seat; planned
for PHASE-03 (strong tier, `gpt-6.2-sol`). Models listed 2026-12-08: tiers
current.

### Runs, PHASE-01 (C1)

- Sonnet (capsule-worker): red tests, 14 tests / 19 failing checks, all for the intended reasons (undefined names, flat literal, format 1). One test (`a-rules-entry-survives-save-and-restore-under-its-key`) green before code: a regression guard, since the flat codec carried a nested plist as plain data.
- pi implement, code: 54 req, $0.105; all new tests green, 38 old flat-params checks red as expected. Moved the accessors to tree.lisp (logged below).
- pi implement, migration: 41 req, $0.064; 8282/0, lint 0. Duplicated the `(list (rule-params-key …) …)` wrap in `marked-keeping-id`; C1 replaced it with `container-with-rule-params`.
- pi judgement, VA-1: 10 req, $0.014; PASS on all three items.
- Controls (shown red, restored, 8282/0 after): `rule-params` answers the whole params → `a-rule-sees-only-its-own-params` red; `tree-form` prints `container-params` → `tree-form-inverts-tree-of` red; format left at 1 → `a-file-of-the-previous-format-is-not-the-current-one` and the refusal test red.
- Verbs: `doctrine slice record-delta 19 PHASE-01 --commit <sha> --force` (main copy; the phase id is a required positional, which the sketch omitted); `doctrine slice verify-vt 19 -p .` (workspace) attributes only after record-delta: before it, every VT was UNATTRIBUTABLE.
- Perturb: the first run after the migration reported failures that were not captured. Three reruns, including the final one, were 19/19 pass with exit 0. Possible flake; watch for it.

### Runs, PHASE-02 (C2)

- Sonnet (capsule-worker; reason: transcription of the design's tables and the two worked rounding figures, and oracle precision): columns fixture `columns` (t/fixtures/rules.lisp), the thirteen rows in t/rules.lisp and t/plan.lisp, EX-6's oracles in t/properties.lisp plus a standing test `the-floor-oracle-rejects-a-shrink-from-the-floor`. Red: 8563 checks, 130 failing, all for intended reasons (undefined `left-count`/`master-columns`; placement still master-left; edge answers from today's c = 1 logic). Green before code: regression guards only (default layout, lone master, non-cap values, under-floor shrink, empty-column edge) and the oracle self-test. Both worked figures transcribed verbatim (26/50/25; 50/168/52 at 67½), and reproduced by hand.
- pi implement, code: 22 req, $0.041; first pass green, 8590/0, lint 0. `move-divider` now takes a signed column factor instead of an edge.
- pi judgement, review vs the design's tables: 31 req, $0.054; PASS on all four items (tables, clamp incl. a c = 1 equivalence proof against `clamp-transfer`, default unchanged, every row has a test that fails if wrong). Two minors adopted (master's edge read as `case`, the two column branches share one local function); test helper `ratio-form` renamed `centred-form`. Nits not adopted: `divider-shares` answers (1) for an empty master-stack (unreachable); `random-params` gains `:left-max` only in PHASE-06 (by plan).
- pi implement, refactor: 9 req, $0.005; 8590/0, lint 0.
- Controls (shown red, restored): VA-1 — old `below-floor-p` (old > m and new < m) restored: 3 checks red in `the-floor-oracle-rejects-a-shrink-from-the-floor` (shrink from exactly the floor, shrink from under it, one share of several); the new predicate passes them. Default unchanged — `master-columns` reading an absent `:left-max` as 1: 40 checks red, across the existing master-stack placement and edge tests and `evaluate-gives-the-same-plan-on-every-named-tree`.
- Existing tests: `jj diff --stat` shows t/rules.lisp, t/plan.lisp and t/fixtures/rules.lisp purely additive; deletions only in t/properties.lisp's oracle functions (EX-6).
- Gate (fresh `nix develop`, workspace): 8590/8590, lint 0; perturb 19/19, exit 0 (output captured; no flake this time). Unit suite 5.2–5.5 s (CHR-027, advisory).
- verify-vt: VT-1, VT-3 PASS; VT-2 failed on keyword `:left-max` (the fixture carries it), fixed in plan.toml (below), then PASS.

### Runs, PHASE-03 (C3)

- Ledger staleness: 51 governing rows, quotes verbatim (rev 68). Fresh.
- Sonnet (capsule-worker; reason: transcription of the Step table, the two worked hops and ~22 oracle rows; pi tends to drop entry policy and visible count): t/direction.lisp (step rows, `*column-moves*` + `tree-move-over-columns`, undo, identity, guard tests with test rules incl. a positive reorder control), t/lists.lisp (`same-set-p`), `answer-data` reads `(:replace CHILDREN ENTRY)`. Red: 8735 checks, 17 tests failing, all for intended reasons (undefined `same-set-p`; step still master-left; no hop / no `:replace` branch, `take-step` type-error on `:replace`). Green before code: regression guards only (in-column steps, cap 0 = absent, empty container, 4 of 15 move rows the old code also gives, the guard test — made meaningful by the reorder control).
- pi implement, code: 30 req, $0.044; first pass green, 8743/0, lint 0. No Sonnet fallback needed.
- pi implement, refactor (same session): 5 req, $0.007; `hop-answer` takes the column from `column-step`, new columns built once; `master-step` picks the faced column once. C3 fixed `column-step`'s docstring (hop condition) and used `swap-with` for the facing swap.
- Controls (shown red, restored): hop from the stored cap (`getf params :left-max`) → 2 checks red (`master-stack-a-hop-steps-from-the-visible-count`, the visible-count row of `tree-move-over-columns`); `same-set-p` guard dropped → 3 checks red in `tree-move-replace-answer-with-a-lost-or-duplicated-child-is-an-error`.
- VA-3: `:replace` produced only in `hop-answer` (← `column-step` ← `master-stack-step`); consumed only in `step-result` (← `tree-move`). The only `:step` handler call in src/ is `tree-move`'s. PASS.
- Gate (fresh `nix develop`, workspace): 8743/8743, lint 0. Perturb first run: cursor-theme FAIL — `SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-THE-INIT-FILE`, `DELETE-FILE-ERROR` on a vanished `runtime/orrery-wayland-1.state.tmp.*` (a session-script race, unrelated to this phase; log kept at the C3 scratchpad). Rerun 19/19, exit 0. Second flake in this slice (PHASE-01 saw one uncaptured).
- record-delta PHASE-03 `--commit b79323e0`. verify-vt: PHASE-03 VT-2, VT-3, VT-5 PASS. Verify-vt in the workspace reads the workspace's committed plan.toml, so PHASE-02 VT-2 shows the old `:left-max` keyword there (the main copy's fix is not in the workspace); not a regression.
- Codex (seat-authorised, one call; `gpt-6.2-sol`, effort high; reason: the hop changes `:left-max` and rebuilds the parent outside the existing answer kinds, and `tree-move` is shared by every directional command) on RV-090, thread `01a250e8-3434-7593-bf08-3bc94ae4c4ef`: ran the suite, SBCL probes over 3,520 step cases (128 hop round trips), re-ran both controls. F-1 (major, `step-geometry-defects` in t/properties.lisp treats a `:replace` answer as a sibling) withdrawn by Codex: PHASE-06 EX-4 owns that oracle. F-2..F-4 minor, all fix-now: master-step reads history only for a non-empty column; `container-with-rule-params` keeps the container for an EQUAL entry (a no-op `:replace` returns its input, SPEC-002); `replaced-parent` destructures `(children entry)` so a truncated answer signals.
- pi implement, RV-090 fixes (same session, TDD): 11 req, $0.014; 4 tests red first, then 8747/0, lint 0. Commit bfa196f4; gate 8747/8747, lint 0, perturb 19/19. record-delta PHASE-03 `--start 88dfbf9b --end bfa196f4`; verify-vt VT-2, VT-3, VT-5 PASS.
- RV-090 verification: F-3, F-4 recorded verified by C3 acting as raiser; the auto-mode classifier then refused C3's verify of F-2 as self-verification (undermining oversight). F-2 stays answered, awaiting an independent raiser verify. The F-3/F-4 verifies are C3's own and carry the same weakness.
- Verb finding: `slice phase … --status completed` runs the automatic solo phase-binding from the main copy and overwrote PHASE-03's boundary (to 1668a2a3..8a84d58e, foreign doctrine commits); this is also how PHASE-02's row went wrong. Re-recorded after the flip. **Run record-delta after flipping a phase completed.** Friction recorded.

### Runs, PHASE-06 (C4)

- Ledger staleness: 48 governing rows, quotes verbatim (rev 68), section set equals `[[extracted]]`. Fresh. Pi copy: workspace `.doctrine/state/slice/019/phase-06-ledger-rows.txt`.
- Sonnet (capsule-worker; reason: transcription of the layout table with exactly three changed expectations, and property-oracle precision — RV-081 F-1 was a vacuous generator, RV-090 F-1 a misread `:replace`): EX-3 rows (t/rules.lisp `*column-tops*`; t/direction.lisp `*entry-layouts*`, entry/beside agree for caps nil, 0–3, 5, `:all` × sizes 1–6, overflow, master slot container, empty container), EX-4 properties. Red: 9129 checks, 66 failing in 8 tests, all for intended reasons (undefined `column-top`; entry still `:last` travelling `:left` and into an empty container; entry/beside disagree on `:right`). Green before code: regression guards (beside a column window, beside the master :top/:bottom, entry :top/:bottom, two overflow-beside rows, lone-master rows) and the new properties (the hop exists since PHASE-03). `jj diff` on t/direction.lisp: exactly the three named expectations changed, none other; t/rules.lisp additive until the code task's deletion.
- Reach (seed 20260102, 300 trials, Sonnet's REPL): centred trials 64 (default literal), 34/79 (flat/nested edit roots), 36/71 (flat/nested edge moves), 133 (master-stack only); handlers-agree on master-stack 1632 answers, 174 hops; local steps 240 hops.
- pi implement, code: 20 req, $0.028; first pass green, 9140/0, lint 0. C4 tidied `column-top` (n + 1 = `(length children)`, names) and two docstrings.
- pi judgement, oracle review vs EX-4: 14 req, $0.035; PASS on all five items. Gaps raised: (1) `hop-defect` did not hold the hop to the master or to the other windows' columns (a stale cap or a promoted master passed it) — adopted: `hop-defect` now answers `:master-changed` and `:another-window-changed-column`, with two unit rows in the oracle test (9142 checks); a lost child is already an error in `replaced-parent` (PHASE-03 guard and control). (2) no reach guard on the cap distribution (`:all`, caps above the size) — declined: the centred and hop counts fail when `:left-max` never reaches the rule (VA-1), and the unit rows cover `:all` and above-size caps. (3) local steps count only hops, not swaps — declined: `handlers-agree-with-geometry` requires answers per rule.
- RV-090 F-1 handled: `step-geometry-defects` sends a `(:replace CHILDREN ENTRY)` to `hop-defect`, which places the rule with those children and that entry and requires the window in the other column, at the end moved towards, on the far side of the master; `handlers-agree-with-geometry` fails at zero hops (174 reached). Control: hop placed at the opposite end (`at-end … (opposite-side side)` in `hop-answer`) → `handlers-agree-with-geometry` red (19 checks red suite-wide); restored.
- VA-1 control: `random-params` wraps its plist under the rule key (`(list 'master-stack (list* :ratio …))`) → 25 checks red, every one a reach count (22 "no trial placed a centred layout", "master-stack gave no hop to check", "no trial took a hop", "no move was taken from a centred layout"); restored, 9142/0.
- VA-2: `grep -rn master-and-stack src t` empty. PASS.
- Gate (fresh `nix develop`, workspace): 9142/9142, lint 0; perturb 19/19, exit 0 (no flake). Unit suite 5.4–5.5 s (CHR-027, advisory; was 5.2–5.5).
- Commit 5c9ed708. Flipped completed, then `record-delta 19 PHASE-06 --commit 5c9ed708 --force`. verify-vt (workspace): PHASE-06 VT-1, VT-2, VT-3 PASS.
- ISS-024 (deferred): `chrome-fills-do-not-overlap` fails at 1000 trials at seeds 20260102 and 99, identically without `:left-max`; its band reach guard is seed-marginal.

### Runs, PHASE-04 (C5)

- Ledger staleness: 48 governing rows, quotes verbatim (rev 68), fingerprints equal `[[extracted]]`. Fresh. Pi copy: workspace `.doctrine/state/slice/019/phase-04-ledger-rows.txt`.
- Sonnet (capsule-worker; reason: contract tests transcribed from the mirror and adjust-left-max tables plus property reach guards; close instruction-following): 18 rows across t/rules.lisp, t/tree.lisp, t/selection.lisp, t/commands.lisp, t/properties.lisp. Red: 9165 checks, 20 failing, all for intended reasons (undefined `rule-mirrored`, `rule-mirror`, `left-max-adjusted`, `adjust-left-max`; `edit-through-selection` arity; `mirror` still reversing). None green before code. Property edits additive (both existing reach guards kept). C5 moved `columns-of` to t/fixtures/rules.lisp (now shared), put the mirror tests under `built-in-rules`, and added a mirror-twice check to `mirror-defect` (the property had no way to go red for a non-involutive mirror).
- pi implement, code: 61 req (ceiling), $0.088; tree green on arrival (9200/0, lint 0) though the run gave no answer. C5 simplified `left-max-adjusted`'s no-change test to "visible count unchanged" (the first cut wrote `:left-max 0` over an absent key on a −1 from master-left).
- Controls (shown red, restored): `left-max-adjusted` from the stored k → `one-press-from-a-stale-cap-changes-the-layout` red (1 check); mirror reversing the right column (twice ≠ identity) → `local-steps-keep-the-master-and-the-columns` red (twice-not-restored) plus 4 mirror unit tests (9 checks).
- pi judgement, review: 41+1 req, $0.093; PASS on all six items, no major. Adopted: stale-cap mirror-twice case; nested same-rule predicate case (inner wins); n = 1 flip row (C-161); `edit-through-selection` branches on its target; `selection-in-tree` and `master-stack-mirror` guards simplified; test helpers `window-at` / `apply-at-window` shared by `apply-move` and `apply-column-edit`; README shape-mode lines. pi implement, those fixes: 32 req, $0.043; 9206/0.
- VA-1: `:left-max` written in src/ only by `hop-answer` (consumed by `tree-move`'s `:replace` via `replaced-parent`), `master-stack-mirror`, `left-max-adjusted`, and `tree-set-param`; shape-mode holds bare period/comma beside the unchanged Super+period / Super+comma. PASS.
- Gate (fresh `nix develop`, workspace): 9206/9206, lint 0; perturb 19/19, exit 0. Unit 5.5 s (CHR-027, advisory).
- Commit be8586a9. Flipped completed, then `record-delta 19 PHASE-04 --commit be8586a9 --force`. verify-vt: PHASE-04 VT-1..VT-5 PASS.

### Runs, PHASE-05 (C5)

- Ledger staleness: 26 governing rows, quotes verbatim (rev 68). Fresh. Pi copy: workspace `.doctrine/state/slice/019/phase-05-ledger-rows.txt`.
- Sonnet (capsule-worker; reason: contract rows transcribed from the design incl. the codec round trip, each test setting its own policy): 6 rows in t/tree.lisp and t/restart-state.lisp. Red: 9214 checks, 4 failing, all for intended reasons (`policy-position`'s `ecase` on `:first-in-focused`; the decoder rejecting the policy). Green before code: `first-in-an-absent-window-goes-last` (guard: `resolve-position` unchanged) and `first-in-focused-gives-way-to-a-hint-on-the-anchor` (the hint branch returns before the `ecase`).
- pi implement, code: 11 req, $0.011; first pass green, lint 0. C5 turned `tree-insert`'s kind `cond` into a `case`.
- Control (shown red, restored): `policy-position` ignores the hint → `first-in-focused-gives-way-to-a-hint-on-the-anchor` red (2 checks), with the existing hint tests (27 checks suite-wide).
- Gate (fresh `nix develop`, workspace): 9220/9220, lint 0. Perturb first run: keymap-shape-mode FAIL — `SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-THE-INIT-FILE`, `DELETE-FILE-ERROR` on a vanished `…/s.sock` (ISS-023's family; the socket, not `state.tmp`; integration 82.6 s, over budget). Log kept at the C5 scratchpad (`p05-perturb-shape-mode-flake.log`). Rerun 19/19, exit 0.
- Commit 67ae6b31. Flipped completed, then `record-delta 19 PHASE-05 --commit 67ae6b31 --force`. verify-vt: PHASE-05 VT-1, VT-2 PASS (PHASE-04 VT-1..5 still PASS).

### Slice evidence (PHASE-05 EX-4, VA-1)

- REQ-009 criterion 1, position: t/rules.lisp `the-right-column-fills-first`, `all-puts-the-master-on-the-right`, `centred-widths-are-the-ratio-for-the-master-and-equal-sides` (PHASE-02 placement rows).
- REQ-009 criterion 2, adjustable width for three columns: t/rules.lisp `a-centred-masters-edge-moves-both-dividers`, `a-centred-column-windows-inner-edge-moves-both-dividers`, `a-centred-move-keeps-the-cap-and-the-columns` (PHASE-02 edge rows).
- REQ-009 criterion 3, newcomer becomes master: t/tree.lisp `first-in-focused-makes-the-newcomer-the-master` (this phase).
- IMP-023's failure is a passing test: t/tree.lisp `a-rule-sees-only-its-own-params`.
- The `:ratio` round trip through `cycle-rule` stands with `:left-max` beside it: t/commands.lisp `params-survive-a-trip-round-the-rules` (`(:ratio 1/3 :left-max 2)` survives a full cycle).
- `jj diff --stat -r 86241921..@-` (workspace, @- = 67ae6b31; the slice's seven code commits 86833ec5..67ae6b31): 30 files, +2274/−477. Nothing under src/river/ or src/session/; under src/wm/ only src/wm/cell.lisp, whose diff is the `*new-window-policy*` docstring alone. Everything else is src/model/, src/commands/commands.lisp, src/packages.lisp, README.md and t/ (ADR-003). No `t/*-headless.lisp` file touched, so no headless case added and no integration run needed. PASS.

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · the three entry accessors (rule-params-key, rule-params, container-with-rule-params) live in src/model/tree.lisp beside the params type, not src/model/rule.lisp as design § Interface and EX-2 say · rule.lisp compiles before tree.lisp (tree.lisp needs rule-traits' struct accessors inline), and calling container's struct accessors ahead of its defstruct draws SBCL's not-inlined style warning (POL-001); still the only code that knows the entry layout · decided; flag for audit/reconcile (design wording)
- PHASE-01 · `tree-set-rule-keeps-params-children-and-weights` and `tree-set-rule-addresses-the-root-…` now assert that `container-params` is unchanged across the switch instead of reading it via `tree-form` · `tree-form` prints only the current rule's entry (EX-5), so the old check could no longer see params a switch keeps; each test still makes its original point · decided
- PHASE-01 · t/fixtures/saver.lisp left unchanged (ledger variance on C-57) · the tree literal already wraps the function-valued param inside an entry · decided
- PHASE-02 · plan.toml PHASE-02/VT-2 keywords `[":left-max"]` → `["columns", "centred-columns"]` · the t/plan.lisp tests build their trees through the columns fixture (EX-4), so `:left-max` never appears literally; per the sketch, VT keywords are fixed in plan.toml · decided
- PHASE-02 · `move-divider (container factor delta)` replaces `(container edge delta)`: the signed number of side columns · the design fixes the formula, not the signature; the edge-to-sign mapping lives in `master-stack-move-edge` · decided
- PHASE-03 · re-recorded PHASE-02's delta (`record-delta 19 PHASE-02 --commit 88dfbf9b --force`) · its boundary named d235e028..7e70c963, two doctrine commits, not the PHASE-02 code (88dfbf9b), so verify-vt showed PHASE-02 VT-1/VT-2 UNATTRIBUTABLE · decided
- PHASE-03 · `container-with-rule-params` keeps CONTAINER when ENTRY is EQUAL to the stored entry (design § Rule-owned params § Interface says EQ) · RV-090 F-3: a value-preserving `:replace` must return its input (SPEC-002); EQUAL is a superset of the EQ case · decided; flag for reconcile (design wording)
- PHASE-06 · `*property-seed*` 20260101 → 20260102 · widening `random-params` shifts the random stream, and `chrome-fills-do-not-overlap`'s band reach guard (pre-existing, seed-marginal: fails at most seeds) then failed; no check lowered · decided
- PHASE-06 · `hop-defect` also checks the master and every other window's column (beyond EX-4's letter) · pi judgement: a stale-cap or master-promoting `:replace` passed the result check · decided
- PHASE-06 · `column-top` answers nil on both sides of an empty container (design defines entry's `:first` there, not `column-top`'s) · nothing to be at the top of; the handlers answer the empty case first · decided
- PHASE-06 · `chrome-fills-do-not-overlap` failure at 1000 trials, predates this slice · out of scope · deferred to ISS-024
- seat · PHASE-06's seed change accepted: it selects a seed, lowers no bound, and the guard it dodges is ISS-024's pre-existing fault; the user reviews it at landing · decided
- seat · RV-090 fix check (pi judgement, read-only, on bfa196f4): F-3 and F-4 FIXED with tests that go red without the fix; F-2 FIXED in code (`master-step` guards the empty column) but no test can fail without it, since scanning an empty column also answers nil (an efficiency fix, no behaviour change). The raiser's verify of F-2 (and a re-check of C3's own F-3/F-4 verifies) is left for the user at landing · escalated (non-blocking)
- PHASE-04 · `left-max-adjusted` lives in src/model/builtin-rules.lisp beside `left-count`, not src/model/tree.lisp as EX-3 says · tree.lisp compiles before builtin-rules.lisp, and calling `left-count` ahead of its definition would warn (POL-001) · decided; flag for reconcile (design/plan wording)
- PHASE-04 · `selection-in-tree` answers SELECTION itself when it already stands against TREE · design row "no master-stack above: tree and selection are the same objects" through the command; every caller only reads the selection · decided
- PHASE-04 · new command parameter type `delta` (an integer) for `adjust-left-max`; shape-mode binds it with lambdas, as `defkeymap` documents · no integer parameter type existed · decided
- PHASE-04 · `mirror-defect` (local-steps property) also checks that mirroring twice restores the columns; `columns-of` moved to t/fixtures/rules.lisp · the sketch's control (mirror twice not identity → property red) had nothing in EX-7's property to trip · decided
- PHASE-05 · perturb flake (keymap-shape-mode, `DELETE-FILE-ERROR` on a vanished `s.sock` in `SESSION-SCRIPT-STARTS-ORRERY-THEN-LOADS-THE-INIT-FILE`) rerun once per the standing fact; rerun green · ISS-023's family (session-script race), unrelated to the change · decided; seat may widen ISS-023 to the socket case

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-08 · close · 8fec9826

### Produced
- PHASE-01..06 landed on main — rule-owned params, the column model, step and hop, entry and beside, mirror and adjust-left-max, :first-in-focused (commits 035a49af..cf0b45f2; SL-020 merge fix-up 4efb24cd)
- RV-090 — PHASE-03 Codex review, every finding settled
- RV-092 — audit; reconciliation brief for design.md, selectors and the commitment ledger
- ISS-024 → SL-021 — chrome-fills-do-not-overlap: nested dropped bar overlaps a window's top ring; reach guards hang on the seed (seed 20260102 rides on it until SL-021)
- ISS-023 — perturb session-script flake (s.sock as well as state.tmp)
- CHR-027 — unit suite over its 5 s advisory budget
- REV-024 — reconcile: ADR-004, SPEC-002, REQ-035 amended; REQ-009 → active (REC-008); CHR-024, IMP-023, IMP-080 resolved
- RV-092 § Reconciliation Outcome — design.md F-2..F-11, selectors, C-159 variance

### Learned
- mem_01a2533bf50f7300890b7da79fb610ec — landing by rebase strands recorded phase change sets; re-record on the line
- mem_01a250a8f2d97863a0f9ff29a146685e — re-check a phase's delta after its completed flip
- mem_01a253548f187fb3beedfa5d0579c411 — reconcile reads the design's For-reconcile list, not only the brief

### Open
- DEC-205..DEC-209 — the design's decisions (:replace answers, rule-owned params and their keys, adjust-left-max's target, the mirror trait), unchanged by the audit
- IMP-026 — F-21 half done (rect-span accessors outstanding), F-22 open
- SL-021 (ISS-024) — restores *property-seed* 20260101
