# Notes SL-014: Tree shaping commands: move and swap the selection, cycle siblings, rotate, mirror and equalise containers

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · plan committed, six phases materialised, slice ready · next /phase-plan PHASE-01

### Produced
- `design.md`, design run locked at revision 57 (RV-060 conducted). DEC-158, DEC-160..DEC-163, DEC-165, DEC-166, DEC-168, DEC-174..DEC-177.
- `plan.toml` / `plan.md`: PHASE-01..PHASE-06. `commitment-ledger.toml`: C-01..C-223, 29 proofs, one variance (C-163: shape-mode not a facade export, user decision 2026-12-07).
- RV-062 (plan, commitments) F-1..F-7 and RV-063 (plan, sequencing) F-1..F-8 answered; RV-063 F-4 (split PHASE-02) tolerated.

### Learned
- A mode's keys are looked up in the mode keymap only (`seat-active-keymap`) (DEC-168).
- The plan is evaluated with the primary seat's history (`plan-inputs`); per-seat choices must not read plan entries (RV-060 F-7).
- `seat-stored-history` is the identity tag a selection applies under; `seat-focus-history` is a fresh window list (RV-060 F-17).
- Cell trees need not be normalised; the cell stamps every edit, so a selection made against an edit's result must be re-stamped (`selection-in-tree`) against the stored tree (RV-063 F-1).
- The control socket calls any nullary command without a keymap (RV-060 F-12).
- The perturbation run cannot show a shipped key calls the right command (RV-060 F-24); PHASE-06/VA-1 and /audit do.
- VT keywords already present in a test file make the gate vacuous; prescribe a new name (RV-063 F-3, F-5).

### Open
- Next: `/phase-plan` PHASE-01 (wrap table executed row by row; a row disagreeing with its trace → /consult).
- RV-060 F-12, F-21..F-25; RV-062; RV-063 await raiser verification.
- /audit re-runs PHASE-06/VA-1 (shipped keymaps vs design § Commands and keys).
- /reconcile: one revision for REQ-014's seven criteria and SPEC-002.
- /close: IMP-079 done; IMP-076 narrowed; chore for split-mode / group-mode perturbation rows; IDE-010 wrapper-root case; backlog items for an arrow-block keymap helper and for focus commands through the control socket during a pending switch.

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
