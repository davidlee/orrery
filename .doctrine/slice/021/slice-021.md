# Nested tab bars give way without overlap; chrome property seed-independent

## Context

ISS-024. The property `chrome-fills-do-not-overlap` (t/properties.lisp)
checks that no two visible chrome items paint the same pixel. It has two
faults, both older than SL-019, which exposed them:

1. **A real overlap.** At 1000 trials, seeds 20260101, 1 and 2 falsify it.
   Every counterexample has the same shape. An outer `tabbed` bar has an
   inner `tabbed` container directly below it, and the inner container's
   reserve is tiny (a `:bar-height` of 3–4 px). The inner bar gives way to the
   outer bar, so it is dropped to the outer bar's lower edge. A window inside
   the inner container also gives way, but `giving-way-edge`
   (src/model/chrome.lisp) gives it the first matching bar (the outer one).
   It also computes seams from the reserve and ignores `placed-bar-drop`. So
   the window's top ring starts at the outer bar's edge, which is where the
   dropped inner bar paints. Seed 2: `(:ring 6 :top)` at `(-809 70 1165 3)`
   overlaps `(:bar 3)` at `(-809 70 6 3)`.
2. **Reach guards that hang on the seed.** The property also counts trials
   that reach rare shapes. At the suite's 300 trials, "a window top inside a
   bar's outer band" is reached at only 3 of 10 seeds. "A bar gives way to a
   bar above it" also misses at some seeds.

SL-019 PHASE-06 moved `*property-seed*` from 20260101 to 20260102 because
20260102 passes. RV-092 F-1 records that as a bad-reason change (user,
2026-12-08); this slice undoes it.

The give-way rule comes from SL-005's design (§ Desired chrome → Tab bars,
"What is under a bar gives way") and ISS-006. A descendant gives way when its
top lies in `[seam, seam + O)`, with seam = reserve bottom + before and O = the
outer band. That rule assumes one bar above. It does not say which bar a
window gives way to when two nested bars both claim it, or where a dropped
bar's seam is.

A naive patch was tried and rejected (ISS-024): seam plus drop, giving way to
the lowest matching edge. It removed the three overlaps and caused new ones at
seeds 3, 5, 6, 7, 99, 20260101 and 20260102.

## Scope & Objectives

- Decide the give-way rule for nested and dropped bars: which bar a
  descendant gives way to, and where a dropped bar's band lies. Then implement
  it in `src/model/chrome.lisp`, with pure tests that state the counterexample
  shapes.
- Make the property's reach guards pass at any seed. Either bias the
  generator toward the rare shapes, or add fixed examples that always contain
  them.
- Put `*property-seed*` back to 20260101.

## Non-Goals

- Other chrome: ring colours, tab content, the selection frame, floats.
- Changes to how tab bars look beyond where they start and what gives way.
- The perturb flake (ISS-023) and the unit-suite time budget (CHR-027).

## Affected surface

- `src/model/chrome.lisp`: placed bars, `giving-way-edge`, `bar-drop`,
  `window-ring-strips`.
- `t/properties.lisp`: `chrome-fills-do-not-overlap`, its generators
  (`sliver-weight`, `gen-chrome-style`, `gen-tree-literal` weights), reach
  guards, `*property-seed*`.
- `t/chrome.lisp`: pure tests for the decided rule.
- Possibly `t/fixtures/plans.lisp` (chrome helpers).

## Risks, assumptions, open questions

- **Open: fix the geometry, or rule out the shape?** ISS-006's user ruling
  (2026-12-05) preferred making degenerate tiles "impossible or harmless"
  before changing DEC-040's give-way wording. Here the trigger is a nested
  reserve only a few pixels high, below a parent bar. Design must weigh
  (a) a give-way rule that is correct for nested drops against (b) a floor
  that stops a bar or tile being that small, which would make the shape
  unreachable.
- **Risk:** the naive patch regressed widely, so the rule interacts with the
  window-ring clipping and the bar box clamp. Design should state the rule as
  a geometric invariant before choosing code.
- **Assumption:** all three counterexamples share one mechanism. Checked
  against seeds 2, 1 and 20260101; other overlap shapes may appear once the
  generator reaches more cases.

## Verification / closure intent

- `chrome-fills-do-not-overlap` passes at 10 seeds × 1000 trials (20260101,
  20260102 and 1–7 and 99, or a fixed set the design names), with every reach
  guard satisfied at each seed.
- Pure tests state each counterexample shape and the decided behaviour.
- `*property-seed*` is 20260101. Gate green (unit, lint 0), perturb 19/19.

## Summary

Decide and implement how nested, dropped tab bars and the windows under them
give way. Make the chrome-overlap property's reach independent of the seed,
then put the original seed back.

## Follow-Ups

- If design chooses to rule out the shape, the floor it sets may need a
  backlog item for rules other than `tabbed` that reserve chrome.
