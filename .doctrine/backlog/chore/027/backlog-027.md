# CHR-027: Unit suite at its 5 s budget after SL-017's saver and restore tests

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The unit suite's wall time (`*suite-budgets*` in t/package.lisp, IMP-087: 5 s, reported not failed) went from ~4.0 s to 4.9 s during SL-017: the saver tests in t/saver.lisp take ~3.5 s (real delays, condition waits with deadlines), plus PHASE-07's restore tests. PHASE-09 adds more saver tests, so the suite will likely report "over".

Options: shorten saver delays further (tens of ms already); move the slowest timing cases to a separate slow suite; or raise the unit budget with a reason. `scripts/time-tests.lisp` finds the tests that pushed a run over. Source: SL-017 C4/C5 hand-backs (notes § Implementation run).

- SL-017 PHASE-11 (C8, 2026-12-07): integration 1014 / 0 at 76.0 s, over its 75 s soft budget (was 73-75 s; the three restart scenarios). Unit 5.5 s.

- ISS-035 (2026-12-11): 5.9 s.

- SL-031 (2026-12-14, RV-155 F-6): 6.2 s on the landed tip `2fb3e366` (5.8 s before SL-031 PHASE-05; its selection-contract property adds about 0.3 s).

- SL-033 (2026-12-16): 6.2 s before the slice (`78469e22`), 8.8 s after its PHASE-08 (`ee39a245`). The suite `subscribers` takes 2.5 s of it: threads, sockets, and waits for deadlines. Its slowest test is `a-slow-steady-client-gets-the-whole-batch`, 0.7 s.

## Task: audit the WM tests for ones that could be pure (user, 2026-12-16)

Go through the tests that build a whole WM and find those that check one
decision. Move each such decision into a pure function and test it there, as a
row for each case. Keep a WM test only where it shows that the WM asks the
function, or where the result depends on stored state or on the order of events.

Start from the largest files. Tests in each on 2026-12-16: `t/context.lisp` 192,
`t/pads.lisp` 110, `t/drag-session.lisp` 75. Measure first with
`scripts/time-tests.lisp`: the known slow tests are the saver's and the
subscribers', which wait on real time, so the gain in seconds is not known.

SL-035's design applies the same rule to its own tests (§ Key tests).
CHR-028 has the companion task: a simulated river for the integration suite.

2026-12-23 (RV-283 F-5): unit suite at 10.4 s after SL-048; SL-048 added about 1 s (context attribute tests).

2026-12-24 (SL-053, RV-307 F-9): unit suite at 14.1 to 14.7 s; 10.7 s before SL-053. The
project host, file source and picker tests launch real processes.
