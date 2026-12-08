# ISS-027: Parallel perturbation run starts every child at once and can exhaust host memory

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Symptom

2026-12-09, 01:11–01:12 (+11:00): earlyoom reported low memory (mem ≤ 5%,
swap ≤ 10%) nine times on the 60 GB host. It sent SIGTERM to Signal
(Electron) renderers and a node process, escalated one to SIGKILL, and that
kill failed ("Timer expired"). earlyoom picks by `oom_score`, so the log
never names the process that held the memory.

In that window a jailed pi worker was patching SL-022 (RV-096). It ran
`just perturb` three times (one run, then two reruns) and then
`just style-independence`. Its first perturb run had six timing-sensitive
failures in the headless and session tests; the two reruns were clean.

## Cause (inference, not reproduced)

`scripts/perturb-defaults.lisp:171` starts every selected perturbation at
once: `start-child` runs `sbcl` with `:wait nil` (IMP-063). With 18 rows
that is 18 SBCLs, each loading orrery and running both suites, and each
integration suite starts its own headless rivers. Nothing bounds the
number. Memory use grows with the row count (CHR-019 would add more rows)
and with the suites.

The six timing failures in the first run fit memory pressure. ISS-023 (one
headless session test failed once in a parallel run, then passed) and
ISS-017 (the parallel run uses up the 32 Wayland socket names) have the
same root cause: unbounded parallelism.

## Proposed fix

Bound the number of children running at once. Start at most N, and start
the next when one finishes. N comes from a `jobs` parameter on the recipe
and has a conservative default, such as a small fixed number or one sized
to available memory over a measured per-child peak. Measure one child's
peak RSS first, so the default rests on a number.

A bound also eases ISS-017. It does not fix it: a few children can still
collide on socket names.

## Verification

- The run passes with the default bound, and its wall-clock time is
  recorded against IMP-087's budget.
- During the run, host memory stays clear of earlyoom's threshold. Watch
  `free` or the earlyoom journal while it runs.
