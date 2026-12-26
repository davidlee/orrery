# Rule defaults and the default context rule

## User Impact

Config can change a rule parameter's default — for example `master-stack`'s
`:left-max` to `1` so a fresh master-stack is centred at one left column — and
choose the rule the first context and every new context start with. Explicit
stored params and saved roots still win. Tests stop pinning shipped default
values.

## Context

- Constant parameter fallbacks live at read sites (`(getf params :left-max 0)`,
  `(getf params :ratio 1/2)`, and the `run-h` width, margin, duration and easing
  readers). There is no per-rule defaults table. `IMP-055` asks for declared
  params, defaults, validation and enumeration; this slice takes only the
  defaults half.
- A new cell's root takes `(first *rules*)`, so choosing a fresh context's
  layout means reordering the cycle. This slice separates the two: `*rules*`
  stays the default cycle (`DEC-294`), and `*default-rule*` names the rule a new
  root takes. No fallback to `*rules*` is provided.
- Rule-owned params (`DEC-206`) remain the stored shape. Defaults are read-time
  values and are never written into trees.
- Related governance: `REQ-009` (master-stack), `REQ-034` (rule contract),
  `ADR-004`, `ADR-005`, `DEC-206`, `DEC-294`, `SPEC-002`, `SPEC-004`, `SPEC-005`.
- `IMP-108` (per-context default rule and keymap setups) becomes substantially
  smaller once the global default rule exists.

## Scope & Objectives

- **Rule-defaults table.** One mutable global table beside the built-in rules,
  plus facade accessors `rule-defaults` and `(setf (rule-default ...))`,
  exported through `orrery`. Shipped entries cover current constant fallbacks:
  - `master-stack`: `:ratio 1/2`, `:left-max 0`
  - `run-h`: `:width 1/2`, `:margin 32`, `:duration 180`, `:easing :cubic-out`
  - `run-h`: `:column-rule share-v`, from SL-046 (DEC-410). `*column-rule*` is
    removed, and a nil `:column-rule` is no longer special (DEC-503).
  - `accordion`: `:duration 220`, `:easing :expo-in-out`, from SL-047 (DEC-506,
    added in design, 2026-12-26).
- **Effective params.** `rule-params` answers the stored entry laid over the
  table's defaults; every layout, handler, reserve, resize, drag and motion
  decision reads through it (DEC-501). For the rule call the order is
  stored entry > style-derived params > table default. Hardcoded `getf`
  fallbacks for tabled keys are removed, making the table the single source.
  A reserve function is handed the same composition as its rule. A config rule
  derived from a built-in copies its defaults explicitly, as it does its traits.
- **Writers name the change.** `container-with-param` lays one key over the
  stored entry and replaces the exported `container-with-rule-params`; a step
  answer carries its change, not an entry. No default is ever stored (DEC-504).
  The `tree` query goes on reporting the stored entry (DEC-505).
- **Clearing a param.** `tree-clear-param` removes one key from the entry of a
  container's current rule, so its default applies again; exported through
  `orrery` (DEC-503, added in design, 2026-12-26).
- **Default context rule.** `*default-rule*`, defaulting to `master-stack`,
  beside `*rules*` and exported through `orrery`. `make-cell` seeds an empty
  root with it, covering the first context and every context created after;
  restore's unresolved-rule fallback also resolves to it. Below the root, a
  root-only default gives way to the share along its axis (DEC-507).
- **Shipped defaults unchanged.** With the default table, plans are identical
  to today. Existing stored params and saved trees are untouched; no
  restart-state format change.
- **Tests.** Delete or rewrite tests whose only assertion is a shipped default
  value (pass explicit params instead, or let the perturbation run name what
  reads a default). Update tests that bind `*rules*` to choose a new root's
  rule to bind `*default-rule*`. Add tests for:
  - table read and write through the facade;
  - stored wins over tabled default, style wins over tabled default;
  - changing a master-stack default changes the next plan; a stored value still
    overrides it;
  - defaults never leak into stored params or restart-state round-trips;
  - the first and a new context start in `*default-rule*`; an unresolved saved
    rule restores under it.
- **Perturbation.** Extend `scripts/perturb-defaults.lisp` to change every
  tabled default and `*default-rule*`, so the default-perturbation run
  (`POL-002`) mechanically names any test still reading a shipped default.
- **Docs and spec amendments.** `docs/layout.md`, `docs/architecture.md`,
  `SPEC-002` (rule params/defaults), `SPEC-004` (restore fallback) and
  `SPEC-005`; the decisions listed in the design's last section are amended.

## Out of Scope

- `IMP-055` validation (declared name/type/range), `tree-set-param` checks and
  the parameter-enumeration query.
- Per-context setups, named defaults or keymaps (`IMP-108`).
- A new master-stack centre *mode*: centred is `:left-max 1`, as shaped.
- Rule registry/cycle machinery (`IMP-105`); only the default-root source moves
  off `*rules*`.
- Style-derived params (`:bar-height`, `:bar-room`, `:strip-height`,
  `:open-min`) in the defaults table; `:widths` stays absent so explicit `nil`
  keeps meaning off.
- Seeding defaults into container params on creation or rule adoption.

## Affected Surface

- `src/model/builtin-rules.lisp`, `src/model/plan.lisp`,
  `src/model/direction.lisp`, `src/model/animation.lisp`, `src/model/drag.lisp`,
  `src/model/resize.lisp`, `src/model/restart-state.lisp`
- `src/wm/cell.lisp`, `src/wm/restore.lisp`, `src/packages.lisp`
- `t/**` (default-value tests, `*rules*` root fixtures, new behaviour tests)
- `scripts/perturb-defaults.lisp`
- `docs/layout.md`, `docs/architecture.md`, specs above

## Risks and Assumptions

- Every decision reader must go through effective params; a missed `rule-params`
  read would make a default work in layout but not in its handlers. The
  perturbation run is the check that names them.
- `*default-rule*` is trusted config, as `*rules*` is: any symbol naming a rule
  function may be used, including `run-h` and a config-defined rule.
- No fallback from `*default-rule*` to `*rules*` is wanted; the user is the only
  user and accepts the behaviour change for configs that reorder `*rules*` to
  pick a new root's rule.
- Existing tests that rely on `*rules*` first-entry may be many; they should
  state their rule explicitly rather than pin a default.

## Verification & Closure Intent

- Unit and integration suites green, including new table/default-rule tests.
- Default-perturbation run (`just perturb`, `POL-002`) green with the new
  rule-defaults perturbation.
- Zero compile warnings (`POL-001`), tests state behaviour not shape (`STD-002`).
- Docs and spec/decs reconciled.
