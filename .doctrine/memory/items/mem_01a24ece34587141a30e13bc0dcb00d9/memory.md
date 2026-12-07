Seen in SL-016's run (2026-12-07):

- A pi `implement` run with the code already green spent its whole 900 s wall clock starting the host-only `just style-independence`. The run was lost for nothing.
- Another `implement` run hit its 60-request ceiling after wandering into `jj` and `.doctrine/` files.

How to apply, in every pi `implement` brief in orrery:

- Say which gates it may run: `just test`, `just lint` (both work in the jail now), or targeted tests.
- Name the forbidden recipes explicitly: `integration`, `style-independence`, `perturb`. They are host-only; the sub-orchestrator runs them on the host afterwards.
- Forbid VCS commands, and reads under `.doctrine/` beyond the files the brief names.
- Give an answer point (~40 requests) below the ceiling.

Related: mem.fact.orrery.pi-sandbox-dev-env (what the jail can run).
