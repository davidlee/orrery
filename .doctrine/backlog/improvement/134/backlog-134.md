# The perturbation driver has no test, so a driver defect is found only by a red run

## What happens

`scripts/perturb-defaults.lisp` is the gate POL-002 is checked against, and
nothing tests it. ISS-034 lived in it undetected: `every` over `(:unit
:integration)` short-circuited, so a red unit suite silently suppressed the
perturbed integration run. It surfaced only because SL-025 ended on a known red
and the missing integration output was noticed by hand.

## Why it matters

A gate that is itself unverified fails in the direction that looks like success:
the run reports what it managed to do and says nothing about what it skipped.
That is the same failure mode the driver's design tries to avoid elsewhere (it
prints failed test names so a red is diagnosable).

## Sketch

Test the driver's behaviour, not its strings. Criterion: from a stub state where
suite 1 fails, the child still reaches suite 2 and the exit status is non-zero.

Two shapes, in order of preference:

- Factor `child-forms` so the generated forms can be run against a stub
  `orrery/tests:run-suite` (both suites recorded, first raising) in one spawned
  sbcl; assert both were reached and the status is 1.
- If the spawn is too costly for the unit suite, cover it in the integration
  suite, where spawning processes is already normal.

Either way the test must fail if `every` goes back over the suite list directly.
