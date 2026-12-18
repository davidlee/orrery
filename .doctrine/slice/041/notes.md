# Notes SL-041: Directional focus over inactive tabs and minimised windows, restoring on release

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · inquiring (design run rev 23) · 59b3f227

### Produced
- IMP-183 — origin backlog item; rulings on strip geometry, in-strip stepping, deferred restore
- SL-041 scoped; research at `research/research.md` (gitignored; curated, load-bearing rows ✓)
- DEC-356 — inactive tab previews active by history raise; cancel restores
- DEC-357 — minimised candidate previews shown restored; commit restores
- DEC-358 — Super+Tab switcher offers minimised windows (scope widening)
- DEC-359 — pool: per-tab rects, minimised container as one strip, one stop for a minimised window in an inactive tab
- DEC-360 — next step measured from the candidate's pool rect
- DEC-361 — one candidate reader over pending-switch / pending-step; switch-only sites generalise (amended by DEC-363, DEC-364)
- DEC-362 — reach-<direction>, *reach-keymap*, Super+Alt+arrow shipped
- DEC-363 — mid-gesture changes
- DEC-364 — a pending step holds its subject (window, or container by id) and cell
- commits 1f555856..59b3f227 (doctrine only; no code)

### Learned
- mem.fact.focus.switcher-preview-is-history-raise — preview is a history raise; tabs have no rect of their own
- design apply refuses declaring and disposing a new inq- in one submission ("unknown node"); split them

### Open
- sufficiency-accepted not yet recorded: user asked for a fresh agent to assess DEC-356..364 first
- reconcile targets: DEC-011, DEC-030, DEC-346, DEC-284, SPEC-006, IMP-166; DEC-250 still proposed
- DEC-360 — in-strip stepping assumed to fall out of geometry; tests decide
