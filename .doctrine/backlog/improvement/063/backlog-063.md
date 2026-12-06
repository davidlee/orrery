# IMP-063: Perturbation run in parallel: one child per perturbation at once, not in series

`scripts/perturb-defaults.lisp` runs its 11 perturbations one after another;
each child loads orrery and runs the unit and integration suites. About ten
minutes (user, 2026-12-06); `just test` is about ten seconds.

Each child already gets its own headless river and Wayland socket
(`t/headless.lisp`), and its own log file, so the children can run at once:
start all (or N = cores), then wait and report in order. Expected wall time
about one child's time, a minute or two (inference, unmeasured).

Risk: integration tests await on timeouts; CPU contention may make them
flaky. Bound N if so.

Also worth weighing: whether every perturbation needs the integration suite
(the keymap ones do; style probably does, via chrome).

## Done (2026-12-06, no slice; sketch agreed in session)

- `scripts/perturb-defaults.lisp`: one child loads orrery first (warm fasl
  cache, no concurrent compiles), then every perturbation's child starts at
  once (`start-child` with `:wait nil`); results print in list order.
- The first parallel run failed key-input tests at random. Cause: children
  started in one second named the same session directory, because every
  fresh SBCL starts from the same `*random-state*`; the first to finish
  deleted it. Fix: `fresh-temporary-directory` (`t/fixtures/directories.lisp`)
  draws from an entropy-seeded state; `t/headless.lisp`, `t/cold-cache.lisp`
  and `t/layers.lisp` use it (replaces two ad-hoc namers). Red/green test:
  `t/directories.lisp`.
- Timing: 50 s wall, three consecutive green runs (was about 10 min).
  No cap on concurrency needed at 11 children on 32 cores.

Gate: unit 3999/0, lint 0.
