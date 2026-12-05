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

## Autonomy log

<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · record-delta --force for 362ffe6a · the phase-start stamp d15df3c spans SL-009's foreign commit 0e23fb7; the phase is exactly one commit · decided
- PHASE-02 · EX-6 *super* applied to t/seat.lisp and t/session.lisp only; t/keys.lisp and t/keymap.lisp keep 64 · they test the parser's bit value itself; EX-6 and design name only seat/session; VA-2's grep read accordingly · decided
- PHASE-02 · tabbed-traits-are-overlays-plus-the-reserve deleted whole, not left with one assertion · its last assertion repeats rule-reserve-reads-the-declared-reserve (rule-reserve is rule-traits-reserve of rule-traits) · decided
- PHASE-02 · master-stack-traits-...-and-have-its-own-move renamed master-stack-traits-have-no-axis-and-are-transparent · name described the deleted assertion · decided
- PHASE-02 · plan.toml PHASE-02/VT-4 keyword "barred-style" → "BARRED-STYLE" · docstrings upper-case symbol names; the verifier matches case-sensitively; same evidence · decided
- PHASE-02 · record-delta --force for d28d0f33 · foreign SL-010 doctrine commits sit inside the stamped span · decided

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · design (inquiring, run rev 23) · 58f472c

### Produced
- scope + selectors; fulfils CHR-012, IMP-036, CHR-006, CHR-010 (bca197df)
- RV-027 closed: F-1 → ISS-007, F-2..F-5 → CHR-014 (c1125954)
- RV-029 — code review of 591c9de0..bca197df; F-1..F-11 folded into scope, F-12 → CHR-014 (4e3ab9bc)
- research/research.md (gitignored) — governance + code map
- design inquiry: DEC-063, DEC-065, DEC-066, DEC-068, DEC-070, DEC-071, DEC-072 (58f472c); inq-7/9/12 answers are design-text only (run snapshot)
- no code changed; no gate run needed

### Learned
- a concurrent session (SL-008) shares the jj working copy: commit by explicit path

### Open
- Design erratum (a) (reconcile): design § Test fixtures' table lists only `with-saved-values` and `with-zero-style` under `globals`; the § Test independence prose (design.md L818-819) moves all four save macros (`with-saved-global`, `with-saved-values`, `with-saved-root-keymap`, `with-saved-style`). The plan follows the prose (PHASE-01/EX-2).
- Design erratum (b) (reconcile): design § Test independence → Checking the rule lists example perturbations ("for example"); the runs cover every variable in the defaults table, `*new-window-policy*` and `*passthrough-keymap*` included (PHASE-03/EX-7, PHASE-11/EX-3).
- Design erratum (c) (reconcile): `with-orrery` takes `:style` (default: the zero style); `with-session` passes it through. The design says `with-session` supplies the style, but 3 callers set their own style first and 7 tests (t/modes.lisp, t/shutdown.lisp, t/bindings.lisp) call `with-orrery` directly (RV-032 F-1). Plan: PHASE-03/EX-5.
- sufficiency-accepted not yet given by the user (design run gate to drafting)
- DEC-068 amends DEC-027's home — note on DEC-027 at reconcile
- governance text naming renamed code (SPEC-002, DEC-024/025/031/042/047) — REV at reconcile
- SPEC-002 is also being edited by SL-008 (uncommitted in the shared working copy)
- Reconcile (user, 2026-12-05): review design.md and these notes for durable governance the slice implies (ADR, POL, STD), e.g. test-independence rules, fixture conventions, one-helper-per-idea; write and promote those as part of /reconcile.
- ISS-007 — refocus does not reclaim the keyboard from a layer surface; behaviour question for the user
