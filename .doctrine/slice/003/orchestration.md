# SL-003 orchestration sketch — PHASE-01..08

A working plan for the `/super-orchestrator` seat. The seat changes it as the
run learns; it is not a contract. Authority: `plan.toml`, `design.md` and
`commitment-ledger.toml`. Written 2026-12-04, after the plan reviews
(RV-008, RV-009 concluded) and the move to `ready`.

```
seat (/super-orchestrator, Opus; reads hand-backs only; human asleep)
  ├── charter A: PHASE-01, PHASE-02   pure L1: geometry, rule form, tree, rules, edge moves
  ├── charter B: PHASE-03, PHASE-04   pure L1: evaluator, plan, operations; property tests
  ├── charter C: PHASE-05             heavy: cell + WM cutover, retire the spike
  ├── charter D: PHASE-06             commands + default keymap
  ├── charter E: PHASE-07             integration tests 2–5, RV-007 F-4 control
  └── charter F: PHASE-08             docs; stops before VH-1 (human check)
then: halt, morning report. VH-1 and /audit are the human's.
```

The order is the plan's array order. No phase runs in parallel: each one
gates the next, and every phase shares `src/packages.lisp` and `orrery.asd`.
PHASE-04 could run beside PHASE-05, but serial order keeps the commits clean.

## Workers: Anthropic only (user direction, 2026-12-04)

This run overrides the default of `/super-orchestrator` and of
`sub-orchestrator`, which is pi first. **No quotient pi workers.** Each
sub-orchestrator spawns `capsule-worker` with a `model` override, one child
at a time, and states its reason in the spawn prompt.

| role | model | why |
|---|---|---|
| contract tests transcribed from EX/VT criteria | Sonnet | close adherence to criterion wording |
| implementation of pure L1 phases (01–04), commands (06), docs (08) | Sonnet | well-specified by the design |
| implementation of the WM cutover (05) | Opus | reap ordering, error containment, multi-file changes with live-protocol risk |
| PHASE-07 helpers and tests | Opus | SBCL threads, debugger hooks, CLOS methods on protocol generics, negative controls |
| per-phase review (03, 05, 07) | Opus, fresh | the evaluator contract, the cutover and the integration discriminators carry the most risk |
| diagnosis after two failed attempts | Opus | judgement |
| any Sonnet task that is struggling | Opus | user direction, 2026-12-04: a Sonnet worker that misses its brief, needs a second re-brief, or hands back a loose result is replaced by Opus rather than retried |

The sub-orchestrator itself is Opus. It reads every test a worker writes
and runs the gates itself. It does not implement.

Because capsule-workers run on the host in the main worktree, they **can**
run `just integration`. That satisfies the host constraint of PHASE-05,
PHASE-06 and PHASE-07 (EN-2). The quotient form probe in the seat's
preflight is skipped because no pi runs.

## Standing facts (copy into notes § Implementation run at preflight)

- **Gates (host):** `direnv exec . just gate` runs unit tests and lint, and
  takes about 2 s. `direnv exec . just integration` takes about 9 s and was
  120 of 120 green on 2026-12-04. Agent shells lack the dev environment, so
  always wrap commands in `direnv exec .` (mem.fact: "Agent shells here
  lack the current dev env").
- **VCS:** jj, colocated. Commit with `jj commit -m "<msg>" <paths…>`,
  naming the paths. Never use `git stash` or `git checkout` (user rule).
  Never stage `.doctrine/state/`.
- **Other writers:** the user owns `AGENTS.md`, which is modified in the
  working copy. Leave it alone and never commit it.
- **Phase boundary:** flipping a phase to `in_progress` stamps HEAD. For a
  one-commit phase, run
  `doctrine slice record-delta 3 PHASE-NN --commit <sha> --force`, then
  `doctrine slice verify-vt 3`.
- **Id-allocating verbs** (`backlog new`, etc.) need
  `DOCTRINE_RESERVATION_FALLBACK=1` here (memory).
- **ASDF mtime:** wait more than 1 s between editing a source and running
  a test against it, for negative controls in particular (memory).
- **Lint** counts FiveAM test-body warnings and deferred warnings, so a
  lint result of 0 can be trusted (memory).
- **Test names:** FiveAM prints test names only on failure. Confirm that a
  VT's tests ran by running them by name (`fiveam:run!`).
- **Raiser acts** on RV-007 (verifying F-4) are the user's. After PHASE-07,
  leave F-4 `answered` and name it in the morning report.
- **Property-test library:** cleared by the user. If FiveAM's `for-all`
  proves costly, add `check-it` or `cl-quickcheck` to `flake.nix`
  (variance on C-91), and log it as "decided". Any other new dependency is
  an escalation.
- **Deferred, do not touch:** RSK-001 (zero-area focus). Governance text
  (ADR-004, CPT-002, CPT-003, DEC-008, DEC-011, DEC-017, IMP-007, REQ-009)
  waits for reconciliation.

## Per-phase pattern

1. **Phase sheet** (`/phase-plan`, lightly). Copy the ledger rows that
   cite the phase into the sheet: filter `commitment-ledger.toml` with
   python3 tomllib for `satisfied_by` entries starting `PHASE-NN/`. Record
   the decisions the design leaves open as D1..Dn. The sheet is the
   workers' brief.
2. **Pre-wire `orrery.asd` and the package exports yourself**: add
   placeholder files that contain only `in-package`, so workers never race
   on the asd.
3. **Red tests** with a Sonnet capsule-worker. Read every test. Check *why*
   each one is red. Past slices had one defective test per phase: an
   inverted fixture, `=` on NIL, an assertion that could never pass.
4. **Green**, with a separate worker (the model per the table above). It
   must not edit tests. Done means `just gate` is green.
5. **Refactor**, then test helpers. The design's helper goals (design
   § Verification → Test helpers) are goals only: find what exists in
   `t/headless.lisp` and `t/seat.lisp` and extend it; do not duplicate.
