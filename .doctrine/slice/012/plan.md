# Implementation Plan SL-012: Pointer: click to focus, super+drag resize and swap, button bindings in keymaps

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Nine phases (ids PHASE-01..PHASE-09; PHASE-09 runs between PHASE-06 and
PHASE-07). The first proves the test environment can drive a real pointer.
The next two add the input features that need no drag: buttons in keymaps,
then click focus. Four more build the drag from the bottom up: what a plan
records and what a point hits (pure), the drag value and its resize edits
(pure), the WM session (unit-tested over manage), then the first real
gesture. Swap builds on
the running session. The last phase adds the cursor theme and the default
bindings, then runs the slice-end checks.

```text
PHASE-01 test env ──► PHASE-02 buttons ──► PHASE-03 click focus ──────────────────────────────────┐
     │                     │                                                                     v
     │   PHASE-04 plan/hit ──► PHASE-05 drag (pure) ──► PHASE-06 session ──► PHASE-09 gestures ──► PHASE-07 swap ──► PHASE-08 cursor, defaults, checks
     │                     └──────────────────────────────────►┘                ^
     └──────────────────────────────────────────────────────────────────────────┘
```

Parallel candidates: only PHASE-04 (and then PHASE-05) beside PHASE-02 and
PHASE-03. Every other pair shares source files: PHASE-03 shares
`src/wm/seat.lisp`, `src/river/river.lisp` and `src/commands/commands.lisp`
with PHASE-06, PHASE-09 and PHASE-07, so it runs before them, not beside them.
Parallel phases also contend on `src/packages.lisp`, the facade export list in
`t/layers.lisp` and `orrery.asd`; the orchestrator serialises those edits.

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
  tile premise, chrome changes and a drop.
- **Session, then gestures.** PHASE-06 builds the session and proves it with
  unit tests over `manage`. PHASE-09 adds the real resize gesture and runs
  F-6's three mutations: the earliest phase where both the held-keyboard
  fixture and a drag implementation exist. They were one phase until the
  sequencing review (RV-053 F-5) judged it too large for one worker run.
- **Bindings and policy last.** The default bindings need all three commands.
  POL-002's perturbation run and the live check (VH) are slice-end checks by
  policy.

## Notes

- Headless test files (`t/pointer-headless.lisp`, `t/drag-headless.lisp`)
  join the `orrery/integration` system. New unit test files (`t/drag.lisp`,
  `t/drag-session.lisp`) join `orrery/tests`. `t/fixtures/pointer.lisp` sits
  in `t/fixtures/` (STD-003) but loads in `orrery/integration` after
  `headless`, because `with-held-modifiers` needs `bind` and `in-wm`.
- `*cursor-theme*` is defined in `src/wm/cell.lisp` beside `*style*`, not in
  `src/session/session.lisp` as the design says: a realisation variance
  (RV-053 F-2, the user's choice), so the WM-layer manage step does not
  reference the session layer (ADR-003). It is recorded in the commitment
  ledger.
- `plan-tiles` should derive from the existing `plan-windows` and
  `plan-placement` (with `placement-visible-p`), not duplicate them.
- The headless observer (`*observer*`, `t/headless.lisp`) records only
  manage counts, modifiers and sizes today. PHASE-01 extends it to record
  `window_interaction`; PHASE-09 extends it to record `manage_start`,
  `op_delta` and `op_release`.
- RV-051 F-5 (route `demonstrate`) is transcribed in PHASE-01/EX-2 and F-6
  (route `control`) in PHASE-09/EX-2. The raiser verifies the transcription
  after `slice phases`.
