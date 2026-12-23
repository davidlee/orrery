# DEC-423: stop answers an outcome, signals still-running when the WM thread outlives it, and never clears *wm*

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amended 2026-12-23 (DEC-430, user agreed)

The last resort is now a process exit under `main` (DEC-430), so the `:last-resort` outcome does not arise: under `main` the process exits with its cleanup done; elsewhere a stop that outlives its deadline answers NIL and signals `still-running`.

## Amended 2026-12-23 (proportion review, user agreed)

(4) becomes one deadline: `:timeout` bounds the whole stop, the ordinary call taking what it needs and the join the rest, so the worst case is `:timeout`, not twice it.
