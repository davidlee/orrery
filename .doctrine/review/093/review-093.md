# Review RV-093 — reconciliation of SL-020

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Mode: conformance (self-audit; raiser `auditor`, responder `author`).
Surface: `main` at the landed commits 5327273f (PHASE-01), 46a8706e
(PHASE-02), f3d18425 (PHASE-03), after SL-019's merge (4efb24cd) and
close. Not dispatched; no candidate branch.

Lines of attack:

1. Every exit criterion met, including the owed river checks
   (PHASE-01/EX-8, PHASE-03/EX-6, VH-1 each).
2. The design's claims hold of the code as landed: root-only reach
   (§ Where a rule reaches a container), params read (§ Params),
   § Code impact as the true list.
3. `slice conformance`: undeclared and undelivered paths reconciled
   through the selector registry.
4. Deferred items (ISS-025, ISS-026, RV-091) carried to a terminal
   state.
5. Governance the design defers to reconcile (§ For reconcile) mapped
   to REVs.
6. Gates: `just gate` on main (9412/9412, lint 0), perturb and
   integration as recorded in notes.md at landing.


## Reconciliation Brief

### Per-slice (direct edit)

- design.md § Where a rule reaches a container (F-2): add a row for
  `tree-move`'s root wrap (`wrap-root`, model): "not wrapped: a move across
  the strip with no place does nothing (DEC-222, amended)". Replace "Code
  that calls the model directly can still build a nested `run-h`; none
  ships." with: no shipped command nests it; the model reads the trait in
  `wrap-root` only. Mirror in § Code impact: `src/model/direction.lisp` —
  `wrap-root` refuses a root-only root; `t/direction.lisp` — the wrap row.
- design.md § Params (F-3): "from the root's `container-params`" →
  "from the root's `rule-params` (DEC-206, SL-019)".
- design.md § Code impact (F-4): add `t/fixtures/wm.lisp` (`outline-wm`)
  and `t/chrome-applier.lisp` to the callers row (C-63); add `cell-camera`
  exported from `orrery.wm` to the packages row (C-40); add
  `rule-traits-root-only-p` and `run-move-edge` to `orrery.model`'s
  exports; add `t/fixtures/plans.lisp` (`camera-at`, the strip fixtures)
  and `t/direction.lisp` (strip moves); drop `t/drag-session.lisp` from the
  callers row (its callers go through `drag-live-under`).
- design.md § The camera (F-9): after the follow formula, add the clamp
  `camera'' = clamp(camera', ⌊x0 − vx⌋, max(lo, ⌈x0 + n·w − (vx+vw)⌉))`
  (`camera-within` over `run-extent`): the strip's ends sit flush with the
  padded edge, the margin applies only between columns, a strip that fits
  stays at 0. § The camera module: `camera-within`, `viewport-edges`;
  § The step: show-camera clamps in both branches; § Code impact:
  `run-column-width`, `run-extent`, `camera-within` exported. § Verification:
  the property's fourth clause (camera within the strip's ends; clause 2
  holds from a camera in bounds); the fixtures `*strip*` (five columns)
  and `strip-wm` (six); `camera-slide` in t/fixtures/plans.lisp.
- Selector registry (F-5), the load-bearing fix for conformance:
  `doctrine slice selector add 20 t/chrome-applier.lisp t/direction.lisp
  t/fixtures/plans.lisp t/fixtures/wm.lisp t/layers.lisp` as
  `design-target`; `doctrine slice selector rm 20 t/drag-session.lisp`.
  F-4's § Code impact edit is its prose mirror. (`src/model/direction.lisp`
  stays `scope-relevant`: the audit fix 6b8cc745 is outside the phase
  delta registry.)

### Governance/spec (REV)

From design § For reconcile (F-6):

- ADR-004 §2: the `run` row → root only, one fixed width (`:width`), a
  cell-owned camera. ADR-004 §6/§7: evaluation is followed by the camera
  step (`show-camera`, before `show-floating`).
- CPT-003 (rules): name `run-h` and the `root-only-p` trait.
- SPEC-002 rule table: add `run-h` (traits `:axis :horizontal`,
  `:root-only-p t`, `:move-edge run-move-edge`; params `:width`,
  `:margin`).
- DEC-018: "Offscreen" wording → a scrolling reading (an off-screen
  neighbour on a strip is reached; the camera follows).
- DEC-192: the pointer "left to scrolling (REQ-013)" → SL-020 delivered
  criteria 1–2; criterion 3 (presets, per-column widths) still open.
- REQ-013: record criteria 1 and 2 verified by SL-020 (t/neighbour.lisp,
  t/cell.lisp, river check); status stays open for criterion 3.

DEC-222 was amended directly (knowledge record, user ruling) during the
audit; no REV needed.
