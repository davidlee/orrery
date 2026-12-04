# CHR-012: SL-004 code-review refactor (RV-022): test independence, real-WM properties, fixtures, module shape, naming

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-004 design-quality code review, RV-022 (15 findings, all
verified against 591c9de0). The user routed every theme to this one chore,
2026-12-04: sequence it **after SL-005 lands**, because every theme touches
files SL-005 owns. Read each finding with `doctrine review show RV-022 -f N`.
Line numbers are at 591c9de0 and will drift.

Themes, ordered by payoff for cost:

1. **Tests independent of default config** (F-1, S). Ten new unit tests
   depend on `*entry-position*`, `*new-window-position*` or the order of
   `*rules*`; two new headless tests press shipped keys. Do together with
   the IMP-036 sweep.
2. **Properties drive the real WM** (F-2, F-8, F-9, M). Replace
   `step-run`/`run-state` in t/properties.lisp with a `make-test-wm`; delete
   `unfocused-hint-is-ignored`; remove the `ignore-errors` around `evaluate`.
3. **Test fixtures** (F-6, F-7, F-15, S-M). One handler-answer helper; shared
   fixtures in a fixture file, not reached across files by load order; use
   `*sides*`; drop handler-name and table-size assertions and duplicated
   `resolve-position` cases.
4. **Model module shape** (F-3, F-4, S). Move `plan-neighbour` and its
   geometry out of direction.lisp, next to plan.lisp; one side-vocabulary
   file; rename `side-order` / `side-ordered`.
5. **Tree-edit naming and decomposition** (F-5, F-10, F-14, S-M). Name the
   window-anchored and child-anchored positions; give `anchor`, `members` and
   `entry` one meaning each; split `tree-insert` and `climb-beside`; a helper
   for re-entry at weight 1; rename `move-window`. Do together with CHR-006
   and CHR-010.
6. **Surface and layering tidy** (F-11, F-12, F-13, S). `cell-hint` into the
   test hooks; one owner for the hint's shape; one `focused-window` reader in
   commands.lisp.
