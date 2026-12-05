# Notes SL-007: SL-004 review refactor: test independence, real-WM properties, fixtures, model shape, tree-edit naming

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review passes

Informal passes on the design run (2026-12-05), each after the one before:

- r1: the inquiry, by GPT and pi.
- r2: pi on the draft.
- r3: GPT on the draft.
- r4: pi, verify-only. It confirmed all 19 items from r2 and r3, and found two
  contradictions between sections. Both are fixed at run rev 40.

No further pass is needed. The findings narrowed from mechanism (r1) to slips
in the recipe (r3, r4). The phases' red/green tests catch slips at that level.

## Implementation run

Seat: /super-orchestrator, 2026-12-05. Charters C1–C7 per
`orchestration.md`. Every charter reads this section; it is not restated.

### Host gate (authoritative)

- After every phase: `just gate` (unit tests + zero-warning lint, POL-001)
  and `just integration` (headless river). From PHASE-03 on, also
  `just style-independence`. Run on the host, from the main working copy;
  the session PATH already carries the current dev-tools.
- Baseline (oooqkwxl, 2026-12-05): `just gate` 3249 checks, 0 warnings,
  3.2 s; `just integration` 415 checks, 27.6 s.
- End of phase: `doctrine slice verify-vt SL-007`.

### pi sandbox (quotient forms, rebuilt and approved 2026-12-05)

- The write form runs `just test` (3249/3249) and `just lint` (0 warnings).
  pi workers may run both, and targeted tests, themselves.
- Known gap: `just integration` hangs in the jail (river never starts; no
  `XDG_RUNTIME_DIR`, no session bus). Never give a pi worker integration;
  the sub-orchestrator runs it on the host. Not a form gap to widen.
- `jj` is absent in the jail: pi never commits. The sub-orchestrator commits
  on the host, by explicit path.

### Other writers

- SL-008's session shares this working copy. Its files, SPEC-001, SPEC-002,
  DEC-069 and DEC-077 are not ours: never commit, revert or edit them.
  Another writer in a phase's `src/` or `t/` files is an interrupt.
- `.doctrine/review/031/review-031.toml` was dirty at preflight and is not
  the seat's; leave it.

### Operator rulings

- Permission mode: auto (the human, 2026-12-05).
- RV-030 stays unconcluded (the user waived the design review).
- Background tasks enabled; spawn depth default.

### Phase results (C1)

- PHASE-01 (ruknnzsz 362ffe6a): VA-2 host `just gate` 3249 checks, 0 warnings; `just integration` 415 checks green. VA-1: t/ diff line multiset — removed == added except file headers/in-package; check count = baseline. VA-3: isolation load (`.doctrine/state/slice/007/isolation-load.sh`, fresh image per file, negative control caught `random-side`, `*built-in-rules*`, `with-switcher-test-mode` in a probe file) — all 32 files clean; no extra moves. verify-vt PHASE-01 VT-1..3 PASS.
- pi passes: PHASE-01 implement (deepseek-flash) $0.09, 61 requests, hit the 60-request ceiling after finishing the work and gates but before answering; tree verified directly, no continuation needed.

- PHASE-02 (pspkowtx d28d0f33): host `just gate` 3212 checks (−37: the EX-9 deletions, 28 checks in 10 tests + 8 assertions, + the duplicate tabbed test), 0 warnings; `just integration` 415 green. VA-1 isolation load: 32 files clean. VA-2: no deleted name left in t/; literal 64 remains only in t/keys.lisp and t/keymap.lisp (parser bit tests, see log). The `(= 13 (length chrome))` deletion is PHASE-09's (objective: "except its chrome items"). verify-vt PHASE-02 VT-1..4 PASS.
- pi passes PHASE-02: implement A (keymaps) $0.04, B (rules/answers/requests) $0.02, C (deletions) $0.02; judgement review of the deletions $0.01 — confirmed every deleted case is covered by a remaining behaviour test (resolve-position absent cases by tree-insert tests; tabbed by tabbed-places-as-overlay; handler dispatch by rule-handler-answers-an-override-for-its-question-only) and flagged the tabbed reserve duplicate. No pi misses; *sides* sweep (EX-8) done by the orchestrator (sed, identical order).

