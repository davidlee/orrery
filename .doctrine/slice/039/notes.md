# Notes SL-039: Rule defaults and the default context rule

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-18, exploring)

Evidence (read-site survey of `src/`):

- Literal fallbacks for tabled keys: `master-ratio` (`:ratio 1/2`),
  `run-width`/`run-margin`/`run-duration`/`run-easing`
  (`src/model/builtin-rules.lisp`), and `(getf params :left-max 0)` at
  `builtin-rules.lisp` (3 sites) and `direction.lisp:186`.
- Raw `rule-params` callers: `plan.lisp` (reserve, rule-call-params, bar
  params), `resize.lisp`, `direction.lisp`, `animation.lisp`, `wm.lisp:865`
  (motion-param validation), `queries.lisp:123` (layout query output),
  `tree.lisp:995` (`tree-set-param` write base).
- Style-derived composition already exists: `rule-call-params` =
  `(params-over stored (style-params style))`, `plan.lisp:498`.
- `*rules*` first entry: `make-cell` (`wm/cell.lisp:81`), `resolve-rule`
  `(nil nil)` (`wm/restore.lisp:45`). `cycle-rule` also reads `*rules*`, as
  the cycle — unchanged.
- Rule traits are stored on the rule symbol's plist (`rule.lisp:126`).

Open questions: design run `inq-1`..`inq-5` (`doctrine design tree SL-039`).

Risks: a decision site left on raw params (the slice's main risk); query output
(`queries.lisp:123`) — should it report stored or effective params?

Inference, unverified: accordion's `:open-min` reads two different literal
fallbacks (0 at `builtin-rules.lisp:384`, 1 at :394/:428). Out of scope
(style-derived), noted for a backlog item.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open
