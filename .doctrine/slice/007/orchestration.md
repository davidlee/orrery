# SL-007 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run rev 44), `plan.toml` (11 phases) and `commitment-ledger.toml`.

```
seat (super-orchestrator, Opus; human may be asleep)
  ├── C1  PHASE-01..02  test fixtures          pi-heavy, Sonnet for merges
  ├── C2  PHASE-03      test independence      Sonnet + host integration   ⚑ consult
  ├── C3  PHASE-04..05  model moves, names     pi-heavy
  ├── C4  PHASE-06..07  decomposition, hint    Sonnet, pi review
  ├── C5  PHASE-08..09  commands, chrome       pi + Sonnet                  ⚑ consult
  ├── C6  PHASE-10      properties drive WM    Sonnet, Opus on failure      ⚑ halt rule
  └── C7  PHASE-11      slice gates            pi + Sonnet mutation probe
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`, Opus)
```

All phases are serial: every phase's EN-1 gates on the previous one. No phase
runs in parallel; the phases share `t/` and `src/model/`.

## Standing facts for every charter

- **jj, not git.** Commit with `jj commit <paths> -m …`, by explicit path
  only. Never `git stash`, never `git checkout`, never a pathless commit.
- **Concurrent writer.** SL-008's session shares this working copy. It owns
  SL-008's files, SPEC-001 and SPEC-002, DEC-069, DEC-077 and its `src/`
  work when that starts. Expect a SPEC-002 conflict at reconcile. Another
  writer in a phase's *source* files is an interrupt.
- **Host gate.** After every phase: `just gate` (unit tests, which include
  `facade-exports-public-api`, plus a zero-warning lint, POL-001) and
  `just integration` (headless river). The baseline on c62e600b is green with
  3249 checks and 0 warnings. PHASE-03 (VA-3) and PHASE-11 (VA-5) also run
  `just style-independence`. Running it after every phase from PHASE-03 on
  costs little.
- **pi runs unit tests and lint, not integration** (fixed at preflight:
  the dev-tools closure now carries the protocol XML). `just integration`
  hangs in the jail; the sub-orchestrator runs it on the host.
- **Design errata** (`notes.md` → Open): (a) `t/fixtures/globals` holds all
  four save macros; (b) the perturbation runs cover every variable in the
  defaults table; (c) `with-orrery` takes `:style`, defaulting to the zero
  style. These are already in the plan; audit and reconcile fold them into
  the design.
- **User values.** Tests never depend on the default config (keymap, default
  variable values). Pure tests for decisions, skinny e2e. Write less code; one
  helper per idea; no alias left behind for a rename.
- **RV-030** (the design review) stays unconcluded by the user's waiver. Don't
  conclude it.

## Per phase

Tier key: **pi** is `implement` or `review` via quotient; **S** is Sonnet,
**O** is Opus (`capsule-worker` with a model override). Each Claude spawn
logs its reason.

| phase | phase-plan | tests and code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|
| 01 fixtures, moves only | pi (judgement) drafts the sheet; the sub-orch checks the move list against design § Test fixtures and erratum (a) | pi: move the helpers file by file, bodies unchanged; edit the `orrery.asd` load order | host gate; VA-3 isolation load | none (moves only) | a moved helper calls something still in its old file → lint warning. The plan review found none in 33 helpers; on a warning, S fixes it |
| 02 one helper per idea | pi drafts the sheet | S: merge the parallel helpers (the switcher fixture takes its keymaps as parameters, RV-032 F-4); pi: `*sides*` sweeps and deletions of shape-pinning tests | host gate; file-isolation gate | pi review: did each deleted test pin shape only? No lost behaviour coverage | over-merging → DEC-082 keeps `chrome-test-style` separate |
| 03 test independence | S drafts the sheet (the reach of the `*style*` change is the open question) | S: `with-orrery :style` (erratum c), `run-suite` stops setting `*style*`, the `justfile` comment (lines 22–24 only); pi: tests bind the config they read; S: `scripts/perturb-defaults.lisp` | host gate + integration; a perturbation run per default (every variable in the table) | pi review | ⚑ **consult** if the `*style*` change turns red more tests than the phase can fix (design § Test independence). Measured: 5 checks in 2 unit tests; integration not measured |
| 04 model moves | pi | pi: `side.lisp`, `neighbour.lisp` + `t/neighbour.lisp`, `recent-child`; names unchanged | host gate; load order compiles with zero warnings | none | forward reference across the new files → the asd order the design gives |
| 05 names | pi | pi: renames with every site, export and test in one change, no alias | whole-symbol grep for this phase's old names (design § Verification gives the pattern; never a substring grep) | none | a missed site → the grep and lint; S on a second failure |
| 06 decomposition | S drafts the sheet | S: `fresh-child`, `insert-at`, `insert-beside`, `enter-container`, `vacate`; `tree-insert` only dispatches | host gate (the tree and property suites carry behaviour) | pi review, then S if pi flags a behaviour change | behaviour drift in a refactor → no test edits allowed in this phase except new helper tests |
| 07 hint as model value | S | S: hint struct, `hint-target` and `hint-side`, `set-hint` builds it, `cell-hint` to the test hooks; interim reads `(first (hint-data hint))` (RV-032 F-2); delete `unfocused-hint-is-ignored` here | host gate | pi review | a nil hint → `hint-data` returns nil; the suites exercise hintless removes and adopts |
| 08 commands, facade | pi | pi with an explicit brief: move the `enter-keymap` and `leave-keymap` *definitions*, but their **symbols stay exported from `orrery.wm`** (`mode.lisp` injects `'leave-keymap`), plus a one-line comment saying so; `focused-window`; the `switch-window` constant; export `rule-traits-reserve` | host gate + integration (the cancel keys) | none | moving the export breaks every cancel key → the cancel-key tests in `t/seat.lisp` and `t/modes.lisp` |
| 09 chrome surface, key | S | S: the key constructors and readers in `src/model/chrome.lisp`, used by `src/wm/chrome.lisp`; tests through `desired-chrome` and `bar-tab-steps`; a literal ordered key sequence (not compared with itself) | host gate + integration; VA-3, the five `tab-label` cases | pi review | ⚑ **consult** if a `tab-label` case can't be reached through `tab-texts`. `chrome-key-edge` has no caller (accepted, inq-12) |
| 10 properties drive the WM | S drafts the sheet; the sub-orch checks it against DEC-071 and DEC-075 | S: test WM through real entry points; removal is `cell-remove-windows` then `forget-window` (DEC-075, no `forget-windows`); snapshots; generators use `(:focus :nth i)` | host gate; the coverage guards; VA-4, the hint-path guard | S review of oracles vs the real code | ⚑ **halt rule** (design § Properties): a property that fails because the real code differs from the property beyond the two named differences → stop and escalate; don't edit src to fit. O only to diagnose a failure two attempts missed |
| 11 slice gates | pi | pi runs the greps and the coverage walk; S does the mutation probe on the new helpers; stragglers fixed by the cheapest tier | everything in design § Verification → end of slice; perturbation runs with the final names (EN-2: the driver exists) | sub-orch checks the coverage table itself (VA) | a straggler outside the phase files → backlog, not a fix |