6. **Verify:** run all three gates yourself, run at least one negative
   control per contract, and run `verify-vt`. Record the results in notes
   § PHASE-NN verification.
7. **Review** (03, 05 and 07: fresh Opus, given the phase diff, the EX/VT
   criteria and the ledger rows). Findings go through `/feedback`; anything
   out of scope goes to `doctrine backlog new`.
8. Commit, flip the phase to `completed`, run record-delta, update the
   harvest.

## Charter A — PHASE-01, PHASE-02

What could go wrong:
- **`rect` widening.** Slots become rationals with non-negative width and
  height. PHASE-03/EX-2 relies on the struct's type check signalling when
  a rule computes a negative size, so pin that check with a test here.
- **Trait leakage between tests.** `rule-traits` is stored on the symbol's
  plist. Tests that set traits must use fresh symbols or restore them, so
  one test cannot change another's result.
- **The tree literal helper.** Its notation sets how readable every later
  test is. Keep it small: plain data that prints as it reads.
- **PHASE-02/EX-7 comes first in PHASE-02 (RV-009 F-1).** Rename the
  spike's `master-stack` to `spike-master-stack` before defining the rule.
  Otherwise there is an arity WARNING in lint, and `arrange` fails at run
  time. Do not reuse the FiveAM suite name `master-stack` from
  `t/layout.lisp`.
- **Divider arithmetic** in `master-stack-move-edge`: the clamp keeps
  the floor at both ends. Test `:ratio` below the floor and above
  1 − floor.

## Charter B — PHASE-03, PHASE-04

- **`round` is banker's rounding** in CL: halves round to even. The
  partition stays exact, because a shared edge rounds alike for both
  sides. Hand-computed expectations in tests must still use the same
  rounding.
- **The unit test for rule redefinition** redefines through
  `(setf fdefinition)` and restores in `unwind-protect`.
- **`sendable-rect-p` at 2³¹:** check the far edges as well as the size.
- **PHASE-04 generators:** no name may collide with FiveAM's exports
  (`gen-tree`; RV-009 F-7). Fix the random state with one macro. Keep the
  run time small: the unit gate takes about 2 s today, and a property
  suite that adds more than a few seconds should shrink its counts. A
  defect a property finds is fixed in PHASE-04 and pinned by a unit test
  (EX-3).

## Charter C — PHASE-05 (one phase, heavy)

Needs: `src/wm/cell.lisp`; the rewrite of `wm.lisp` (reap, adopt,
arrange, render); retiring `layout.lisp`, `spike-master-stack`,
`split-evenly`, `window-rect`, `t/layout.lisp` and `t/spike.lisp`; the
packages, the facade and `t/layers.lisp`; `t/cell.lisp`; integration
test 1.

- **Reap order:** call `cell-remove-windows` before the first proxy is
  destroyed. VA-1 checks this by reading the code; PHASE-07's tests 4 and
  5 exercise it.
- **arrange:** empty the plan first, catch any error from `evaluate`, and
  warn naming the condition. A contained failure must not stop
  `send-focus`.
- **The hand-built WM fixture.** `wm-with-seats` uses
  `(make-instance 'wm)` with no initargs, so the `cell` slot needs an
  initform. The arrange-failure unit test needs an output with a non-zero
  size (`make-output` with a nil proxy) and must send nothing.
