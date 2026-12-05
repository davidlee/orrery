# SL-008 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run rev 52), `plan.toml` (4 phases) and `commitment-ledger.toml`
(157 rows, 2 realisation variances).

```
seat (super-orchestrator, Opus; human may be asleep)
  ├── C1  PHASE-01, PHASE-03  pure model: selection + outline   Sonnet tests, pi code
  ├── C2  PHASE-02            seat state and commands           Sonnet, pi review
  └── C3  PHASE-04            outline on screen (river)         Sonnet, host integration
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`, Opus)
```

**Order: 01 → 03 → 02 → 04.** The plan allows it: PHASE-03/EN-1 needs only
PHASE-01, and PHASE-04/EN-1 needs 02 and 03. C1 groups the two pure L1
phases, which are the same kind of work (design tables → pure tests →
functions). C2 is the one behaviour change to existing commands. C3 is the
only phase that needs river. Serial throughout: the parallelism PHASE-03
allows saves little at this size, and serial keeps `src/packages.lisp`
uncontended.

## Standing facts for every charter

- **jj, not git.** Commit with `jj commit <paths> -m …`, by explicit path
  only. Never `git stash`, never `git checkout`, never a pathless commit.
- **Other writers.** Other sessions share this working copy: SL-007's audit
  and reconcile may run (its files, specs, DECs); SL-009 and SL-010 sessions
  hold `.doctrine/` files. Never commit, revert or edit what isn't the
  phase's. Another writer in a phase's `src/` or `t/` files is an interrupt.
- **Host gate.** After every phase: `just gate` (unit tests, including
  `facade-exports-public-api`, plus a zero-warning lint, POL-001) and
  `just integration` (headless river). PHASE-04 adds
  `just style-independence`; running it after every phase costs little.
  Baseline (commit 447114430bc3, 2026-12-05): `just gate` 3145 checks,
  0 warnings; `just integration` 419 checks.
- **pi runs unit tests and lint, not integration** (SL-007 preflight; the
  seat re-probes). `just integration` hangs in the jail. The sub-orchestrator
  runs it on the host. `jj` is absent in the jail: pi never commits.
- **Plan facts the design doesn't show** (plan.md § Boundaries):
  - The seat slot is `%selection`, read and written through defuns
    `seat-selection` and `(setf seat-selection)` in `seat.lisp`. `wm.lisp`
    loads before `seat.lisp`, and a struct accessor called there is a lint
    style-warning (RV-037 F-1, reproduced). Ledger variance on C-039/C-142.
  - Export a name only when production code in another package calls it.
    Tests reach internals package-qualified (`orrery.model::`), as
    `t/chrome-applier.lisp` does.
- **User values.** Tests never depend on the default config (keymap,
  `default-style`, default `*rules*`); styles built in the test, rules bound
  with `with-rules` / `with-rule-traits`, trees as `tree-of` literals. Pure
  tests for decisions, skinny e2e. Write less code; one helper per idea; no
  alias left behind for a rename. Two-space indentation.
- **Reviews.** RV-033 (design review) stays unconcluded by the user's
  waiver. RV-036 and RV-037 (plan reviews) are answered and await the
  raisers' verify; leave them for audit.

## Per phase

Tier key: **pi** is `implement` or `review` via quotient; **S** is Sonnet,
**O** is Opus (`capsule-worker` with a model override). Each Claude spawn
logs its reason.

| phase | phase-plan | tests and code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|
| 01 selection model | pi (judgement) drafts the sheet; the sub-orch checks it against design § Representation and resolver | S writes `t/selection.lisp` red from the design's tables (resolver rows, collapse rows, levels 0/1/2): transcription where exact wording matters. pi: `edit-lineage` split (refactor under the existing tree tests), then `selection.lisp` to green | host gate; VA-1 (no slot reader outside the file; no clamp in the resolver) | pi review of `edit-through-selection` step 5 against the collapse table | step 5's level arithmetic off by one → the two collapse rows are tests; a test rule made transparent with `with-rule-traits`, never a shipped rule's traits |
| 03 outline model | pi drafts the sheet | pi: style keys, `selection-key`, `visible-entries` (bar tests must not change), `plan-tree`; `desired-chrome`'s fifth argument with every call site passing nil (grep the list first: `src/wm/wm.lisp` render, `t/chrome.lisp`, `t/properties.lisp`, `t/chrome-headless.lisp`). S: `selection-outline` + its `t/chrome.lisp` cases + the stale-plan test; S: the property change in `chrome-operations-converge` | host gate; VA-1 (counter asserted positive; no pre-existing expected chrome changed) | pi review: did any existing chrome test's expected items change? | a missed `desired-chrome` caller → lint catches arity at compile; the property counter staying at 0 → it must be asserted |
| 02 seat and commands | S drafts the sheet (the switch cases and the `edit-tree` closure are the subtle parts) | S: `%selection` + defuns, `seat-stored-history`; `container-with-rule`; the five commands; `set-rule`/`cycle-rule` rewrite; `focused-target` removed; bindings; exports. S writes the WM-level tests (design § Verification list + plan PHASE-02/EX-8 additions: other seat's edit voids, `split` keeps, same-tree edit keeps). Pending switch on a test WM: `(setf (seat-switch seat) (start-switch history))` and `switch-step` (`t/switch.lisp` shows the API) | host gate + integration (existing switch and command tests) | pi review: existing `set-rule`/`cycle-rule` tests unchanged; nothing references `focused-target`; `focus-window`, `forget-window`, `mark-seat-removed` byte-identical | `set-rule`'s optional TARGET changes from a computed default to `target-p`: nothing calls it with an explicit nil (checked at sketch time; `t/arrangement.lisp` and `t/commands.lisp` pass a rule, or a rule and `:root`). If the switch cases can't be driven on a test WM, moving them to headless `t/modes.lisp` is a plan adaptation (decide, log) |
| 04 outline on screen | S drafts the sheet | S: `wm-desired-chrome`, `give-chrome-role` by origin kind (with `create-chrome` passing the origin), `raise-screen-chrome` + its test rename in `t/chrome-applier.lisp` with a strip case; the headless steps in `t/chrome-headless.lisp` (precise protocol requests). pi: `default-style` keys, `scripts/perturb-defaults.lisp` keys, README rows, the `chrome-surface` docstring. S: PHASE-04/EX-7's WM-level `wm-desired-chrome` cases in `t/chrome.lisp` | host gate + integration + style-independence; VA-1 (`raise-tab-bars` gone from src/, t/, scripts/) | pi review of the README and docstrings | river role errors show only in integration → run it on the host after the applier change, before the headless test is written. A protocol error the design didn't foresee → consult (O to diagnose only after two failed attempts) |

## Charter notes for the seat

- **Sizing.** C1 takes two pure phases, C2 and C3 one each. C2 holds the
  only change to existing command behaviour; C3 is the only river work.
- **PHASE-04/EX-8 is the human's manual check (VH-1).** No agent can pass
  it. C3 completes every other exit, flips PHASE-04 `completed` with EX-8
  recorded as "pending VH-1" in notes and in the morning report; `/audit`
  verifies VH rows. The seat prints the VH-1 steps in the morning report.
- **Consult points** are interrupts only when they fire: PHASE-04's
  unforeseen protocol error; any phase that cannot end green after two
  attempts. Later phases depend on earlier ones, so a parked phase ends the
  run: push a notification and write the morning report.
- **Phase sheets.** Each phase runs `/phase-plan` just before it (it copies
  the phase's commitment-ledger quotes into the sheet), then `/execute`:
  flip `in_progress` → TDD red/green/**refactor** → green → `completed`.
  Weak rows (C-059 bindings, C-096 close/adopt) are carried by VH-1 and
  PHASE-02's void tests; a sub-orchestrator reads the test, not a keyword
  hit.
- **VT gate.** Run `doctrine slice verify-vt SL-008` at each phase's end.
- **Ledger bookkeeping** (variances, site changes) goes to Sonnet (user
  preference); the sub-orchestrator decides what the variance is.
- **Halt before audit.** After C3, write the morning report; the next step
  is the human's VH-1, then `/audit SL-008`.

## Open, for the seat to settle at preflight

1. Re-probe the quotient forms: they were rebuilt for SL-007 on
   2026-12-05; confirm the write form still runs `just test` and
   `just lint` green on the current tree.
2. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS`,
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`, permission mode: check and log.
3. `git status` / `jj st` at preflight: note what other sessions hold dirty.

## Run progress

(seat appends one entry per charter)

- **C1** (PHASE-01, PHASE-03), done 2026-12-05. PHASE-01 66a71bb8 (gate
  3249 / 0 warnings, integration 419, style-independence pass, VT-1..3 PASS);
  PHASE-03 c955c479 (gate 3305 / 0, integration 419, style-independence
  pass, VT-1..6 PASS). Spawns: Sonnet ×2 (t/ red from design tables and
  § Verification); pi ×2, ~$0.06. Two pi misses corrected (EX-9 exports,
  docstring). For audit: the two selection style readers stay internal per
  EX-9 while their neighbours are exported. Friction: phase completion
  re-widens the recorded delta; run `record-delta` after `completed`.
- **C2** (PHASE-02), done 2026-12-05. b06e3329 (gate 3329 / 0 warnings,
  integration 419, style-independence pass, VT-1..5 PASS). Spawns: Sonnet ×1
  (WM-level contract tests from § Verification and EX-8); pi ×1, $0.06,
  wrote src/ incl. the switch cases (tier moved from S: the design gives the
  code verbatim). A Sonnet fixture bug (history passed as one element) was
  hidden by the undefined-function red run; pi caught it. Two tests added
  (select-child lowering; selection held during a pending switch). Deferred:
  research.md staleness advisory, for audit.
- **C3** (PHASE-04), done 2026-12-05. 452e831d (gate 3347 / 0 warnings,
  integration 437 (+18, selection-outline-reaches-river), style-independence
  pass; verify-vt all phases PASS). EX-8 pending VH-1. Spawns: Sonnet ×2
  (red t/ tests from EX-2/EX-7; headless outline test with byte-level
  request assertions and two negative controls); pi ×1, $0.04. Misses fixed:
  Sonnet's stale-plan fixture shared no subtree with the plan (passed
  vacuously); pi's `&optional (wm *wm*)` on wm-desired-chrome.

## Morning report

All four phases completed: PHASE-01 66a71bb8, PHASE-03 c955c479,
PHASE-02 b06e3329, PHASE-04 452e831d. Final host gate 3347 checks /
0 warnings; integration 437; style-independence pass. No escalations, no
parked phases. Sonnet ×5, Opus ×0, pi ×4 (~$0.16). Open preflight item:
ISS-008 (lint fails on a cold fasl cache; jail lint advisory).

For audit: the selection style readers are internal (EX-9) though
documented in README and their neighbours are exported; research.md
staleness advisory; strips' raise order among themselves is not pinned;
README rows beyond EX-5; `wm-desired-chrome` drops the seat guard.

Next: the human's VH-1 (PHASE-04/EX-8), then `/audit SL-008`.

VH-1 (PHASE-04/EX-8): passed — the human, 2026-12-05.
