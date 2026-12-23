# DEC-423: stop answers an outcome, signals still-running when the WM thread outlives it, and never clears *wm*

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended 2026-12-23 (DEC-430, user agreed)

The last resort is now a process exit under `main` (DEC-430), so the `:last-resort` outcome does not arise: under `main` the process exits with its cleanup done; elsewhere a stop that outlives its deadline answers NIL and signals `still-running`.

## Amended 2026-12-23 (proportion review, user agreed)

(4) becomes one deadline: `:timeout` bounds the whole stop, the ordinary call taking what it needs and the join the rest, so the worst case is `:timeout`, not twice it.


## Amended 2026-12-23 (SL-049 reconcile, RV-287 F-4; user agreed)

Under `main` the stop answers `:exiting` (DEC-430). The worst case is `:timeout` plus the run time of an `end-session` call that has already started: a started call is waited for (DEC-121 (3)), and `end-session` sets one slot.
