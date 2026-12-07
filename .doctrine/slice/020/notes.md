# Notes SL-020: Scrolling, minimal: a root-only run-h rule and a focus-following camera

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

## Design triage (2026-12-07, exploring)

Source: `research/research.md` (cross-thread findings 1–8).

### Shaping decisions already made (user)

- DEC-217: root-only rule, cell-owned camera.
- New windows at the end: the context's new-window position set to `:last`
  (DEC-097's existing slot). No new code.
- Minimise perturbation rows (each row lengthens the default-perturbation
  run, POL-002).

### Constraining governance

ADR-004 §6 (rules never see the style; gaps applied per leaf), ADR-004 §7
(pure step after evaluation, precedent `show-floating`), ADR-003 (pure L1
decisions), CPT-001 (camera is cell view state), DEC-028 (edge handler
returning its own container = edge cannot move), DEC-018 (move follows the
rule's axis), POL-001/002, STD-001..003.

### Open questions (design run inquiries)

Camera: where computed, stored, compared; its inputs when focus is a float,
absent, or zoomed; its lifetime. Width and margin: params or style. Root-only
guard and what a refused `set-rule` does. Strip resize and move. Test fan-out
of `*built-in-rules*`.

### Risks

- A camera change not compared by `plan-current-p` leaves a stale plan
  "current" (drag preview).
- `*rules*` reversed under perturbation: a listed `run-h` could become the
  default root.

### Assumptions

- river positions a window past the output edge without complaint (SL-016
  float overhang relies on it).
- Translating tiles preserves directional-neighbour answers (centre
  comparison is translation-invariant).
