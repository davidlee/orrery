# Implementation Plan SL-021: Nested tab bars give way without overlap; chrome property seed-independent

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Two phases, because the design divides in two and the halves are answered by
different machinery. PHASE-01 replaces the seam-band test with the rule read off
placed boxes and pins the shapes that state it — fixtures, two pure tests, the
retirement of `bar-seam`, and the prose that still describes a seam band.
PHASE-02 moves the overlap property's reach off the random seed by running those
same exemplars through its own oracle first, restores `*property-seed*` to
20260101, and takes the design's beyond-the-suite evidence once against its own
tip. PHASE-01 also carries the overlap oracle into the fixtures, because its own
pure test has to call it (RV-099 F-1).

The coupling runs one way: the property's exemplars *are* PHASE-01's fixtures, and
their shapes are only meaningful once the rule reads placed boxes. So the rule
goes first, and the property second. Nothing in PHASE-01 needs the property, and
nothing in PHASE-02 needs the seed to reach the shapes — which is the point.

## Sequencing & Rationale

**Why the fixtures live in `t/fixtures/plans.lisp` and are named once.** The
design's shapes are used twice: by the pure tests that state their geometry and by
the property that must reach them on every seed. STD-003 says shared test support
lives in `t/fixtures/`, one helper per idea, so `barred-plan` moves there from
`t/chrome.lisp` rather than being duplicated or reached across test files.

**Why the overlap oracle moves with them** (design amendment, plan review RV-099
F-1). Test 1 asserts no fill overlap, and the only oracle that can say so is
`fill-overlap-defect` with `rects-intersect-p` — which sat in `t/properties.lisp`,
a file the system loads *after* `t/chrome.lisp`. FiveAM compiles a test body when
its file loads, so the call would be an undefined-function warning: `just test`
green, `just lint` at one warning, POL-001 broken at a boundary that reads green.
The two functions move to the fixtures, beside `screen-fill-rects` and
`visible-chrome`, which `fill-overlap-defect` already calls — the split was
half-made. The row-28 assertion stays as well as the oracle: the first pins the
original defect as geometry, the second checks every visible fill the exemplar
renders.

**Why each phase ends green.** The two phases are cut so that a red-then-green
cycle fits inside each one: PHASE-01's tests go red against the seam band and
green with the rule; PHASE-02's property goes red when the seed stops being
load-bearing and green when the exemplars supply the reach. No phase boundary
sits at a red tree, because the gate that ends a phase (POL-001, POL-002) cannot
honestly be reported there.

**Why the probes are run in PHASE-02 and again at audit.** The design's
Verification rows 6 and 7 are agent-mode evidence taken "at audit". Running them
once against PHASE-02's tip is cheap and puts a defect where it can still be
fixed inside the slice; audit re-runs them from the design's table, which remains
the authority. The plan therefore claims a run, not the design's audit act.

**Why a probe-adaptation phase was dropped.** RV-095 F-2 and F-7 recorded that
`probe-sl021-holes.lisp` could not run against the landed rule and, once adapted,
still overrode it. Re-reading the committed script shows the adaptation landed:
it calls the three-argument `giving-way-edge` and confines its own seam
arithmetic to computing the *old* rule's edge for comparison. Planning had
assumed an edit was outstanding; there is none, so the phase that would have made
it went with it.

**Research baseline.** `doctrine slice research 21` reports drift against a
baseline stamped 2026-12-08: the scope was edited and `design.md` appeared
afterwards. Neither changes the evidence the design rests on — the counterexample,
the rule-A scan and the ten-seed measurement in `research.md` are about the code
as it stands, and the drift is downstream authoring. Restamped on that basis
rather than refreshed, so a later reader sees a deliberate decision rather than a
silent one.

**Why the seed moves back, and why no trial count moves.** SL-019 moved
`*property-seed*` from 20260101 to 20260102 because 20260102 passed; RV-092 F-1
records that as a bad reason (the seed was hiding a defect, not reaching a shape).
This slice restores the seed and moves the reach onto fixed exemplars instead.
The trial count stays where it is: CHR-027 binds every slice that touches this
property, and the suite already reports itself over budget, so the slice buys its
coverage with shapes rather than trials.

## Notes

- The design accepts two gaps and this plan does not close them: the
  level-skipped and clamped-to-nothing bars are stated by no test, and the
  suite's time budget stays over its baseline. Both are recorded in the design as
  accepted, not as coverage.
- One obligation leaves the phases for reconcile: SL-005's design paragraph on
  what is under a bar gives way is rewritten around placed bars. PHASE-02 records
  it so the handoff carries it.
- ISS-023's perturbation flake is out of scope and still binds the gate: the
  perturbation run must be green at both phase ends.
