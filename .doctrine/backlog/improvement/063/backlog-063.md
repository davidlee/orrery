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
