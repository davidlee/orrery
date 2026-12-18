# Notes SL-041: Directional focus over inactive tabs and minimised windows, restoring on release

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · inquiring (design run rev 28)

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
- DEC-366 — a step measures on the plan evaluated without the preview (fresh read, inq-11)
- DEC-367 — reach pool: every tab one stop by its tab rect; the active tab's replaces its frame (fresh read, inq-12)
- DEC-370 — every reach step measures from its subject's pool entry; focused window when nothing pending (critical read, inq-13)
- commits 1f555856..59b3f227 (doctrine only; no code)

### Learned
- mem.fact.focus.switcher-preview-is-history-raise — preview is a history raise; tabs have no rect of their own
- design apply refuses declaring and disposing a new inq- in one submission ("unknown node"); split them

### Open
- sufficiency-accepted not yet recorded: fresh read done (DEC-366, DEC-367 added); awaiting the user
- drafting notes from the fresh read: container stop's window follows bar-focus (owned history, open windows), not bar-destination; a container with no open window is no stop; unsuppressing is primary-seat only (IMP-075); fast tap with no neighbour enters no mode
- inq-1's note still says DEC-356..363 (cosmetic)
- DEC-370 held fallback: if leaving a focused tab sideways/up from its tab rect feels odd, measure tab rect along the strip's axis, frame across it
- drafting: pending-candidate must resolve a minimised candidate through showing-cell, not focusable-cell (DEC-357/358 via DEC-361); a tab bar's active child that is a container is a stop beside its shown windows' entries
- reconcile targets: DEC-011, DEC-030, DEC-346, DEC-284, SPEC-006, IMP-166; DEC-250 still proposed
- DEC-360 — in-strip stepping assumed to fall out of geometry; tests decide
