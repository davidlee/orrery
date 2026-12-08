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


## Synthesis

**Closure story.** SL-020 landed run-h, its root-only guard and a
focus-following camera in three phases, each gated green. The audit held the
landed code to the locked design and ran the owed river check with the user.
That check earned its place: it found two defects the unit suite and the
camera property had passed.

- F-2 (ISS-025): a vertical move at a strip's edge wrapped the root under a
  new root, a shipped path the design said did not exist. Once wrapped, the
  strip stopped scrolling for good. Fixed in `wrap-root` (6b8cc745); DEC-222
  amended so the model reads the trait there.
- F-9: the follow rule landed an end column the margin inside the
  viewport's edge, so the strip scrolled past its ends and a fitting strip
  hopped on every focus change, against the design's own "columns that fit
  never scroll". Fixed by clamping to the strip's extent (1d1825ad); DEC-218
  amended; the property gained the clause that would have caught it.

With both fixes hot-loaded the user's river check passed (F-1). The rest is
paperwork the brief routes: stale design prose (F-3, F-4), the selector
registry (F-5), and the governance the design deferred by name (F-6).

**Standing risks.**
- The fixes are on `default@-`, not yet promoted: main and stable lag, and the
  user's session holds them only as hot-loads until a restart after promote.
- ISS-026 (F-7): absurd negative padding can push a translated tile outside
  river's 32-bit range.
- ASM-004: single output; a second output beside the strip would show
  off-strip windows (IMP-102).
- Integration has not been rerun since landing (`just promote` runs it).
- A tree that already holds a nested run-h (from before the fix) keeps it:
  `normalise` never collapses the root, and no command repairs it.

**Tradeoffs accepted.**
- F-8: a hidden recent tile is unreachable from one history; the rule and its
  hand-built test stay as cheap defence.
- The strip's ends now sit flush; the landing margin applies only between
  columns (user ruling, F-9).
- PHASE-01/VH-1 ("no camera yet") was satisfied by PHASE-03/VH-1's superset
  check, since landed code has a camera.
- Width stays a per-root param with no global default (DEC-221); the user's
  config carries a `strip` command for ⅓ width.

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

## Reconciliation Outcome

### Direct edits applied
- design.md § Where a rule reaches a container, § Code impact: `wrap-root`
  row and prose; `src/model/direction.lisp` row (F-2).
- design.md § Params: `container-params` → `rule-params` (F-3).
- design.md § Code impact: callers, exports, fixtures rows; `t/drag-session.lisp`
  dropped (F-4). Variance from the brief: `run-column-width` is not exported
  (only `run-extent`, `camera-within`); `strip-wm` lives in `t/cell.lisp`.
- design.md § Decisions, § The camera, § The step, § Code impact,
  § Verification: the strip clamp (`camera-within`, `viewport-edges`,
  `run-extent`), property clause 4, strip fixtures (F-9).
- Selector registry: five `design-target` selectors added,
  `t/drag-session.lisp` removed; `doctrine slice conformance 20` reads
  0 undeclared, 0 undelivered, 26 conformant (F-5).

### REVs completed
- REV-025 (`reconcile-sl-020`): done — ADR-004 §2/§6/§7, SPEC-002 rule
  table/traits/`run-move-edge`, REQ-013 → in-progress with a note on
  criteria 1–2 (F-6). Rationale in revision-025.md.
- Outside the REV: dated notes on CPT-003, DEC-018, DEC-192; and DEC-219,
  whose "not clamped" clause contradicted amended DEC-218 — not in the brief,
  raised at reconcile, user agreed.

### Withdrawn / tolerated
- F-1 (river check passed), F-7 (ISS-026, open), F-8 (tolerated): no writes.

Reconcile pass complete — handoff to /close.
