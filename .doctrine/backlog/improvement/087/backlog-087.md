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
