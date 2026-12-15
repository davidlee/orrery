# Notes SL-034: Scrolling column widths: per-column width, width presets, and run-axis resize

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · plan, after the relock

### Produced
- SL-034 — locked design, code-impact map and planning entry in `9a83021d`.
- RV-183 — verification of the eight design findings.
- RV-187, DEC-313 — review of the amendments, and the group-width decision.
- RSK-014 — residual canvas-range risk with capped columns.

### Learned
- DEC-306–312 — width ownership, edit routing, config and overflow policy for
  the implementation plan.

### Open
- RSK-014 — verify aggregate overflow containment during implementation.

The harvest notes and Quotient run notes remain in the working copy. The
planning research baseline and managed design run are local Doctrine state.

## Further design review

No additional design pass is needed before planning. RV-183 covers all eight
findings, including the restore and selection test targets and the preset
edit result contract. Implementation verification should exercise the
full-lineage drag and group retention against real trees, the preset refusal
through the core command path, and a nested format-5 restore.

## Design amended and relocked (2026-12-16)

The user approved closing the gaps listed below: widths in change events and in
the `tree` query, a perturbation row, and DEC-313 (a group takes the width of
the column it replaces, refining DEC-307). RV-187 is the pi pass over the
amendments. Both its findings were repaired and verified.

## Planning stopped: gaps in the locked design (2026-12-16)

Found while checking the design's premises against the tree, before any phase
was written. All from reading the code; nothing was run.

1. **A width edit emits no `layout_changed`.** `container-changed-p`
   (`src/model/events.lisp:211`, SL-033 PHASE-04) compares children by weight
   and item only. A width edit publishes a snapshot, since trees compare with
   EQ, but `change-events` finds no changed container. The design's code-impact
   table names neither `src/model/events.lisp` nor `t/events.lisp`, nor the
   helper in `t/fixtures/events.lisp:158` that rebuilds children slot by slot
   and would drop a width.
2. **`*column-width-presets*` needs a perturbation row.** STD-001: a new shipped
   default adds a row to `scripts/perturb-defaults.lisp` in the same change.
   The scope's "no perturbation rows" cites DEC-221, which covers root params,
   not a special. All rows share one run (ISS-027).
3. **Splitting a sized column loses its width.** Follows from DEC-307 as
   written: a new group child has nil width, so a column at 2/3 goes to the
   root default when split. Closing the new window collapses the group, the
   outer nil wins, and the 2/3 is gone. Needs the user's ruling.

Smaller, for the same pass: the `tree` query (`src/commands/queries.lisp`)
prints weights and would not show widths.