- **Adopt** must be a tree edit reachable without a proxy (EX-3), so that
  several new windows can be shown landing in order.
- **The facade** (EX-5): the design names only what leaves it. Choose the
  REPL surface for rules and the cell, and log it as "decided".
- **Integration regression:** the existing bindings, shutdown and
  cold-cache tests must pass unchanged. The default keymap still names
  `focus-previous`, which still exists until PHASE-06.
- **Out of bounds:** `src/river/river.lisp`, `src/session/`,
  `src/wm/seat.lisp`, `src/wm/bindings.lisp`, `vendor/` and `justfile`
  stay unchanged (EX-8). A need to touch them is an escalation.

## Charter D — PHASE-06

- **Commands read `*wm*`**, so the unit tests bind `*wm*` to a hand-built
  WM whose cell holds a tree of symbols. `t/commands.lisp` is new.
- **The rename** to `focus-last` and the keymap change happen together, so
  `Super+Tab` never names an unbound command.
- **Arrow key names:** `Right`, `Left`, `Up` and `Down` are xkb keysym
  names. Check that `parse-key` accepts every new key string in a unit test
  of the default keymap.
- **The integration suite** must still pass. `t/bindings.lisp` presses
  only the keys it binds itself, but check it.

## Charter E — PHASE-07 (one phase, heavy; RV-007 F-4)

- **Passive size observer:** an `:after` method on
  `river-window-v1-dimensions`, defined in the test package, pushing onto a
  locked queue. The layer check scans `src/` only. Remove the method after
  the test, or gate it with a special variable.
- **Skip helper:** under `just integration` the debugger is disabled
  (`--non-interactive`), so an unhandled WM-thread error ends SBCL. Bind
  `sb-ext:*invoke-debugger-hook*`, or add an `:around` method on
  `dispatch-wayland-event`, to invoke `orrery.river::skip-event` and record
  the condition. Skip *every* error, not only the injected one (RV-009 F-2).
  Restore the hook in `unwind-protect`.
- **F-4 discipline:**
  - Between redefining the rule and observing the size change: no
    `in-wm`, no `call-in-wm`, no `press`, no `spawn` and no close.
  - Compute the expected sizes before the step.
  - Read the tests yourself to check this.
  - Then the control: redefine `refresh` to do nothing, by
    `(setf fdefinition)` and restoring it afterwards. Test 3 and test 4's
    recovery leg must each fail by timeout. Restore `refresh`; both must
    pass. Record this in notes (EX-6, VA-1).
- **VA-2:** remove the plan-emptying step from reap; test 5 must fail.
  Restore it; test 5 must pass. Record this.
- **Test 5:** set `*root-keymap*`'s value to a non-keymap directly on the
  WM thread (`update-keymap` refuses it), and wrap the test in
  `with-saved-root-keymap`.
- **Run time:** wait for timeouts only in the negative controls.

## Charter F — PHASE-08 (light; has a human step)

- Docs: README.md and `.doctrine/project-orientation.md` (EX-1). A Sonnet
  worker drafts them; the sub-orchestrator reads them against the design.
- **VH-1 is the human's.** Complete every other criterion. Write a VH-1
  checklist into notes: `just nested`, three foot terminals with
  `foot -o colors.alpha=0.7`, then the EX-2 steps. Leave PHASE-08
  **in_progress**, with VH-1 pending. The morning report names VH-1, then
  `/audit SL-003`.

## Escalation tripwires specific to this slice

- A change under the paths that stay unchanged (above), except a
  property-test library in `flake.nix`.
- Any new runtime dependency.
- Weakening the F-4 control, VA-2's negative check or the resize floor.
- Contradicting ADR-002..005, DEC-008, DEC-017, DEC-019, QUE-005, CON-001 or
  a recorded user ruling (RSK-001 deferred; tolerances on RV-009 F-5 and
  F-6).
- A non-goal: nesting built by the WM, directional focus, `run` or `grid`,
  floating windows, pointer resize, gaps or borders.

## Seat preflight still to run

1. Check background tasks and spawn depth. As of 2026-12-04 both are
   unset: spawns notify, and the depth is OK. Check the permission mode: in
   `default` mode the run stalls on prompts while the user sleeps.
2. Skip the quotient probe (no pi). Confirm the host gates are green:
   `direnv exec . just gate`, then `direnv exec . just integration`.
3. Write notes § Implementation run from "Standing facts" above. Run
   `doctrine slice status 3 started`, commit, then charter A.
