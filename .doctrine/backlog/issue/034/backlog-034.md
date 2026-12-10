# ISS-034: The perturbation driver stops at the unit suite, so a red unit test hides the perturbed integration run

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What happens

`scripts/perturb-defaults.lisp` runs both suites in its child through
`every` over `(:unit :integration)` (`child-forms`, `:100-102`). `every`
short-circuits, so as soon as the unit suite fails, the integration suite never
runs — and nothing in the transcript says so. The child's log simply ends at the
unit suite's failure details.

Found while collecting POL-002's evidence for SL-025. `just perturb` exited 1 on
the facade red (`ISS-033`, `FACADE-EXPORTS-PUBLIC-API`, a missing
`RULE-TRAITS-STYLE-PARAMS`) and `/tmp/orrery-perturb-all.log` contains no
integration output at all: `grep -c INTEGRATION` → 0.

## Why it matters

POL-002 is satisfied by "the default-perturbation run green", and the driver's own
header says it runs *both* suites. On a red unit suite the perturbed integration
half is structurally uncollectable, so the policy cannot be checked at all — not
merely waived. Any slice that ends on a known red loses that evidence silently,
which is the failure mode the driver was written to avoid (it prints the failed
test names precisely so a red is diagnosable).

## Fix

Collect both results before deciding, e.g.

```lisp
(list "(uiop:quit (if (every (lambda (suite) (handler-case ...)) ...) 0 1))")
```

becomes a `loop`/`mapcar` that runs every suite, prints each failure, and quits 1
if any failed. Cheap: the unit suite is 5.5 s, and a diagnosing run is already
paying for the load.

Note the ordering question too: `(:unit :integration)` runs the fast suite first,
which is the right order for a diagnosis once the short-circuit is gone.

## Resolution

`child-forms` now maps over `*suites*` inside `every`, so every suite runs before
the verdict is taken:

```lisp
(every #'identity (mapcar (lambda (suite) (handler-case ...)) '(:unit :integration)))
```

`mapcar` evaluates all elements first; `every` then reduces the results. The
suite list moved to `*suites*` so the driver has one place to say what it runs,
and the docstring records why a bare `every` over the suites is wrong.

Evidence — the same tree as ISS-033's, with both halves now collected:

```
just perturb → all: pass
  child log: Did 12553 checks.   (unit,   0 failures)
             Running test suite INTEGRATION
             Did 1094 checks.    (0 failures)
```

`grep -c INTEGRATION /tmp/orrery-perturb-all.log` was 0 before, 1 now.

Not covered by a test: `scripts/` has no suite, so the driver's own behaviour is
unverified beyond the run above. Recorded as a gap in SL-025's audit rather than
built here — a spawned-child test is a harness, not a one-line fix.
