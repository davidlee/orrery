# Implementation Plan SL-020: Scrolling, minimal: a root-only run-h rule and a focus-following camera

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Three phases, each ending green, following the design's layering (ADR-003:
pure decisions below, thin appliers above):

```
PHASE-01  rule + guard        model rule, resize handler, commands
   │      run-h lays out past the edge, unscrolled (VH: river check)
   ▼
PHASE-02  camera in the model camera.lisp, show-camera, plan slot, property
   │      pure; nothing in the WM calls it yet
   ▼
PHASE-03  camera in the WM    plan-current-p, cell, plan-inputs, drag
          the strip scrolls with focus on river (VH hand check)
```

## Sequencing & Rationale

- **PHASE-01 first** because the camera step keys on `rule-root-only-p` and
  reads `run-margin`; both land here. The phase is self-contained: a `run-h`
  root without a camera is a valid (unscrolled) layout, so the tree is
  shippable after it. The guard lands with the rule so no commit exposes a
  nestable root-only rule through a user-facing command. Its end state is
  also the cheapest test of the design's one external assumption (river
  places windows and chrome past the output edge), so a hand check runs
  there, before any camera work, not only at the end (RV-089 F-2).
- **PHASE-02 is pure model.** The camera module, the plan slot, the copy
  helpers and `show-camera` are tested without the WM. RV-087 F-4's control
  (the camera property, with its two wrong candidates) lands here, on the
  phase that adds the step and the `gen-tree-literal :root-rule` hook, as the
  finding's placement constraint requires.
- **PHASE-03 threads one value through the WM.** It changes signatures
  (`plan-current-p`, `drag-live-p`, `evaluate-cell`, `replan`, `plan-inputs`)
  whose callers are many tests; keeping it apart from PHASE-02 keeps that
  churn out of the model phase's diff. The hand check on river closes it.

Phases are strictly serial; no parallel candidates (each needs its
predecessor's names).

## Notes

- User steer at planning (2026-12-08): simplest thing that could work; no
  perturbation rows; guard only user-facing paths. All three already hold
  in the design (DEC-221, DEC-222).
- RV-087's findings are disposed and verified; the review is concluded and
  is not reopened. F-4 is the only instrument-routed finding.
- SL-019 runs concurrently in its own jj workspace. Both slices touch
  `rule-traits` and root params; the second to land merges the slots and
  adapts the `:margin` read (DEC-221). PHASE-01 EN-2 and PHASE-02 EX-3 name
  this.
- ASM-004 (single output) bounds the hand check; IMP-102 carries the
  multi-output follow-up.
- Commitment ledger: `commitment-ledger.toml` beside this file.
- Plan review (2026-12-08): RV-088 (commitments) and RV-089 (sequencing),
  pi reviewers; 14 findings, all fix-now. The main catch: `replan`'s test
  callers, absent from the design's impact table (variance on C-63).
