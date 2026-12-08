# ISS-028: Integration tests leak foot clients: they outlive their headless river and pile up across runs

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Symptom

2026-12-09: the host had **1942 `foot` processes**, about **19 GB RSS**
together. The oldest were more than a day old. 1830 had PPID 1 (orphans). The
user runs ghostty, not foot, so every one came from a test. Only 90 carried the
live session's `WAYLAND_DISPLAY` (wayland-4), and those match socket names
reused across runs (ISS-017). The other 1852 pointed at headless displays that
no longer exist. A sample was asleep in `futex_do_wait` with one socket fd:
alive, but doing nothing.

This leak is the larger share of the memory pressure behind ISS-027's earlyoom
events. A second full perturb run, and then a single-perturbation run, were
OOM-killed with the leak in place.

## Cause (inference)

`spawn-windows` (`t/headless.lisp:184`) calls `spawn` (`src/session/session.lisp:267`).
`spawn` starts `env … sh -c foot` through `uiop:launch-program` and keeps no
handle. When the headless river stops, nothing kills its clients. foot does not
exit when its compositor goes away: it hangs on a futex instead. Each
integration run leaves its windows behind, and runs accumulate them. A
perturbation run multiplies this by the number of rows.

## Proposed fix

The headless fixture owns the clients it starts. Either record each spawned
process and terminate it when the river stops, or start the rivers' clients in
one process group or cgroup and kill that group at teardown. Then add a check
to the integration suite: after teardown, no client the suite started is still
alive.

Why foot hangs on a lost display, rather than exiting, is worth one look. It
may be a foot bug, but the fixture must clean up either way.

## Interim

Kill the leftovers: `pkill -x foot`. That is safe only on a host where foot is
used only by tests, as it is here.

## Leak rate (2026-12-09)

After the foot clients were killed (SIGTERM does not work; they need
`pkill -KILL -x foot`):

- one full parallel perturb run left 41;
- five single-row runs added about 6 each (41 → 54 → 66 over the last three).

## Done (2026-12-09, no slice; sketch agreed in session)

- `call-with-headless-river` (`t/headless.lisp`) notes the image's live child
  processes before the river starts (`live-children`, over SBCL's
  `sb-impl::*active-processes*`) and, after stopping the river, SIGKILLs and
  reaps every child started since (`end-children-since`). `spawn` execs
  through `env` and `sh -c`, so each client is a direct child of the test
  image. A shell pipeline would leave grandchildren; no test starts one.
- Red/green test: `RIVER-TEARDOWN-ENDS-THE-CLIENTS-ITS-SESSION-STARTED`
  (`t/shutdown.lisp`).
- Evidence: `just integration` 1072/0 (81.5 s); foot count on the host before
  and after the run: 1 and 1 (the 1 was the red run's leftover). Lint 0.
