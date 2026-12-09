# ISS-024: chrome-fills-do-not-overlap fails at 1000 trials on some seeds; its band reach guard is seed-marginal

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found in SL-019 PHASE-06 (charter C4, 2026-12-08), workspace commit 5c9ed708.

- **Evidence.** `chrome-fills-do-not-overlap` (t/properties.lisp) run alone
  at `*property-trials*` 1000: 1 failure at seeds 20260102 and 99, none at
  20260101 and 7. Identical with `random-left-max` redefined to answer `'()`,
  so the failure does not come from SL-019's `:left-max`. A Sonnet worker saw
  one falsifying tree: a tabbed tree holding an empty
  `(master-stack (:ratio 11/20 :left-max 1))`. Not yet established whether
  the failing check is the fill-overlap oracle or a reach guard.
- **Seed-marginal guard.** Widening `random-params` shifted the random
  stream, and the guard "no trial had a window top inside a bar's outer band"
  then failed at 300 trials; it fails at most seeds and passed at 20260101 by
  luck. SL-019 moved `*property-seed*` to 20260102.
- **Next.** Reproduce at 1000 trials, name the failing check, decide whether
  it is a real overlap (defect) or a guard that needs a targeted generator.

## Seed sweep (2026-12-08, `main` at 4efb24cd)

`chrome-fills-do-not-overlap` run alone, 10 seeds × {300, 1000} trials:

| result | seeds at 300 | seeds at 1000 |
|---|---|---|
| pass | 20260102, 4, 6 | 20260102, 4, 5, 6, 99 |
| reach guard "window top inside a bar's outer band" fails | 20260101, 7, 99, 1, 3, 5 (2 also fails "bar give way") | 7, 3 |
| overlap oracle falsified (`is (null defect)`) | — | 20260101, 1, 2 |

Two separate faults, both pre-existing:

1. **Reach guard is under-generated.** It passes at 3 of 10 seeds at the
   shipped 300 trials. 20260102 was kept because it passes, not because the
   old seed gave bad data.
2. **The overlap property itself is falsified** at 1000 trials (seeds
   20260101, 1, 2). Every counterexample is nested `tabbed` with a
   `:bar-height`, e.g. seed 2: `(tabbed nil ((tabbed (:bar-height 26)) 1/352)
   (tabbed (:bar-height 3) ((share-v nil (0 4)) 1/313) …`. Real overlap or
   oracle bug: not yet established.

Probe script: run `chrome-fills-do-not-overlap` with `*property-seed*` and
`*property-trials*` rebound; print each `test-failure` reason.

## Diagnosis (2026-12-08)

The three 1000-trial counterexamples share one mechanism (`src/model/chrome.lisp`,
§ placed bars, ISS-006 give-way rule):

- An outer `tabbed` bar and an inner `tabbed` bar directly below it. The inner
  bar's reserve is tiny (3–4 px). It gives way to the outer bar, so its box is
  *dropped* to the outer bar's lower edge.
- A window inside the inner container has its top in the outer bar's band.
  `giving-way-edge` returns the *first* matching bar (the outer one) and
  computes seams from the reserve, ignoring `placed-bar-drop`. So the
  window's top ring strip starts at the outer bar's edge, exactly where the
  dropped inner bar now paints.
- Seed 2: ring `(:ring 6 :top)` at `(-809 70 1165 3)` overlaps
  `(:bar 3)` at `(-809 70 6 3)`; outer bar box `(-809 40 1165 30)`, inner
  bar box `(-809 70 1165 3)` against its reserve at y 64.
  Seeds 1 and 20260101: the same shape.

A naive patch (seam includes drop; give way to the lowest matching edge)
removes these three and introduces new overlaps at seeds 6, 7, 3, 5, 99,
20260101, 20260102. So the give-way rule for nested, dropped bars needs
designing, not a one-line fix. Slice-sized.

## Resolution

SL-021 uses the lowest placed lower edge of any enclosing bar that reaches
below the item's first painted row (DEC-224). The two fixed exemplars share
the property's fill oracle, keeping the reach guards independent of the
seed, and the seed is back at 20260101 (DEC-225). RV-103 replayed ten seeds
at 1000 trials each and found zero overlaps and zero unpainted rows.
