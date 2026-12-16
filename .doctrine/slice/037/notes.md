# Notes SL-037: Camera animation: ease the scrolling camera through a pure motion layer

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Drafting

The leads read from the code on 2026-12-16 are answered in the design: what
render records (sec-2, sec-4), the shift and the single tier reader (sec-3), the
drag paths (sec-5), the ticker's loop and lifecycle (sec-6).

- The model part (`strip-after`, `frame-plan`) was run against the real model
  code as a throwaway prototype; sec-2 and sec-8 quote its numbers.
- Two pi surveys fed sec-3, sec-4 and sec-8: readers of the tiers, chrome redraws
  under a shift, and existing tests at risk. By reading only; no suite was run.
- `t/fixtures/plans.lisp` defines `strip-plan`, so the new record is
  `drawn-strip`: a `strip` struct would clash with it.

The `design-accepted` act recorded before any design existed went stale when the
first section was declared. The user's acceptance is still to be asked for.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · reviewing

### Produced
- Inquiry done, the slice scope rewritten to match, design drafted and in review.
  No source changed, so no gate was run.
- minted: ISS-046 — a swap press on a partly visible column at rest can swap on
  release; IMP-169 — refresh-rate cadence; IMP-170 — motion policy in the style

### Learned
- CHR-043 — what the wake sources cost and how even they are

### Open
- DEC-327, DEC-329, DEC-330, DEC-332, DEC-334 — the first five answers, each
  with amendment notes
- DEC-337, DEC-338, DEC-339, DEC-340, DEC-341, DEC-342 — the answers that amend
  them
- ADR-002 — its list of shared state needs a revision at reconcile (DEC-341)
- SL-035, SL-036 — touch the same code; the plan settles the order
