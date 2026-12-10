# The facade export list omits `rule-traits-style-params`, so the unit suite is red

## What happens

`just gate` fails on the tree at `0184ee8f`, before any SL-025 work:

```
FACADE-EXPORTS-PUBLIC-API in LAYERS [The external symbols of ORRERY are exactly
the curated API.]:
     unexpected ORRERY exports: ("RULE-TRAITS-STYLE-PARAMS")
unit: 5.5 s, over its 5 s budget
error: recipe `test` failed with exit code 1
```

`just perturb` fails on the same single test — one cause, so POL-002's
default-perturbation gate cannot pass either. `just integration` is green
(1094/1094 checks, 83.6 s).

## Cause

`src/packages.lisp:499` exports `#:rule-traits-style-params` from `ORRERY`
(annotated 2026-12-10 14:16, change `wptnlovs`, SL-024's opt-in `:style-params`
trait). `t/layers.lisp:194`'s `*facade-exports*` never gained the name, and
`facade-exports-public-api` (`t/layers.lisp:256`) asserts the two agree.

## Fix

Add the name to `t/layers.lisp`'s list, where its neighbours are. Test-only; no
source change.

## Why it is an issue and not a quick edit

It reddens the whole suite for every phase after it, so a worker cannot tell its
own regression from the baseline's. SL-025/PHASE-01's entrance criterion EN-2
("gate green on the start revision") therefore cannot be met as written; the run
records the deviation and substitutes an evidence-backed check (the same single
failure before and after, zero other failures).

Fix it while SL-025 is audited, so the slice's closing gates are honest, and
re-check `t/layers.lisp`'s list whenever a package gains an export.

## Resolution

Fixed as described: `rule-traits-style-params` joins `rule-traits-reserve` in
`t/layers.lisp`'s curated list. Test-only; no source change.

Evidence, on the tree that carries SL-025's five phases:

```
just test  → Did 12553 checks.  Pass: 12553 (100%)  Fail: 0
just lint  → lint: 0 warnings
```

The count moves 12552 → 12553 because `facade-exports-public-api`'s previously
red check now passes; no other check changed. Fixed ahead of SL-025's audit so
the slice's closing gates (POL-002 among them) are honest rather than waived.
