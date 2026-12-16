# DEC-221: SL-020 column width and camera margin are params of the run-h root, not style values

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-16 (SL-034 reconcile, RV-207 F-1): `:width` is now the width of the columns that have none of their own (DEC-306). The root's entry also holds `:widths`, its list of preset widths. When that is absent, `cycle-column-width` uses `*column-width-presets*` (DEC-310), which is a shipped default and has a perturbation row.
