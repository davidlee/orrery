# Notes SL-014: Tree shaping commands: move and swap the selection, cycle siblings, rotate, mirror and equalise containers

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · design locked (run rev 57) · next /plan

### Produced
- `design.md` (eight sections), design run locked at revision 57 (user: sections reviewed, RV-060 conducted, design accepted).
- DEC-158, DEC-160..DEC-163, DEC-165, DEC-166, DEC-168, DEC-174..DEC-177. Superseded: DEC-167 by DEC-174, DEC-164 by DEC-175, DEC-159 by DEC-176.
- RV-060: F-1..F-20 answered. Round 3 (two pi judgement sessions) verified the F-13..F-20 repairs and found one regression in the F-17 repair (single history in `sibling-step`), fixed and re-verified.
- RV-060 round 4 (external adversarial pass, concluded): F-21..F-25 raised, F-12 contested; all answered. A pi pass verified the repairs and found four gaps (shape-mode guard on step 0, `holder-edit-p`, shaping command test, scope test list), fixed.

### Learned
- A mode's keys are looked up in the mode keymap only (`seat-active-keymap`); a non-eating mode passes unbound keys to the client, not the root keymap (DEC-168).
- The plan is evaluated with the primary seat's history (`plan-inputs`); per-seat choices must not read plan entries (RV-060 F-7).
- A wrap's return press is an ordinary entering move; nothing structural tells a wrapper root from a built one (RV-060 F-1, F-2; DEC-174).
- Two seat histories, not interchangeable: `seat-stored-history` is the identity tag a selection applies under (compare with `eq`, DEC-083); `seat-focus-history` is a fresh window list for choosing windows (RV-060 F-17, round 3).
- A wrap creates the ancestor the next climb uses, so successive no-place moves compound (RV-060 F-14; DEC-175 limits the wrap to axis roots).
- Cell trees need not be normalised (`make-cell`, `edit-tree` stamp only); a claim that holds only for a normalised tree must say so (RV-060 F-12, F-25).
- The control socket calls any nullary command without a keymap, so "no key reaches it" never excludes a state (RV-060 F-12).
- The perturbation run shows tests do not depend on defaults; it cannot show a shipped key calls the right command (RV-060 F-24).

### Open
- `/plan`: phases authored from design § Verification and § Code impact. The audit owes a VA check of the shipped keymaps (design § Verification, t/commands.lisp note). The RV-060 ledger shows F-12 and F-21..F-25 answered and awaiting raiser verification; the pass is concluded.
- At close: chore for missing `split-mode` / `group-mode` perturbation rows; IDE-010 gains the wrapper-root case; backlog items for an arrow-block keymap helper (RV-060 F-20 item 5) and for focus commands called through the control socket during a pending switch (RV-060 F-12).

### Further review passes (written after round 4)
A further pass would probe: (1) the DEC-175 wrap rows, traced by reading, not executed; the one-test-per-row in `t/direction.lisp` settles them in the first phase; (2) the pending-switch step of sibling focus, which no review executed; the control-socket command test covers it. The external pass concluded RV-060 after verifying the earlier repairs, and every round-4 repair was checked by a pi reviewer and the gaps it found fixed. No further design-review pass is needed before locking; the user may still ask for one.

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