- PHASE-03 (skmwoqom 7262f7f0): host `just gate` 3136 checks (−76: EX-1/EX-4 deletions — default-table-names-commands 71, three default pins, two cell-defaults assertions), 0 warnings; `just integration` 419 checks (+4: the two tests that now bind their own keys), chrome-reaches-river and stop-while-eating green under with-orrery's style; `just style-independence` green (now `sbcl --script scripts/perturb-defaults.lisp style`; its log no longer shows default-style redefined). verify-vt PHASE-03 VT-1..4 PASS.
- PHASE-03 reach (before edits, EX-6): run-suite's set removed → 0 red on the shipped style; perturbed style with no reset → 9 checks in 4 unit tests, 7 in 6 integration tests, all fixed by with-zero-style / with-orrery's default. Consult not fired.
- PHASE-03 VA-2, perturbation driver (EX-7): invocation `sbcl --script scripts/perturb-defaults.lisp [NAME]` from anywhere (sets its own CL_SOURCE_REGISTRY; logs to `$TMPDIR/orrery-perturb-NAME.log`). One fresh child image per row; each child checks the value changed, then runs `run-suite` :unit and :integration (never asdf:test-system: it reloads the sources). Final run, all 11 rows pass, each 3136 unit + 419 integration checks: rules (reversed), new-window-position (:last), style (default-style redefined + *style*), entry-position (:last), resize-step (1/10), minimum-share (1/10), cancel-keys ((F11)), keymap-root / keymap-switcher / keymap-passthrough / keymap-resize-mode (every binding removed). Negative control: the first full run, before task B, failed rules, new-window-position, entry-position, resize-step, minimum-share and keymap-root on the tests EX-1..EX-4 name (+ 4 master-stack floor tests, 2 integration key tests); a second run failed rules on overlay-and-back (fixed). Sonnet's control: removing one with-zero-style turned the style row red.
- pi passes PHASE-03: implement B (EX-1..4) $0.11 + continuation $0.01 (hit the 60-request ceiling before the two integration tests; continued with the session); judgement review of the diff $0.08 — F-1 (unbound *resize-step* read) fixed, F-2 → RSK-010, F-3/F-5 accepted (the floor is bound around the only test that reaches below-floor-p; keymaps are perturbed by emptying, as the design says), F-4 (empty TMPDIR) fixed. pi miss: two identical floor macros (merged by the orchestrator). Sonnet spawn (task A: style plumbing + driver): reason — multi-file macro change that must stay warning-free and the evidence driver; host integration needed. Found the vacuous style-independence recipe.

