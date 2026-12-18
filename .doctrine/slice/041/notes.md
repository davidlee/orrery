# Notes SL-041: Directional focus over inactive tabs and minimised windows, restoring on release

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Review passes (design run rev 53)

Passes so far: a hostile read of sec-1..3 before the run reached review (not on
RV-248; its five findings were applied in draft), and RV-248 F-1..F-3 over
sec-1, 4, 7, answered fix-now at rev 52-53 and awaiting the raiser's verify.

A further pass would probe:

- sec-4's Unresolved step (added for F-1/F-3): every exit path from it
  (release, Escape, click, context switch, display change, a reach key), and
  that `end-gesture`, `leave-mode` and the departure rules behave with a step
  that has no candidate; that no reader assumes a pending gesture has one.
- sec-5's `plan-inputs` change: the forest as a sixth value and a positional
  argument of `evaluate-cell` / `replan`; every caller of both, and whether
  `:preview nil` leaves any reader of the previewed history (zoom, float
  stacking) inconsistent with the plan a step measures on.
- sec-2/3 against code: `bar-item-rects` vs `bar-press-regions` coordinates,
  and `step-towards` extraction leaving `plan-neighbour`'s tests unchanged.
- the cost F-2 states (`owned-windows` per `seat-history` read while a
  container stop is pending): whether any per-frame path reads it repeatedly.

None of these touches a settled decision; each is a correctness read of the
draft against the code, which a fresh-context reviewer does better than the
author.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · reviewing (design run rev 49)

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
- design.md sec-1..8 drafted and materialised (rev 45); 12 design-target selectors
- ISS-055 — Super+arrow and a press resolve a folded strip to different windows (found in sec-2 review)
- commits 1f555856..a5341e27 (doctrine only; no code)

### Learned
- mem.fact.focus.switcher-preview-is-history-raise — preview is a history raise; tabs have no rect of their own
- design apply refuses declaring and disposing a new inq- in one submission ("unknown node"); split them

### Open
- review stage: no section reviewed yet; first hostile review of sec-1..3 (pre-run, other session) applied — findings 1-5 adopted; two-step reach out of a container tab collapsed at user's ruling
- sec-4 departs from DEC-361: `seat-switch` kept as switch-only reader beside new `seat-pending` (tests unchanged); amend DEC-361 at reconcile
- sec-4 assumption: containers inside floats carry ids (stamp-ids covers cell tree only, cell.lisp:85,127); check in first phase
- DEC-370 held fallback: tab rect along the strip's axis, frame across it — build only if leaving a tab feels odd
- correction given to user: a reach step costs one fresh-plan, same as Super+arrow (not an extra evaluation)
- inq-1's note still says DEC-356..363 (cosmetic)
- reconcile targets: sec-8 table (DEC-011/030/346/263/284/360/361/367, SPEC-006, REQ-067, DEC-250 status, IMP-166, ISS-055)
