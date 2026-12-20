# CHR-048: A plan's inputs travel as seven positional values: give them one record

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

RV-267 F-6. Found by the review of CHR-047.

## Sketch (agreed 2026-12-21)

One read-only record in the model, beside `plan`:

- `plan-inputs`: tree, floating, area, history, style, camera, stacking, zoom.
- `zoom-inputs` moves from `src/wm/cell.lisp` to the model and gains `owns-p`,
  which replaces the separate `owned` value.

`evaluate-shown`, `shown-plan`, `plan-current-p`, `hint-box`, `evaluate-cell` and
`replan` take the record. `plan-inputs` and `shown-plan-inputs` keep their names
and their split: the second is the first with the zoom. `evaluate`, the rule step,
keeps its four arguments. A refactor: no behaviour changes, and no assertion does.

## Outcome (2026-12-21)

Built as sketched. Beyond the sketch:

- `plan-setting-current-p` (floating list, area, style) is the part of
  `plan-current-p` a resize drag's premise needs; `drag-live-p` calls it.
- `plan-inputs-with` copies a record with some slots replaced, as `plan-with` does.
- Test fixtures: `cell-inputs` (a cell's inputs, with defaults) and
  `recorded-inputs` (the inputs a rule plan records).
- Two assertions went as redundant: `shown-plan` with an explicit nil zoom, and the
  forest compared whole after its two parts.

Lint 0 warnings; unit, Luau and integration suites and the perturbation run pass.
The unit suite runs over its 5 s budget (10.1 s), as it did before (11.1 s).
