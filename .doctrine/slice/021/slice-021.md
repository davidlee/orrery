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

- Implement the give-way rule for nested and dropped bars decided in DEC-224:
  an item starts painting at the lowest lower edge among the placed bars that
  hold it and reach past its first painted row. It replaces the seam-band test
  in `src/model/chrome.lisp`, for windows and bars alike, with pure tests that
  state the counterexample shapes (inq-6).
- Make the property's reach guards pass at any seed with fixed exemplars fed
  through the same oracle before the random trials (DEC-225).
- Put `*property-seed*` back to 20260101 (RV-092 F-1, DEC-225).
- At reconcile, reword SL-005's design § "What is under a bar gives way"
  around placed bars, naming nested and dropped bars (inq-5). DEC-040 is
  unchanged.

## Non-Goals

- Other chrome: ring colours, tab content, the selection frame, floats.
- Changes to how tab bars look beyond where they start and what gives way.
- The perturb flake (ISS-023). The unit-suite time budget (CHR-027) is not
  addressed, but binds: the slice adds no random trials.
- A no-gap property. ASM-005 is pinned by one fixed exemplar instead.
- A floor on bar or tile size. Rule A makes the shape harmless (DEC-224).

## Affected surface

- `src/model/chrome.lisp`: `giving-way-edge` (over placed boxes, no style),
  `bar-drop`, `ring-strips`; `bar-seam` removed.
- `t/properties.lisp`: `chrome-fills-do-not-overlap` (exemplars, reach
  guards), `*property-seed*`. Generators unchanged.
- `t/chrome.lisp`: two pure tests under "Nested bars"; the give-way section
  comment reworded.
- `t/fixtures/plans.lisp`: the exemplar tree forms, named once, and
  `barred-plan`, moved from `t/chrome.lisp` so the property can build them.
- `.doctrine/slice/005/design.md` § "What is under a bar gives way", at
  reconcile.

## Risks, assumptions, open questions

- **Settled: fix the geometry.** ISS-006's user ruling (2026-12-05) asked
  for degenerate tiles to be "impossible or harmless". DEC-224 makes them
  harmless; no floor.
- **Assumption (ASM-005):** the cut DEC-224 allows above a chosen bar's own
  top leaves no row unpainted, because nested bars stack without gaps.
  Measured at 10 seeds × 1000 trials (0 gaps); pinned by a fixed exemplar.
- **Risk:** the naive patch regressed widely, so the rule interacts with the
  window-ring clipping and the bar box clamp. Design should state the rule as
  a geometric invariant before choosing code.
- **Confirmed:** all three counterexamples share one mechanism. With DEC-224
  in place, 10 seeds × 1000 trials show no overlaps (research.md).

## Verification / closure intent

- `chrome-fills-do-not-overlap` passes in the suite, its reach guards
  satisfied by the exemplars, and every existing pure chrome test is unchanged.
- At audit, a one-off re-run of `research/raw/probe-sl021-sweep.lisp` and
  `probe-sl021-holes.lisp` against the landed code (seeds 20260101, 20260102,
  1–7 and 99, 1000 trials each) shows 0 overlaps and 0 unpainted rows (inq-2).
- Pure tests state each counterexample shape and the decided behaviour.
- `*property-seed*` is 20260101. Gate green (unit, lint 0), perturb 19/19.

## Summary

Decide and implement how nested, dropped tab bars and the windows under them
give way. Make the chrome-overlap property's reach independent of the seed,
then put the original seed back.

## Follow-Ups

- None. No floor was chosen, so no follow-up for other rules is needed.
