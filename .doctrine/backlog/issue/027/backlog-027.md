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

## Second observation: fails under load without OOM (2026-12-09)

After the leaked foot clients were killed (ISS-028), with about 20 GB in use,
a full `just perturb` run failed 5 of 18 rows:

- `SWITCH-TIMING-IS-UNDER-THE-BOUND` in four rows: "no render matched within
  1 s after pressed for F5"
- `join-floor`: orrery's thread died on "Error dispatching events", meaning it
  lost its Wayland connection. A socket-name collision (ISS-017) is plausible.

The integration suite ran 97 s against its 75 s budget. Each failing row passed
when run alone (`just perturb <name>`, run one after another). So the full
parallel run is not a reliable gate on this host even with memory to spare.
Bounding the parallelism serves both cases.

## Done (2026-12-09, no slice; sketch agreed in session)

Not the bound proposed above: one child perturbs every default at once and
runs both suites once. That loads the host like one `just integration`, so
there is no parallelism to bound. `just perturb NAME` still perturbs one
default, to tell which one a failed test read.

- `scripts/perturb-defaults.lisp`: `child-forms` takes the selected entries;
  `perturbation-form` per entry; `run-child` waits; the warm-cache child and
  the per-row start/finish are gone.
- The first combined run found a dependency no single row could:
  `STOP-TAKES-TWO-SEQUENCES` (`t/seat.lisp`) failed under `rules` + `style`
  together (reversed rules make the root tabbed; the perturbed bar then
  leaves the window no size to propose). Each passes alone. Fix: the three
  tests that use `wm-with-new-window` run under `with-manage-config`.
- POL-002's statement now names the combined run (user agreed, 2026-12-09).
- Evidence: three consecutive combined runs green, 94 s, 89 s, 90 s wall;
  `just style-independence` pass; gate: unit 9597/0, lint 0. No foot
  processes left behind (ISS-028 fixed first).
