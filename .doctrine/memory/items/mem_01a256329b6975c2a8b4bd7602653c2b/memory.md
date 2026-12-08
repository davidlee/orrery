`just perturb` (POL-002's gate) starts every perturbation child at once
(`scripts/perturb-defaults.lisp:171`, ISS-027), and each child runs both suites,
headless rivers included. On the 60 GB host this gives:

- **OOM** when leaked test clients have piled up. Integration tests spawn `foot`
  and never kill it, and foot hangs instead of exiting when its river goes
  (ISS-028). Check `pgrep -c -x foot` before a run. Clean up with
  `pkill -KILL -x foot`: SIGTERM is ignored, and only tests use foot here.
- **Load failures** even with memory free. Seen: `SWITCH-TIMING-IS-UNDER-THE-BOUND`
  ("no render matched within 1 s"), an orrery thread dying on "Error dispatching
  events", and integration at about 97 s against its 75 s budget.

To get POL-002 evidence until ISS-027 is fixed, run the full run once, then
re-run each failed row alone with `just perturb <name>`. Record the per-row
result. SL-022 closed on that basis (RV-097 F-6).
