# SL-004 review refactor: test independence, real-WM properties, fixtures, model shape, tree-edit naming

## Context

RV-022, the post-audit design-quality review of SL-004 (directional moves and
focus), raised 15 findings (F-1..F-15). All were verified against 591c9de0 and
dispositioned `follow-up` into CHR-012. The user sequenced the work after
SL-005. SL-005 and SL-006 are now done. A spot check on 2026-12-05 found every
finding still live; line numbers have drifted. Read each finding with
`doctrine review show RV-022 -f F-n`.

The slice also takes three riders that touch the same code:

- IMP-036: no test may depend on the default config (user rule, 2026-12-04).
  The IMP-036 commit fixed `t/bindings.lisp`; the remaining known reads are
  `t/cell.lisp:24-25`, `t/commands.lisp:190,316` and `t/shutdown.lisp:60`.
- CHR-006: one definition of the most recently focused child
  (`entry-anchor`'s `:after-recent` branch repeats `active-child`).
- CHR-010: one helper for "neighbour of a child along `axis-step`"
  (`step-toward`, `trade-edge`, `swap-position`).

RV-029 (2026-12-05) reviewed the code added since RV-022's baseline
(591c9de0..bca197df: SL-005, SL-006, IMP-039) on the same dimensions. Its
F-1..F-11 fold into the themes below (fix-now); F-12 went to CHR-014. Read
each with `doctrine review show RV-029 -f F-n`.

## Scope & Objectives

Behaviour-preserving refactor, grouped by RV-022 theme:

1. **Test independence** (F-1 + IMP-036 sweep). Each test binds the keymap,
   rule list or parameter it relies on. A sweep of `t/` for reads of shipped
   `defparameter` values and keymaps. Adds RV-029 F-1 (`*minimum-share*`
   tests), F-2 (tests relying on run-suite's global zero style;
   `with-saved-values` into the unit fixtures) and F-3 (delete the
   self-checking copy of the shipped root keymap; fix the false comment).
2. **Test fixtures** (F-6, F-7, F-15). One handler-answer helper; shared
   fixtures in `t/fixtures.lisp`, not reached across files by load order; use
   `*sides*`; drop handler-name and table-size assertions and duplicated
   `resolve-position` cases. Adds RV-029 F-4 (helpers reached across files
   by load order), F-5 (parallel helpers: cancel keys, switcher, tab-bar
   styles, rule lists, request tables, the Super bit) and F-6 (assertions on
   internal shape).
3. **Properties drive the real WM** (F-2, F-8, F-9). Replace
   `step-run` / `run-state` in `t/properties.lisp` with the real WM via
   `make-test-wm`; delete `unfocused-hint-is-ignored`; remove the
   `ignore-errors` around `evaluate`.
4. **Model module shape** (F-3, F-4). Move `plan-neighbour` and its geometry
   out of `src/model/direction.lisp`, next to `plan.lisp`; one home for the
   side/axis vocabulary; distinct names for `side-order` and `side-ordered`.
5. **Tree-edit naming and decomposition** (F-5, F-10, F-14 + CHR-006,
   CHR-010). One meaning each for `position`, `anchor`, `members`, `entry`;
   split `tree-insert` and `climb-beside`; a helper for re-entry at weight 1;
   rename `move-window`.
6. **Surface and layering tidy** (F-11, F-12, F-13). `cell-hint` into the test
   hooks; one layer owns the hint's shape; one `focused-window` reader in
   `src/commands/commands.lisp`. Adds RV-029 F-7 (chrome exports used only
   by tests), F-8 (one owner for the chrome item key's shape), F-9 (facade
   exports `rule-traits-reserve`), F-10 (`enter-keymap` / `leave-keymap` into
   commands.lisp) and F-11 (`switch-window` names its keymap once).

Order: theme 3 follows theme 2, so the property tests use the shared fixtures.
Phases run serially; they share files.

## Non-Goals

- No behaviour change. A new user-visible behaviour, or a fix to one, is out of
  scope.
- No changes to rules' geometry, chrome, keymaps or the river protocol layer
  beyond renames that reach them.
- Other open test-harness items (IMP-013/014/015/016, IMP-022) unless a phase
  touches the same lines and the fix is trivial.

## Summary

### Affected surface

- `src/model/direction.lisp`, `src/model/tree.lisp`, `src/model/plan.lisp`,
  `src/model/rule.lisp` (themes 4, 5); new `src/model/side.lisp` (DEC-066) and
  `src/model/neighbour.lisp` (DEC-068); `orrery.asd` (new files and the
  `t/fixtures/` module, DEC-072)
- `src/wm/cell.lisp`, `src/wm/wm.lisp`, `src/packages.lisp` (theme 6, renames)
- `src/model/chrome.lisp`, `src/wm/chrome.lisp`, `src/wm/mode.lisp`
  (theme 6, RV-029)
- `src/commands/commands.lisp` (themes 5, 6)
- `t/properties.lisp`, `t/fixtures.lisp`, `t/direction.lisp`, `t/tree.lisp`,
  `t/cell.lisp`, `t/commands.lisp`, `t/shutdown.lisp`, `t/seat.lisp`,
  `t/headless.lisp` and other `t/` files the sweep finds (themes 1-3)

### Risks and assumptions

- **Theme 3 may find real divergence.** F-2 says `step-run` diverges from the
  real adopt/hint/remove code. Pointing the properties at the real WM may expose
  a WM bug or a wrong property. Either is a behaviour question: halt and ask
  the user; do not "fix" either side inside this slice.
- **Naming is a design decision.** F-5's names, the side-vocabulary names and
  `move-window`'s new name are settled in `/design` with the user, not chosen
  by a worker.
- Assumption: the existing suites are the behaviour-preservation gate. Tests
  change only where a finding targets them or a rename reaches them.
- POL-001: zero compiler warnings after every phase.

### Settled in design (2026-12-05)

- OQ-1 (properties via the real WM): DEC-031, made concrete by DEC-071 and
  refined by DEC-075: no src change; the runner calls the existing WM test
  hooks in reap's order.
- OQ-2 (side vocabulary home): DEC-066, `src/model/side.lisp`; `*sides*` is a
  test fixture (DEC-076).
- Names: DEC-063 (tree / container position), DEC-065 (`*entry-policy*`,
  `*new-window-policy*`; CHR-006 via `recent-child`), DEC-068
  (`src/model/neighbour.lisp`), DEC-070 (hint value type), DEC-072 (test
  fixtures module), DEC-078 (`group-children`'s `anchor-child`,
  `member-children`). `move-window` becomes `reorder-window`.
- CHR-010 closes without a helper: the shared step is already `neighbour`.
- RV-029 F-7/F-8: chrome wrappers dropped; the model owns the chrome key's
  constructors and readers.
- Config names change (`*entry-position*`, `*new-window-position*`): a
  surface rename, not a behaviour change.

### Verification and closure

- Every RV-022 finding, RV-029 F-1..F-11, and each rider's ask is addressed or explicitly waived
  by the user; the audit maps each to its change.
- Full suite green, unchanged in behaviour; zero warnings.
- A grep for reads of shipped defaults in `t/` finds none outside tests that
  bind them.
- CHR-012, IMP-036, CHR-006, CHR-010 resolved at close.

## Follow-Ups
