# Notes SL-014: Tree shaping commands: move and swap the selection, cycle siblings, rotate, mirror and equalise containers

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · design reviewing (RV-060 open) · wrmsputr

### Produced
- `design.md` (eight sections), design run in `reviewing`.
- DEC-158..DEC-166, DEC-168, DEC-174. DEC-167 superseded by DEC-174.
- RV-060: F-1..F-12 answered (two pi rounds); F-13..F-20 raised from the Opus pass, unanswered.

### Learned
- A mode's keys are looked up in the mode keymap only (`seat-active-keymap`); a non-eating mode passes unbound keys to the client, not the root keymap (DEC-168).
- The plan is evaluated with the primary seat's history (`plan-inputs`); per-seat choices must not read plan entries (RV-060 F-7).
- A wrap's return press is an ordinary entering move; nothing structural tells a wrapper root from a built one (RV-060 F-1, F-2; DEC-174).
- `swap-position` is not exported (`src/packages.lisp`); the design's § Ordering edits says it is (RV-060 F-20).

### Open
- RV-060 F-13..F-20. F-14 touches DEC-164, F-15 rewords DEC-159, F-18 reverses a stated non-goal: each needs the user.
- Section reviews, review disposition and design acceptance (run gates).
- At close: chore for missing `split-mode` / `group-mode` perturbation rows; IDE-010 gains the wrapper-root case.

## Design triage (2026-12-06, exploring)

### Constraining governance
- ADR-003: new edits are pure container/tree functions in `src/model/`; commands only gather inputs.
- ADR-004: edits return a new tree; a no-op returns the input (`eq`).
- DEC-064: only `src/model/selection.lisp` reads the selection struct.
- DEC-073: container-level commands act on the selection's container (level 0 = the window's container) and keep the selection. Movement needs a refinement (inq-1).
- DEC-125 / SL-012: shipped pointer bindings and `Super+Shift+Tab` must not be disturbed.
- REQ-014 (criteria appended, never renumbered), REQ-004 (every command bound), REQ-025.
- STD-001..003, POL-001 (zero warnings), POL-002 (perturbation run green).

### Findings from reading the code
- The tree edits are item-agnostic: `tree-move`, `tree-swap`, `tree-promote` accept a container (`tree-window` excludes only nil and `:root`).
- Moving an item never rebuilds the item: `take-step`, `enter-container` and `climb-beside` re-wrap the same item via `fresh-child` / `move-child`. So the focus-to-selected-container distance (the stored level) is unchanged by moving or swapping the selected container. The scope's "lineage lengthening" risk reduces to: keep the level, re-stamp the tree (`selection-in-tree`). Still deserves its two-presses test.
- With the root selected, `tree-move` / `tree-swap` already return the input tree (the root has no holder), so OQ-5 is a test, not code.
- `active-child` / `recent-child` (`src/model/plan.lisp`) already pick the focus-history child of a container; sibling focus into a container reuses them.

### Open questions
See the design run's inquiries (`doctrine design tree SL-014`).
