# DEC-221: SL-020 column width and camera margin are params of the run-h root, not style values

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-16 (SL-034 reconcile, RV-207 F-1): `:width` is now the width of the columns that have none of their own (DEC-306). The root's entry also holds `:widths`, its list of preset widths. When that is absent, `cycle-column-width` uses `*column-width-presets*` (DEC-310), which is a shipped default and has a perturbation row.

Amended 2026-12-21 (user, IMP-163, chose "Style values"): the camera's `:centre` and `:centre-fitting` also have style defaults, `:strip-centre` and `:strip-centre-fitting`, which `run-h` derives through `run-params` (as tab bars and the accordion derive theirs); a root's own params still win key by key. The user asked for usable config options, and a param set only on one root reached no new strip. The perturbation cost that kept knobs off the style is gone: the run perturbs every default in one pass (ISS-027). `:width`, `:margin`, `:duration` and `:easing` stay root-only. The new values are global; they are not among the keys a context may override (`+context-style-keys+`).



## Amended 2026-12-22 (SL-046 reconcile, RV-279 F-6; user reply "yes")

The strip's root also holds `:column-rule`, the rule of the columns made in it (DEC-410). Its default is the variable `*column-rule*`, not a style value, because tree edits see no style.



## Amended 2026-12-28 (SL-039 reconcile, RV-316 F-8; user reply "yes")

`:width`, `:margin` and `:column-rule` are still params of the root. Their defaults are in `*rule-defaults*`, which config changes with `(setf rule-default)`, and each has a perturbation row (DEC-502). `*column-rule*` is gone (DEC-503).
