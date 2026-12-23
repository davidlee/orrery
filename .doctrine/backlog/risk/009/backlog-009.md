# RSK-009: stop's 5 s join timeout lets with-saved-values restore while the WM thread still runs

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-006 PHASE-07 review (F-8, 2026-12-05; notes § Autonomy log,
"noted only"). Predates SL-006.

`orrery:stop` joins the WM thread with a 5 s timeout
(src/session/session.lisp, around :144). If the join times out, the caller
returns while the WM thread still runs. In tests, `with-saved-values` then
restores special variables (keymaps, test hooks) under a thread that may still
read them, so a slow teardown could make a later test flaky or pass for the
wrong reason.

SL-006's two-phase stop adds one manage round trip, well inside 5 s, so it
does not widen the window. Options: fail loudly on a join timeout in tests, or
have `stop` report the timeout so callers can refuse to restore.

## Mitigated by SL-049 (2026-12-23)

`stop` never clears `*wm*` now, and a stop whose deadline passes no longer
returns quietly: outside `main` it signals `still-running` (DEC-423). A test
whose stop times out therefore fails loudly instead of restoring under a live
WM thread unnoticed. The restore can still run while the thread lives on that
failing path, which is why this is mitigated, not fixed.