- PHASE-04 (rlzorqys ca3aaca8): host `just gate` 3136 checks (= PHASE-03; suite only moved), 0 warnings; `just integration` 419 green; `just style-independence` green. VA-1: every top-level form of rule/tree/direction/plan + t/direction compared old vs new by name — only active-child, entry-anchor (:after-recent → `(recent-child children history)`) and the new recent-child differ; side-order included unchanged; orrery.* exported-symbol sets identical (`.doctrine/state/slice/007/exports.sh`, sorted, before/after diff empty). Isolation load: 33 files clean (neighbour added to the script's list). verify-vt PHASE-04 VT-1..4 PASS.
- pi passes PHASE-04: implement (deepseek-flash) $0.03, 32 requests, no misses.

- PHASE-05 (urxntoss 2ceabd7d): host `just gate` 3136 checks, 0 warnings; `just integration` 419 green; perturbation driver all 11 rows pass (rows now new-window-policy, entry-policy; style row = style-independence). EX-6 whole-symbol grep over src t: empty (exit 1); case-insensitive docstring check empty; `entry-position` remains only as t/chrome-headless.lisp's local helper (design keeps it). VA-1: every hunk read — identifier, docstring or comment renames, docstring re-fills, and re-indentation of renamed call forms; no logic change. The :last entry tests pass (missed-site guard). Isolation load 33 clean. verify-vt PHASE-05 VT-1..4 PASS.
- pi passes PHASE-05: implement (deepseek-flash) $0.05, 39 requests. pi miss: `sed s/move-window/.../g` hit `remove-window` / `tree-remove-windows` (substring), caught by its own red run and repaired before the final green.
- PHASE-06 (qnuvsqzl 796059a2): host `just gate` 3136 checks (= PHASE-05), 0 warnings; `just integration` 419 green; `just style-independence` green. EX-3: no file under t/ changed (the commit names only src/model/tree.lisp and src/model/direction.lisp). VA-1: tree-insert read against its old body and the design listing — `(atom resolved)` ≡ old `(and (consp resolved) (second resolved))`, since resolve-position returns a cons only when its window is in the tree and no child holds a nil item; take-step and climb-beside call the same handlers in the same order. verify-vt PHASE-06 VT-1..2 PASS.
- PHASE-06 EX-4: CHR-010 closes without a helper — step-toward, trade-edge and swap-position already share `neighbour`, and each builds something different from it (a toward container position, a weight trade, a :swap container position); a wrapper would add a name and remove nothing (design § CHR-010, inq-9). Resolve at close.
- Spawns/passes PHASE-06: Sonnet capsule-worker (implement, ~40k tokens; reason: behaviour-preserving refactor transcribed from the design listing with no test edits allowed) — no deviations, green first time. pi judgement review $0.02: Q1/Q2 equivalent; Q3 noted that destructuring-bind (no &rest) now errors on out-of-contract tree positions of >3 elements, where the old decoding ignored the tail — accepted (the design listing specifies it; all producers emit 1–3 element positions). No S follow-up needed.
- PHASE-07 (olyyryut c8463731): host `just gate` 3135 checks (−1: unfocused-hint-is-ignored, one for-all check, deleted with gen-unfocused-hint per EX-4), 0 warnings; `just integration` 419 green; `just style-independence` green; isolation load 33 clean. VA-1: exports.sh before/after — the only change is ORRERY.MODEL HINT, HINT-SIDE, HINT-TARGET added (cell-hint stays external in orrery.wm, now in the test-hooks block; facade unchanged); `grep '(first (cell-%hint\|(list target side)' src/` empty; t/properties.lisp step-run :remove and adopt-hint-outcomes read `(first (hint-data …))` (now :319, :1306), nil-safe since hint-data returns nil for nil. verify-vt PHASE-07 VT-1..3 PASS.
- Spawns/passes PHASE-07: the PHASE-06 Sonnet capsule-worker continued (~60k tokens; reason: multi-file src+test change where every nil-hint path must stay safe and test edits are transcribed from EX-4) — no deviations. pi judgement review $0.02: nil paths safe, no list-shaped hint left, EX-1..4 met; minor finding (cell.lisp header and cell docstring still named CELL-HINT as a general reader) fixed by the orchestrator. Orchestrator also split the over-long orrery.model export line and reworded the orrery.wm public-block comment.
- PHASE-08 (qmovznks 81f935a0): host `just gate` 3135 checks (= PHASE-07), 0 warnings; `just integration` 419 green (the cancel-key tests in t/seat.lisp and t/modes.lisp unchanged and green); `just style-independence` green. VA-1: mode.lisp defines neither command and still passes 'leave-keymap to keymap-with-cancel-keys; packages.lisp still exports both from orrery.wm and the facade; `(seat-focus (current-seat))` occurs once in commands.lisp, inside focused-window; the resize-mode keymap form is byte-identical to c62e600b. exports.sh before/after: only ORRERY RULE-TRAITS-RESERVE added. verify-vt PHASE-08 VT-1..2 PASS.
- pi passes PHASE-08: implement (deepseek-flash) $0.01, 12 requests, no misses. Orchestrator shortened the moved leave-keymap comment to 80 columns.
- PHASE-09 (quqnmpuy 4d65e3a5): host `just gate` 3131 checks (−4: desired-chrome-is-the-strips-then-the-bars' count, wrapper comparison, every and last assertions become one literal key-list assertion; the empty-plan test's tab-bars line, subsumed by its desired-chrome null), 0 warnings; `just integration` 419 green (chrome-headless pixel tests unchanged; only a fault-kit key read in t/chrome-headless.lisp now uses chrome-key-kind); `just style-independence` green; isolation load 33 clean. exports.sh before/after: ORRERY.MODEL +BAR-TAB-STEPS +CHROME-KEY-KIND +CHROME-KEY-ORDINAL +CHROME-KEY-WINDOW, −RING-STRIPS −TAB-BARS −TAB-LABEL; facade unchanged. VA-1 greps (nthcdr 6 / placed-ring-strips / placed-tab-bars in src t; tab-label forms in t and packages.lisp; (first key)/(second key) in src/wm/chrome.lisp) all empty; the literal key list was written from *worked-tree* (a, b, c in plan order) and checked by reasoning in the pi review (plan-windows pre-order). VA-3: the label test asserts the full tab-texts list of a tabbed root holding the five children under three histories; every case (window, container with others, lone window, descent through the active child, empty container as "") is a :text step. Consult point (EX-5) checked before work by a probe on the unchanged code: not fired. verify-vt PHASE-09 VT-1..3 PASS.
- Spawns/passes PHASE-09: Sonnet capsule-worker (~51k tokens; reason: precise multi-file change across model, WM applier, exports and tests with a literal key list transcribed from the tree form) — no deviations; it flagged three raw key reads outside its file list. pi judgement review $0.03: EX-1..5 met, no production behaviour change, test focused-p (member in tree-windows) ≡ inside-p, literal list correct; nit: strip-picture builds (list :ring window edge) in t/ — accepted (DEC-042: tests may write literal keys).
- PHASE-10 (yoxksqyq 7d83c7f1): host `just gate` 3144 checks (+13: the rewritten hint oracle's adopt-focus / remove-fallback / eq assertions and an-evaluation-error-names-the-trial-input), 0 warnings; `just integration` 419 green; `just style-independence` pass. Only t/properties.lisp changed; `jj diff --stat src` empty (src/wm/wm.lisp unchanged, no forget-windows). VA-1: grep step-run|run-state|unfocused-hint-is-ignored|gen-unfocused-hint|ignore-errors|(:hint :nth over t/properties.lisp empty. VA-2: property suite at *property-trials* 3000 on the real file, 74 checks, 0 failures; the drafting probe also saw none at 3000 — halt rule not fired. VA-4: group-and-hint-generators-reach-their-paths asserts :beside and :unfocused (plus the kept :cross-container-group, :made-container, :beside-position); red observed first ("no generated sequence reached :BESIDE"). verify-vt PHASE-10 VT-1 PASS.
- Spawns PHASE-10: Sonnet capsule-worker drafted the sheet + spec (.doctrine/state/slice/007/phase-10-spec.md) with a divergence-watch probe (~107k tokens; reason: oracles transcribed from exact criteria under a halt rule), then implemented it on continuation (~121k cumulative; same reason; it held the spec and probe). Fresh Sonnet review of oracles vs real code (~53k; reason: orchestration's independent oracle check): no blocker, no halt case; every oracle non-vacuous by trace (hint clear at cell.lisp cell-remove-windows, take-hint shiftf); nits accepted: :beside always co-occurs with a sub-path (kept: EX-5/VT-1 name it), make-test-wm's discarded default root reads (first *rules*) (PHASE-11 perturbation note). No pi runs; no Opus.
- PHASE-11 (qrvquzoz 68d703dc): host `just gate` 3145 checks (+1: raise-tab-bars-places-each-bar-on-top-in-ordinal-order), 0 warnings (facade-exports-public-api in it); `just integration` 419 green; `just style-independence` pass. VA-1: the EX-1 whole-symbol grep over src t — empty, exit 1. VA-2: isolation load (`.doctrine/state/slice/007/isolation-load.sh`, lists checked against orrery.asd: 27 unit + 6 integration) — all 33 clean, run before and after the stragglers. VA-3 perturbation: `sbcl --script scripts/perturb-defaults.lisp`, 11/11 rows pass, each 3144 unit + 419 integration — rules, new-window-policy, style, entry-policy, resize-step, minimum-share, cancel-keys, keymap-root, keymap-switcher, keymap-passthrough, keymap-resize-mode; covers every row of design § What counts as shipped config (defkeymaps in commands.lisp: *switcher-keymap*, *passthrough-keymap*, resize-mode, *root-keymap*). VA-3 mutation probe (Sonnet, spec `.doctrine/state/slice/007/phase-11-mutation-spec.md`): 21 mutants, 19 killed by unit — fresh-child, insert-at, insert-beside A (handler position) and B (grouping), enter-container (fresh-child, entry side), vacate (×2), recent-child (found, fallback), focused-window, ring-key, bar-key, chrome-key-kind, chrome-key-window. Survivors: chrome-key-ordinal (only caller raise-tab-bars, never reached with ≥2 bars) — test added, mutant re-run by the orchestrator and killed; chrome-key-edge — no caller anywhere (accepted in design, inq-12), survives unit and integration — reported to the user, no test. src diff empty after the probe.
- PHASE-11 VA-4 coverage walk (pi read pass, then each row checked by the orchestrator with `git log -S` and greps): every row landed. RV-022 F-1 7262f7f0 · F-2 7d83c7f1 · F-3 ca3aaca8 · F-4 ca3aaca8 + 2ceabd7d (*sides* d28d0f33) · F-5 2ceabd7d · F-6 d28d0f33 · F-7 362ffe6a + d28d0f33 · F-8 c8463731 · F-9 7d83c7f1 · F-10 796059a2 · F-11 c8463731 · F-12 c8463731 · F-13 81f935a0 (`(seat-focus (current-seat))` once in commands.lisp) · F-14 2ceabd7d · F-15 d28d0f33. RV-029 F-1 7262f7f0 · F-2 362ffe6a + 7262f7f0 · F-3 7262f7f0 · F-4 362ffe6a · F-5 d28d0f33, its tab-bar-style item waived by DEC-082 (accepted; chrome-test-style kept) · F-6 d28d0f33 + 4d65e3a5 · F-7 4d65e3a5 · F-8 4d65e3a5 · F-9 81f935a0 · F-10 81f935a0 · F-11 81f935a0. IMP-036 7262f7f0 (+ 2ceabd7d names). CHR-006 ca3aaca8. CHR-010 796059a2 (closes without a helper; note recorded). pi misses: it gave F-8's landing as 7d83c7f1 and F-15's as 362ffe6a/7262f7f0; corrected above.
- At reconcile (REV): SPEC-002 (Structure, Tree edits, Verification, Terms), DEC-024, DEC-025 (hint wording), DEC-027 (new-home note), DEC-031 (properties use the test WM), DEC-042 (key readers), DEC-047. At close, resolve: CHR-012, IMP-036, CHR-006 (and CHR-010 per its PHASE-06 note).
- pi passes PHASE-11: coverage walk (read, deepseek-flash) $0.03, 26 requests. Spawns: Sonnet capsule-worker, mutation probe (~47k tokens; reason: one arm at a time with exact restore and host integration for survivors) — one restore slip self-corrected (insert-at re-run alone).

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · record-delta --force for 362ffe6a · the phase-start stamp d15df3c spans SL-009's foreign commit 0e23fb7; the phase is exactly one commit · decided
- PHASE-02 · EX-6 *super* applied to t/seat.lisp and t/session.lisp only; t/keys.lisp and t/keymap.lisp keep 64 · they test the parser's bit value itself; EX-6 and design name only seat/session; VA-2's grep read accordingly · decided
- PHASE-02 · tabbed-traits-are-overlays-plus-the-reserve deleted whole, not left with one assertion · its last assertion repeats rule-reserve-reads-the-declared-reserve (rule-reserve is rule-traits-reserve of rule-traits) · decided
- PHASE-02 · master-stack-traits-...-and-have-its-own-move renamed master-stack-traits-have-no-axis-and-are-transparent · name described the deleted assertion · decided
- PHASE-02 · plan.toml PHASE-02/VT-4 keyword "barred-style" → "BARRED-STYLE" · docstrings upper-case symbol names; the verifier matches case-sensitively; same evidence · decided
- PHASE-02 · record-delta --force for d28d0f33 · foreign SL-010 doctrine commits sit inside the stamped span · decided
- PHASE-03 · EX-6 consult not fired · measured before edits: removing run-suite's set reddens nothing on the shipped style; under a perturbed style 4 unit + 6 integration tests, all reached by with-zero-style / with-orrery's default · decided
- PHASE-03 · justfile style-independence recipe body replaced (EX-5 said comment only) by `sbcl --script scripts/perturb-defaults.lisp style` · the old recipe was vacuous: asdf:test-system reloads the sources and redefines default-style back (log: "redefining ORRERY.WM:DEFAULT-STYLE in DEFUN"); calling the driver also removes a duplicated style literal · decided
- PHASE-03 · with-session's style is a second &optional, `(with-session (nil STYLE))` · &optional with &key is an SBCL style-warning (POL-001); every existing call site unchanged · decided
- PHASE-03 · with-saved-style kept (the worker had deleted it) and used by t/cell.lisp's plan-inputs test · design § The style keeps it in t/fixtures/globals and PHASE-01/VT-2 checks for it · decided
- PHASE-03 · overlay-and-back (t/arrangement.lisp) sets its root rule to master-stack before the ratio · the rules perturbation reddened it (a new root takes the first of *rules*); not on the plan's list, same rule as EX-2 · decided
- PHASE-03 · resize-commands-move-their-edge-by-the-step binds *resize-step* · pi review F-1: read the shipped step unbound · decided
- PHASE-03 · one floor fixture with-minimum-share in t/fixtures/rules.lisp, used by t/rules.lisp and t/properties.lisp · pi wrote two identical macros (one helper per idea) · decided
- PHASE-03 · record-delta --force for 7262f7f0 · foreign doctrine commit b436ccd sits inside the stamped span; the phase is one commit · decided
- PHASE-03 · RSK-010 (no check that shipped keymap targets exist) · pi review F-2: the deleted default-table-names-commands was the only fboundp check; out of scope · deferred
- PHASE-04 · isolation-load.sh unit list gains `neighbour` (gitignored helper) · new test file t/neighbour.lisp must be isolation-checked; PHASE-11 reuses the script · decided
- PHASE-05 · reorder-window's local and tree-insert's insert-at parameter `position` → `container-position` (not in the design table) · design § Names target: name the kind wherever both kinds meet, which is inside tree-insert · decided
- PHASE-05 · test move-enters-a-container-at-the-end-when-the-entry-position-is-last renamed …-entry-policy-is-last · its name named the renamed variable; no alias left behind · decided
- PHASE-05 · README.md's three user-facing mentions of the policy variables renamed (EX-4's list names src/t only) · a stale name in user docs would point users at an unbound variable · decided
- PHASE-06 · phase sheet drafted by the sub-orchestrator, not S · plan EX-1/EX-2 and the design listing give the code verbatim; nothing to research · decided
- PHASE-06 · pi review Q3 (tree positions of >3 elements now signal an error) accepted · out-of-contract input only; the locked design listing specifies the destructuring · decided
- PHASE-07 · the PHASE-06 Sonnet worker continued by SendMessage rather than a fresh spawn · it already held tree.lisp and the conventions; one child at a time kept · decided
- PHASE-07 · cell.lisp header and cell docstring reworded: only the tests read CELL-HINT · pi review minor finding; cell-hint is now a test hook with no src caller · decided
- PHASE-09 · the three remaining raw key reads in t/chrome-headless.lisp, t/chrome-applier.lisp and t/properties.lisp read through chrome-key-kind (outside the plan's file list) · EX-3/EX-4 intent: keys are read only through the readers; one-line edits, behaviour unchanged · decided
- PHASE-09 · the colour-change test's inline (remove :ring … (chrome-key-kind …)) uses chrome-of-kind; the worker's chrome-of-kind rewritten with remove-if-not and lines re-wrapped to 80 columns · one helper per idea · decided
- PHASE-09 · tab-steps gains :label-of and computes focused-p as (member focused (tree-windows container)), not by exporting inside-p · EX-4 says tests pass whether the focused window is inside the bar's container; pi review confirmed equivalence · decided
- PHASE-10 · step-wm's tree arm is a `t` fallthrough to edit-tree/apply-edit, not a second kind list · apply-edit's ecase already rejects unknown kinds (e.g. :hint); one list of tree kinds · decided
- PHASE-10 · :group moves into apply-edit (apply-group) and apply-edit's :remove arm is deleted · design: every tree edit and :group go through edit-tree with the model edit; :remove is a WM step now · decided
- PHASE-10 · adopt-hint-outcomes returns (:beside :made-container|:beside-position); old sub-paths kept · EX-5 keeps the path assertions and adds :beside; the outcome list shape already existed · decided
- PHASE-10 · evaluate-naming-input re-signals an evaluate error with the trial input (both former ignore-errors sites) · EX-6 "shows its input": FiveAM does not print the for-all input on an unexpected error · decided
- PHASE-11 · run-steps passes its root to make-test-wm, whose :tree now takes a tree or a literal (as :plan takes a plan or a literal); the make-test-wm-then-edit-tree pair is gone · C6 carry-over: the discarded default root read (first *rules*); edit-tree is a plain setf, so behaviour is identical · decided
- PHASE-11 · chrome-key-ordinal survivor gets raise-tab-bars-places-each-bar-on-top-in-ordinal-order in t/chrome-applier.lisp (literal keys, DEC-042) · EX-4: a survivor gets a test; one test, recorder fixture reused · decided
- PHASE-11 · chrome-key-edge survivor reported, not tested · it has no caller (design inq-12 accepts that); a test of a reader nothing uses would pin shape; deleting it departs from the locked design · escalated (decision for the human)

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · PHASE-11 (pre-audit) · f39a2e6

### Produced
- PHASE-01..11 done via /super-orchestrator (C1–C7); per-phase commits in orchestration.md → Morning report and Run progress; per-phase results above
- final host gate at qrvquzoz: gate 3145 / 0 warnings, integration 419, style-independence, perturbation 11/11, isolation 33/33, verify-vt 33/33
- flake: dev-tools closure carries every projectEnv path (tykkzrvy, zkvyqrwk) — pi forms run unit tests + lint
- `scripts/perturb-defaults.lisp`; `just style-independence` now calls it (old recipe proved nothing)
- minted: RSK-010 — no check that shipped keymaps' targets exist; QUE-008 — chrome-key-edge keep / delete / test

### Learned
- mem.fact.orrery.asdf-test-system-reloads — a runtime redefinition before asdf:test-system is undone
- mem.fact.orrery.pi-sandbox-dev-env — rewritten: forms run test + lint; integration host-only; dev-env.sh obsolete
- a concurrent session shares the jj working copy: commit by explicit path; `record-delta --force` when foreign commits fall in a phase span (observation recorded)

### Open
- QUE-008 — chrome-key-edge: user decision, carried into /audit
- Design errata (a), (b), (c) — see Errata detail below; fold into design at reconcile
- Autonomy log "decided" lines — audit checks each against the design (notably: style-independence recipe body, README renames, container-position params, out-of-list chrome-key-kind reads, make-test-wm :tree)
- design says the perturbation driver lives in slice state; it is `scripts/perturb-defaults.lisp` — reconcile
- DEC-068 amends DEC-027's home — note on DEC-027 at reconcile
- governance text naming renamed code (SPEC-002, DEC-024/025/027/031/042/047) — REV at reconcile; SPEC-002 also edited by SL-008
- Reconcile (user, 2026-12-05): extract and promote durable governance (ADR / POL / STD) the slice implies
- close: resolve CHR-012, IMP-036, CHR-006, CHR-010 (per its note)
- ISS-007 — refocus does not reclaim the keyboard from a layer surface; behaviour question for the user
- RV-030 stays unconcluded (user waiver)

### Errata detail (reconcile)
- (a) design § Test fixtures' table lists only `with-saved-values` and `with-zero-style` under `globals`; § Test independence prose moves all four save macros. Plan followed the prose (PHASE-01/EX-2).
- (b) design § Test independence → Checking the rule lists example perturbations; the runs cover every variable in the defaults table (PHASE-03/EX-7, PHASE-11/EX-3).
- (c) `with-orrery` takes `:style` (default zero style); `with-session` passes it through (as a second `&optional`, see Autonomy log PHASE-03). RV-032 F-1; PHASE-03/EX-5.
