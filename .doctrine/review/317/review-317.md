# Review RV-317 — design of SL-057

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Reviewed: SL-057 design at e7908f74, with DEC-508 to DEC-515, the research and
its prototype, `src/session/`, `t/headless.lisp`, and river's source (fork
checkout 27cfd29).

Lines of attack, the launcher first:

1. Can the launcher tell a quit from a crash?
2. When retries run out, does the user always reach the greeter?
3. Who ends what, when River, the outer process or a child dies or hangs?
4. Does the required evidence show what the design says it shows?

Held up, no finding:

- Exit status separates quit from crash. `exit-code` gives 0 only when river
  sent `finished` or `unavailable`. `unavailable` prevents the managing line
  (`ready-p`), so it counts as a start failure. SBCL 2.6.9 still exits 0 when a
  thread outlives `:timeout 2` (tested with a stuck thread).
- River's TERM handler stops its loop, and it sends TERM to the init process
  group before it tears down (`river/main.zig`).
- Clients do not hold the launcher's stderr pipe: `uiop:launch-program` gives
  them /dev/null (tested).
- A replacement refused because the old binding is not yet free: the launcher
  reaps the old process first, and the new one waits on its first roundtrip
  until river has caught up. By reading, not reproduced.

Not examined: archive assembly and licences beyond the text, and a real Arch
login. The hung-SBCL test used a Lisp loop, not the missing-library spin.
