# SL-008 plan — container selection

The design (`design.md`, locked at run rev 52) splits along its layers. Four
phases follow the layers bottom-up, so each phase builds only on what is
already green.

```
PHASE-01  Selection model (L1)          edit-lineage; selection.lisp + t/selection.lisp
    │
    ├────────────────────┐
    ▼                    ▼
PHASE-02  Seat state     PHASE-03  Outline model (L1)
          and commands             style keys, selection-key, visible-entries,
          (L2 + L5)                selection-outline, desired-chrome SELECTED,
          seat slot,               plan-tree
          select-parent/child,
          set-rule/cycle-rule
          through the selection
    │                    │
    └─────────┬──────────┘
              ▼
PHASE-04  Outline on screen (L2)        wm-desired-chrome, role by origin,
                                        raise-screen-chrome, default-style,
                                        headless river test, README, VH
```

## Why these phases

- **PHASE-01 is pure and first.** Every later phase calls the five selection
  functions. They are decisions (ADR-003), so they are proved by pure tests
  before anything stateful depends on them. `edit-lineage` comes with them
  because `edit-through-selection` is its second caller; splitting it is a
  refactor that the existing tree tests guard.
- **PHASE-02 makes the feature usable.** After it, Super+i selects a
  container and Super+w cycles its rule. Only the outline is missing. The
  phase holds the one behaviour change to existing commands (`set-rule` /
  `cycle-rule` default to the selection, `focused-target` removed), so the
  WM-level tests that prove "no selection behaves as today" land with it.
- **PHASE-03 is the outline's pure half.** It needs only PHASE-01's
  `outlined-container` (for the stale-plan test). It touches L1 and tests,
  not the seat or commands, so it can run beside PHASE-02. The only shared
  file is `src/packages.lisp`, in different package forms. `desired-chrome`
  gains its fifth argument here and every caller passes nil, so the phase
  changes no chrome.
- **PHASE-04 wires it to river.** It needs the seat's selection (PHASE-02)
  and the pure outline (PHASE-03). The headless river test is the only
  check of role, input region and stacking; the manual check covers the
  real keys, since no test reads the shipped keymap.

## Boundaries worth noting

- `container-with-rule` lands in PHASE-02, not PHASE-01: its only new caller
  is the commands' rewrite.
- `plan-tree` lands in PHASE-03, beside the stale-plan test that needs it,
  though its production caller arrives in PHASE-04.
- `default-style`'s selection keys land in PHASE-04 with the render wiring:
  before then nothing draws an outline, so a default would be dead.
- No test checks the Super+i / Super+Shift+i bindings (design § Verification);
  PHASE-04/VH-1 does.
- The seat's selection slot is `%selection`, read and written through
  `seat-selection` defuns in `seat.lisp`. `wm.lisp` loads before `seat.lisp`,
  and a struct accessor called before its `defstruct` is a lint
  style-warning (RV-037 F-1). This is a realisation variance on the
  design's `(selection nil)`; the intent, an opaque per-seat slot, holds.
- Exports follow production callers only: a name is exported when code in
  another package calls it. Tests reach internal names package-qualified,
  as existing tests do.

## Gates

Every phase ends with `just test`, `just lint` (zero warnings, layer check)
and `just integration` green. PHASE-04 adds `just style-independence`,
because it changes `default-style`.

## Commitment ledger

`commitment-ledger.toml` quotes each design commitment and names the exit
criteria that satisfy it, with proof rows for each verification criterion.
