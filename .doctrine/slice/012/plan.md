# Implementation Plan SL-012: Pointer: click to focus, super+drag resize and swap, button bindings in keymaps

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eight phases. The first proves the test environment can drive a real
pointer. The next two add the input features that need no drag: buttons in
keymaps, then click focus. Three more build the drag from the bottom up: what
a plan records and what a point hits (pure), the drag value and its resize
edits (pure), then the WM session and the first real gesture. Swap builds on
the running session. The last phase adds the cursor theme and the default
bindings, then runs the slice-end checks.

```text
PHASE-01 test env ──► PHASE-02 buttons ──► PHASE-03 click focus ─────────────┐
                            │                                                │
PHASE-04 plan/hit ──► PHASE-05 drag (pure) ──► PHASE-06 session + resize ──► PHASE-07 swap ──► PHASE-08 cursor, defaults, checks
                            └───────────────────────►┘
```

The commitment ledger (`commitment-ledger.toml`) maps every design
commitment to the exit criteria that satisfy it.

## Sequencing & Rationale

- **PHASE-01 first.** Every headless pointer test depends on the virtual
  pointer, and the design review's F-5 asks for a demonstration, not a
  compile: generate the client from the flake's protocol in a clean shell and
  see River deliver a motion. The pointer-position slot rides along because it
  is the smallest observable that proves the path. A confined worker cannot
  rebuild its environment, so the orchestrator lands the flake change first
  (PHASE-01/EN-2).
- **Buttons before click focus.** The mode-local button test (PHASE-02)
  proves that leaving a mode destroys the binding object. Its
  compositor-side witness is a click that must reach `window_interaction`
  and focus a window, which only exists after PHASE-03. So that witness is
  an exit criterion of PHASE-03 (EX-6), not PHASE-02.
- **Pure before stateful.** PHASE-04 and PHASE-05 are L1 only, testable
  without a compositor, and give PHASE-06 a tested vocabulary: currency, the
  hit test, liveness, edge choice and the resize step. PHASE-04 depends on no
  earlier phase and can run beside PHASE-02 and PHASE-03 if the orchestrator
  serialises edits to `src/packages.lisp`.
- **Resize before swap.** The session needs one drag kind to run end to end.
  Resize uses only the pure edits from PHASE-05. Swap adds a tree edit, the
  tile premise, chrome changes and a drop. F-6's control lands on the first
  real gesture (PHASE-06/EX-8), the earliest phase where both the held-keyboard
  fixture and a drag implementation exist.
- **Bindings and policy last.** The default bindings need all three commands.
  POL-002's perturbation run and the live check (VH) are slice-end checks by
  policy.

## Notes

- Headless test files (`t/drag-headless.lisp`) join the `orrery/integration`
  system. New unit test files (`t/drag.lisp`, `t/drag-session.lisp`) join
  `orrery/tests`. Where `t/fixtures/pointer.lisp` loads is left to PHASE-01: it
  needs a display, as the integration suite does, but STD-003 places shared
  test support in `t/fixtures/`.
- `plan-tiles` should derive from the existing `plan-windows` and
  `plan-placement` (with `placement-visible-p`), not duplicate them.
- The headless observer (`*observer*`, `t/headless.lisp`) records only
  manage counts, modifiers and sizes today. PHASE-06 extends it to record
  `manage_start`, `op_delta` and `op_release`.
- RV-051 F-5 (route `demonstrate`) is transcribed in PHASE-01/EX-2 and F-6
  (route `control`) in PHASE-06/EX-8. The raiser verifies the transcription
  after `slice phases`.
