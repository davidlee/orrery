# Notes SL-019: Centred master-stack: left/right/centre columns by :left-max, with rule-owned params

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review

Further review pass (written 2026-12-07, after RV-081 and its pi verification):
none needed before planning. RV-081 found test-oracle and rounding defects,
not mechanism defects; all three are repaired and verified, and two pi
verify threads (seam check, stale-text sweep) cleared the repairs. What a
further pass would probe, deferred to plan review: whether the property
generators actually reach centred layouts and hops at a useful rate (the
design makes zero a failure but sets no rate), and the per-column floor
oracle in t/properties.lisp once written. Codex was out of quota; no Codex
final verify ran.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open
