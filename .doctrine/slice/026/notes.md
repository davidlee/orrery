# Notes SL-026: Per-context opt-in for ordinary window title bars

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

## Design exploration

IMP-116's remaining scope is a three-way ordinary-title choice for each
context. Inherit follows the current global default. On and off each take
precedence over that default. The setting is context-wide even when a window
is attached to several contexts. Keep it out of window state, occurrence
state, rule params and context blankness.

- **Lifetime.** Decide whether the override follows a live context, a
  declaration in config, or the saved context. A command that edits a context
  during init can lose the edit when restore installs its own context list
  (DEC-200, `src/session/main.lisp:92`, `src/wm/restore.lisp:162`). Saving a
  field changes the restart format (DEC-193, DEC-194). Decide how older state
  survives and, if both config and state contribute, which takes precedence.
- **Public API.** Decide how users select an existing context, set all three
  values and clear the override. The existing context commands resolve
  context, name and ordinal through the shared designator. DEC-223 and
  PRD-003 shape the public entry point. IMP-108 owns the broader setup
  mechanism.
- **Layout input.** Use the evaluated cell's owner. `fresh-plan` passes its
  target cell and `arrange` uses the presented cell. Check drag start, drag
  liveness and float-box editing against SL-025's classifications.
  `plan-current-p` compares style by identity, so unchanged effective inputs
  must preserve that identity. Decide how to reuse the derived style and
  ensure a global style change refreshes all inherited fields. Chrome reads
  the published plan (ADR-003 through ADR-005, SPEC-001, SPEC-002, DEC-131,
  DEC-230, DEC-237, DEC-244, DEC-246).

Verification will exercise both opposing context/global settings and clearing
an override, including a shared window, a fresh query of a non-presented
cell, the published plan after a switch and an ordinary tiled drag. Reuse the
title request coverage for user rules, explicit requests, tabs, nested tiled
leaves, camera and zoom. Preserve the current restart behavior and, if the
saved shape changes, verify older state. See POL-001/002 and STD-001/002/003
for build and test requirements.
