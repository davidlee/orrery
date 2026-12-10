# Per-context opt-in for ordinary window title bars

## Context

SL-024 ships ordinary titles for eligible visible tiled windows, the global
default-off `:title-bars` style option, a shared ordered bar list and stable
child-bar keys. That covers built-in and user rules through evaluation. The
same title policy rebuilds an eligible title under maximisation and omits
bars under fullscreen. DEC-230 through DEC-237 settle the model that IMP-116
originally considered in alternatives A and B. IMP-116 still asks for a
context to choose whether its ordinary windows show titles.

## Scope

- Make the ordinary-title setting configurable per context. A context can
  choose on or off independently of the global setting or inherit the current
  global default. Global `set-style` remains the default for contexts with
  no override.
- Resolve the effective value at the layout-input boundary (DEC-237). A
  window that belongs to two contexts should get the policy of the cell being
  evaluated. Fresh geometry queries and the published plan use the same
  effective value. Chrome continues to read the plan.
- Reuse the title request and bar identity from SL-024 across built-ins and
  user-defined rules. Preserve explicit rule bar requests, the shared tab
  title for a direct active pane, ordinary title eligibility for nested tiled
  leaves, and the existing maximised and fullscreen behavior.

This slice covers the global default and the context value for ordinary
titles. General style inheritance, cell and container overrides, new bar
content or controls, and minimised-window behavior have their own scope.
SL-024 delivered accordion strip activation. IMP-135 tracks directional focus
to a folded container strip.

## Design questions

- Which public configuration entry point should own the context override, and
  how should a user clear it while the WM is running?
- Should an override follow the live config, the saved context, or both?
  Determine the precedence and backward compatibility before adding data to
  restart snapshots. Inspect existing per-context settings as precedent.
- Establish which cell is being evaluated at every relevant plan-input site.
  A single-context prototype can exercise the visuals through `set-style`,
  while independent context policy needs the cell passed to evaluation.

## Affected surface

- `src/wm/context.lisp`, `src/wm/wm.lisp` and the public config/command
  surface for storing and applying overrides.
- `src/model/style.lisp` and `src/model/plan.lisp` as the existing contract
  to reuse. Restart and restore surfaces enter the design if the override
  is persisted.
- Unit and headless context tests, the existing title fixtures, and restore
  tests if the saved shape changes.

## Verification

Use one global default in both directions and at least two contexts whose
settings differ. Switch contexts while holding the same tiled window in both,
clear the override, and verify the title or bare placement follows the context.
Cover a regular split, an eligible user rule, a direct tab, a nested tiled
leaf and fullscreen. Verify camera and bar geometry in a scrolling layout.
Pin existing restart behavior and exercise older snapshots if persistence
changes. Run the gate, headless integration and default perturbation.
