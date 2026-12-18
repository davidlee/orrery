# Implementation Plan SL-041: Directional focus over inactive tabs and minimised windows, restoring on release

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Two pure tracks, then the gesture, then the command. Nothing a user can press
changes until PHASE-04, when the switcher starts offering minimised windows
(DEC-358). Reach itself appears only in PHASE-06.

```text
PHASE-01 stops and one step          PHASE-03 the forest a plan is evaluated from
        |                                    |
PHASE-02 reach pool, reach step      PHASE-04 the switcher reaches minimised windows
        |                                    |
        |                            PHASE-05 the pending step  <-- needs PHASE-01's subject-window
        |                                    |
        +----------------+-------------------+
                         |
          PHASE-06 reach: commands, binding, river test
```

## Sequencing & Rationale

- **Refactor first, under the old tests.** PHASE-01 moves `plan-neighbour`'s
  choosing into `step-towards` over `focus-stop` values, and `bar-focus`'s
  window rule into `subject-window`, with no change of behaviour. Super+arrow's
  and the bar press's existing tests are the evidence; none may be edited.
- **The pool is pure and unused until PHASE-06.** PHASE-02 holds every geometry
  case of design sections 2 and 3, tested over literal plans, so the later
  phases need no geometry of their own.
- **The forest before any suppressed candidate.** PHASE-03 changes how a plan's
  inputs are chosen while no gesture can yet ask for an unsuppressed forest, so
  it is a pure refactor plus the preview-free path (PREVIEW nil). PHASE-04 is then the
  first phase in which a suppressed candidate exists, and it finds the preview
  already in place.
- **The switcher before the step.** DEC-358 exercises every generalised site
  (`pending-candidate` through `showing-cell`, the `active-cell` guard,
  `shown-focus`, `commit-pending`'s restore) with the gesture that already has
  a command and a suite. The step then joins sites already proven, and the
  switcher's rewritten tests land in one phase with the change that requires
  them.
- **The step without its command.** PHASE-05 tests the step by placing it in
  the gesture slot, as `enter-mode` would. That keeps the mid-gesture table and
  the unresolved rules apart from key handling, and PHASE-06 stays thin.
- **Parallelism.** PHASE-02 can run beside any of PHASE-03 to PHASE-05. The
  tracks share `src/wm/seat.lisp` (`bar-focus` in PHASE-01,
  `seat-owned-history` in PHASE-03), `src/packages.lisp`, and the test files
  `t/properties.lisp` and `t/seat.lisp`, in different functions and tests. In
  separate jj workspaces they merge by hand; one after the other is the default.
- **PHASE-04 stays one phase.** `shown-focus`, the `active-cell` guard and the
  restore in `commit-pending` change nothing until a suppressed candidate can
  resolve, so a phase of them alone could prove nothing by test. They land
  with the switcher change that gives them behaviour (RV-252 F-6, declined).
- **`plan-inputs` takes PREVIEW as a third optional argument**, not the
  design's keyword: `&optional` beside `&key` is a style warning, which fails
  lint (RV-252 F-1). Recorded as a realisation variance.

## Notes

- The design's assumption that containers inside floats carry ids was checked
  at planning: `edit-floating` stamps every entry (`stamp-child`). PHASE-05/EX-1
  records it again against the code as it then stands.
- Records amended at reconcile (design section 8's last table) are reconcile's
  work, not a phase's.
- DEC-370's fallback origin is held, not built; PHASE-06/VH-1 asks the user to
  judge it in use.
