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
