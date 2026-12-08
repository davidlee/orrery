# IMP-087: Test suite wall-clock: measure, budget, and stop the growth

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

The gate keeps getting slower, and nothing stops the growth. Over the SL-011..SL-013 runs (2026-12-06/07) the check counts grew from `just test` ≈ 4390 / `just integration` ≈ 800 to 5413 / 874. Each slice added headless files that start their own river: pointer, drag, gesture (SL-012) and zoom (SL-013). `just promote` runs `gate` and `integration` again in a throwaway worktree with a cold fasl cache. The user notices the time (2026-12-07: "it can't keep getting slower indefinitely").

Evidence: check counts from the SL-013 run notes. Inference, not measured: most of the wall-clock time is river startup in the headless files, plus cold compiles in promote's fresh worktree.

## Work

1. **Measure first.** Time `just test` and `just integration` per file or suite, on a warm and on a cold cache (promote's worktree is cold). Record where the time goes.
2. **Fix the biggest costs** that the measurement shows. Candidates:
   - headless files share one river per run instead of starting their own;
   - waits and timeouts in headless tests that sleep for a fixed time instead of waiting for an event;
   - promote reuses a warm fasl cache keyed to its worktree, or the gate skips work it has already proved;
   - slow unit tests (large property or table sweeps).
3. **Budget.** State a wall-clock budget for `just test` and `just integration`, and a way to see it: print the time per run, and fail or warn when the run goes over. Then a slice that adds a headless file has to pay for it inside the budget.

Related: ISS-008 (cold-cache lint), `scripts/promote`, `t/headless.lisp`.

## Measurements (2026-12-07, 32 cores, `nix develop` shell)

Tool: `scripts/time-tests.lisp SYSTEM SUITE` times every leaf FiveAM test
on its own (written by a pi delegate, checked).

| run | warm | cold fasl cache |
|---|---|---|
| `just test` | 2.5 s | 5.3 s |
| `just lint` | 3.2 s | 3.7 s |
| `just integration` | 123 s | 137 s |

- Unit: 1500 tests, 0.93 s summed. Not the problem.
- Integration: 144 tests, 120.6 s summed. 78 of 132 timed tests take
  under 0.5 s; 18 take 2 s or more and hold most of the time.
- A headless river start+stop costs 0.06 s; with orrery 0.06-0.09 s.
  Sharing one river per run would save about 100 × 0.07 ≈ 7 s at most:
  not worth the coupling. (Measured.)

Per suite (s): control-headless 32.4, bindings 19.6, drag-headless 16.5,
pointer-headless 10.1, context-headless 9.9, chrome-headless 9.2,
session-script 6.5, modes 6.2, arrangement 4.6, shutdown 2.9, cold-cache
1.8, zoom 0.7, workspaces 0.2.

### Where the slow tests' time goes (read in code)

1. **Fixed held-keyboard holds, ≈ 37 s.** `call-with-held-modifiers`
   (`t/fixtures/pointer.lisp:194`) runs one wtype that sleeps
   `*hold-milliseconds*` (default 3000, `:136`) between its start and end
   probes, and always waits for the end probe. The body's own run time
   does not matter. Holds: drag swap and resize 8000 each
   (`t/drag-headless.lisp:106,152`), mode-local-button 6000
   (`t/bindings.lisp:471`), five tests at the 3000 default.
2. **Product timeouts waited out on purpose, ≈ 20 s** (control-headless):
   `call-in-wm :timeout 5` (`src/session/session.lisp:186`), a 2 s join
   floor (`src/session/control.lisp:345`), `(sleep 5)` / `(sleep 0.5)`
   (`t/control-headless.lisp:665,670`), a 2.5 s read deadline (`:601`), a
   15 × 0.2 s trickler (`:385`).
3. **Timing measurement, ≈ 5 s**: SWITCH-TIMING-IS-UNDER-THE-BOUND, 40
   presses each with wtype's 100 ms leading guard (`t/headless.lisp:124`).
4. **session-script, ≈ 6 s**: a fresh SBCL loads orrery; inherent.

## Done (2026-12-07, no slice; sketch agreed in session)

Commits `01ebb556`, `0ab131b8`, `6bab1840`.

1. **Held keyboard ends with its body.** wtype's `-` (read stdin) runs in
   sequence and blocks until EOF; every key and modifier command does a
   roundtrip first (read in wtype 0.5 `main.c`). The hold is now F12, `-`,
   F11: `call-with-held-modifiers` closes wtype's stdin when the body
   returns (`end-hold`). `*hold-milliseconds*` and the "body outlived the
   hold" error are gone; gesture step `(:until-stdin-closes)`. Red/green:
   `the-hold-lasts-as-long-as-the-body`. This replaced the sketched
   in-process virtual keyboard (no protocol binding or flake change).
2. **Control timeouts bindable.** The server keeps `*call-timeout*` (5 s)
   and `*join-floor*` (2 s) as it keeps its deadlines: read at start, kept
   in a slot. `answer` takes `:call-timeout`. Defaults unchanged, so
   SPEC-001 § control socket (1 s deadlines, 2 s floor) still holds. Tests
   bind 0.1-1 s. Perturbation rows added for both.
3. **Budget.** `run-suite` prints `SUITE: N s, within|over its B s budget`
   (`*suite-budgets*`: unit 5, integration 75). Over budget is reported,
   not failed. `scripts/time-tests.lisp SYSTEM SUITE` attributes time per
   test.

| suite | before | after |
|---|---|---|
| control-headless | 32.4 s | 13.9 s |
| bindings | 19.6 s | 7.4 s |
| drag-headless | 16.5 s | 1.0 s |
| pointer-headless | 10.1 s | 2.4 s |
| `just integration` (wall) | 123 s | 67 s |

Gate: unit 5765/0, integration 876/0, lint 0, perturb 17/17 + 2 new rows.

Not done: session startup (60-90 ms per test; sharing a river saves ≤ 7 s,
not worth the coupling); SWITCH-TIMING (a p95 measurement needs its
samples); session-script's fresh SBCL (inherent).

## Later (2026-12-09)

`just perturb` now runs both suites once, with every default perturbed
(ISS-027): about 90 s wall, about one `just integration` run. `just
integration` 81.5 s against its 75 s budget on that day.