## Charter notes for the seat

- **Sizing.** C2, C6 and C7 are one phase each. C2 is the consult risk, C6 is
  the heaviest, and C7 sweeps the whole tree. The other charters take two
  phases each, chosen to be similar work.
- **Consult points** (⚑) are interrupts only if the condition fires. Park
  the phase and push a notification. Nothing later is independent (the phases
  are serial), so then stop and write the morning report.
- **Phase sheets.** Each phase runs `/phase-plan` just before it, then
  `/execute`: flip `in_progress` → TDD red/green/refactor → green →
  `completed`. Weak proofs (6 rows, verdict `weak`) are carried by their VA
  rows. A sub-orchestrator must read the test, not trust a keyword hit.
- **VT gate.** Run `doctrine slice verify-vt SL-007` at each phase's end.
- **Halt before audit.** After C7, write the morning report; the next step is
  `/audit SL-007`.

## Open, for the seat to settle at preflight

1. ~~The quotient form gap~~ — settled at preflight (see Preflight status).
2. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` are unset in the planning session:
   spawns run in the background, and the depth is the default (OK).
3. ~~The permission mode~~ — auto (the human).

## Preflight status (seat, 2026-12-05)

- Host baseline re-taken: `just gate` green, 3249 checks, 0 warnings, 3.2 s.
- Form probe (read form, before the fix): forms built Dec 3 from a stale
  flake. Missing in the jail: `wtype`, `jj` (fine), scanner `share/wayland`,
  wayland-protocols, cairo. The jail mounts the dev-tools closure only; a
  store path named only in an env string is absent.
- Fix committed (tykkzrvy, zkvyqrwk): `dev-tools` paths now carry everything
  `projectEnv` names (nativeLibs, fonts, `wayland-scanner.out`,
  wayland-protocols, the fonts.conf via linkFarm). Verified: every path in
  `WAYLAND_PROTOCOL_DIRS`, `LD_LIBRARY_PATH` and `FONTCONFIG_FILE` is in the
  closure.
- Forms rebuilt and approved; re-probed: write form runs `just test` and
  `just lint` green; `just integration` hangs in the jail (no river). Host
  integration 415 checks green. Permission mode: auto. Preflight closed;
  details in notes.md → Implementation run. Slice → `started`.
- Pending charter facts: pi may run unit tests and lint; integration is
  host-only.
- `.doctrine/review/031/review-031.toml` was dirty at preflight and is not
  the seat's; leave it.

## Run progress

- C1 done (PHASE-01 ruknnzsz/nxpyrxyl, PHASE-02 pspkowtx/zuzouqzl). Gate
  3212 checks (−37 by EX-9 deletions), integration 415. No Claude spawns;
  pi ≈ $0.19. Isolation-load script: `.doctrine/state/slice/007/isolation-load.sh`
  (gitignored; PHASE-11 reuses it).
- Carry to C5 (PHASE-09): the `(= 13 (length chrome))` deletion was left
  to PHASE-09 (PHASE-02's objective excludes chrome items).
- Friction: `record-delta` needs `--force` when another session commits
  inside a phase span (observation recorded).
- C2 done (PHASE-03 skmwoqom/skqynqyu). Gate 3136 (−76 by EX-1/EX-4),
  integration 419, style-independence green, perturbation 11/11 rows.
  Consult not fired (reach: 0 red on removing the zero-style set; 4 unit +
  6 integration red under a perturbed default, all fixed). One Sonnet spawn
  (style plumbing + driver). pi ≈ $0.21. Old style-independence recipe
  proved nothing (asdf reload undid the perturbation); now calls
  `sbcl --script scripts/perturb-defaults.lisp style`. RSK-010 deferred.
- Carry to C3 (PHASE-05): the renames of `*entry-position*` /
  `*new-window-position*` must update the driver's table in
  `scripts/perturb-defaults.lisp`. Perturbation runs:
  `sbcl --script scripts/perturb-defaults.lisp`.
- C3 done (PHASE-04 rlzorqys/llmkuytm, PHASE-05 urxntoss). Gate 3136,
  integration 419, style-independence green, perturbation 11/11 (rows
  renamed new-window-policy, entry-policy). No Claude spawns; pi ≈ $0.08.
  `exports.sh` (gitignored, `.doctrine/state/slice/007/`) prints the sorted
  external symbols of every orrery package, for export-set checks.
- C4 done (PHASE-06 qnuvsqzl, PHASE-07 olyyryut). Gate 3136 → 3135 (−1:
  unfocused-hint-is-ignored), integration 419, style-independence green,
  isolation 33 clean. One Sonnet worker (PHASE-06, continued for PHASE-07);
  pi reviews ≈ $0.04. CHR-010 close note recorded (EX-4).
- C5 done (PHASE-08 qmovznks, PHASE-09 quqnmpuy). Gate 3135 → 3131 (−4:
  the order test's assertions become one literal key list), integration
  419, style-independence green, isolation 33 clean. PHASE-09 consult not
  fired (probe: all five tab-label cases show through tab-texts). One Sonnet
  worker (PHASE-09); pi ≈ $0.04. The `(= 13 (length chrome))` carry-over is
  done; t/chrome.lisp's other `(= 13 (length after))` is a different test.
- C6 done (PHASE-10 yoxksqyq). Gate 3131 → 3144 (+13: oracle and
  evaluation-error checks), integration 419, style-independence pass;
  only t/properties.lisp changed. Halt rule not fired (3000-trial run
  green). Sonnet: drafter→implementer, fresh oracle reviewer; no pi, no
  Opus. Carry to C7: make-test-wm's discarded default root reads
  `(first *rules*)` under the rules perturbation (harmless; note it).
- C7 done (PHASE-11 qrvquzoz 68d703dc). Gate 3144 → 3145 (+1: raise-tab-bars
  ordinal test), integration 419, style-independence pass, perturbation 11/11,
  isolation 33 clean, EX-1 grep empty, coverage table all landed, verify-vt
  33/33 PASS across PHASE-01..10. Mutation probe 21 mutants: chrome-key-ordinal
  survivor now killed by a new test; chrome-key-edge survives (no caller,
  inq-12) — reported for the human. C6 carry-over fixed (run-steps passes its
  root to make-test-wm). One Sonnet spawn (probe); pi ≈ $0.03. Next: /audit SL-007.

## Morning report (seat, 2026-12-05)

All 11 phases completed; halted before audit. Next: `/audit SL-007`.
Final host gate: `just gate` 3145 checks, 0 warnings; `just integration`
419; `just style-independence` pass; perturbation 11/11; isolation 33/33;
`verify-vt` 33/33. No consult point or halt rule fired.

Open for the human: `chrome-key-edge` has no caller and survives the
mutation probe — (a) keep as accepted (inq-12), (b) delete at reconcile
(departs from the locked design / DEC-042 wording), (c) a direct reader
test (pins shape). C7 recommends (a) or (b).

Claude spawns: Sonnet ×6 (C2 style plumbing + driver; C4 PHASE-06/07
refactor; C5 PHASE-09 multi-file key change; C6 PHASE-10 spec+impl and an
independent oracle review; C7 mutation probe). No Opus. pi ≈ $0.59 total.
