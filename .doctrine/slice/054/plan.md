# Implementation Plan SL-054: Input reaches the right window: focus, presses and the switcher after a transition

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Five phases, one per mechanism of the design. Each ends with the gate green and
could be promoted alone.

```text
01 what river was last told      src/wm/seat.lisp
02 a fallback keyboard window    seat, wm, src/model/display
03 what a press hits             src/wm/drag, src/model/{display,drop,drag}
04 an arrow onto a folded strip  commands, src/model/{tree,selection}
05 the pending gesture           commands, mode, membership, src/model/switch
   and the slice's closing runs
```

`commitment-ledger.toml` quotes the design's commitments beside the criteria
that satisfy them.

## Sequencing & Rationale

- **The mechanisms do not depend on each other.** Each prototype was run alone
  over the unit suite, on a fresh load, at planning (2026-12-24). They fail 3, 2,
  0, 0 and 7 tests: together the twelve that the design lists, with no overlap. The
  thirteenth, the test of `strip-focus-window`, goes with its function. So each phase
  has an exact list of existing tests it may change. Any other failure is a defect in
  the phase.
- **The order is therefore a preference**, the design's own. Phases are serial
  because 01 and 02 share `src/wm/seat.lisp`, 02 and 03 `src/model/display.lisp`,
  and 04 and 05 `src/commands/commands.lisp`. An entry criterion on the phase
  before states that order, not a need.
- **01 first** because it holds the one open fact. That river leaves the keyboard
  on a hidden window is read from river's source, not seen. The integration test
  runs before the fix and answers it. The unit-level fix goes ahead either way.
- **`layout-window` stays in 02.** It also changes `focus-other-layer` and
  `toggle-pinned-focus`, and their test, `another-layer-answers-an-open-window`,
  changes with it.
- **05 is the largest**, with three defects under one rule. It stays one phase:
  the three edits are small, in different files, and the one table of focus commands
  covers most of the risk. It carries the closing runs since it is last.

## Working beside SL-053

SL-053 (shared projects) is under way in `.worktrees/sl-053`. This slice is
implemented in the jj workspace `.worktrees/sl-054`, created on the commit that
holds the plan. The prototypes and the design run's state are gitignored, so
`.doctrine/state/slice/054` is copied in.

- **Shared files:** `src/commands/commands.lisp`, `src/packages.lisp` and `t/`,
  in different definitions.
- **Landing:** whichever slice lands second rebases onto main and repeats the gate,
  the integration run and the perturbation run.
- **River suites take turns.** Integration and perturbation runs of the two
  slices do not overlap: they compete for time and Wayland sockets, and a slow
  machine makes late windows look like failures. Before one, check that the
  other workspace has none running.
- **The live config is not affected.** No command is added or renamed, and the
  functions that go or change name are not used by it.

## Choices the design leaves open

Each is a realisation of the design, not a change to it.

| Point | Choice |
|---|---|
| another way to cover the step in `a-covered-step-resolves-again-when-uncovered` | start the step on a window the pins already cover, then hide them. A move into the pins is what now ends the step |
| `plan-without` when only a zoom goes | the plan is changed, not returned as it was: its early return counts zooms too |
| user documentation | `docs/contexts.md` (02), `docs/pointer.md` (03) and `docs/keys.md` (05) follow the behaviour. The design lists only code |
| which runs a phase needs | the gate always; integration where a phase changes what is sent to river or what a drag starts on (01, 03) and at the end; perturbation at the end (POL-002) |

## Notes

- The prototypes are evidence, not the implementation. Failure lists are
  confirmed on a fresh ASDF load. A saved core fails some proxy tests by itself.
- The prototypes build on each other: `fix041c` replaces `fix041b`, and
  `fix-rv305` and `fix-rv305-f3b` replace parts of the drafts. Read the last
  definition of a function, not the first.
- Three new calls go to a function defined in a later file: `manage`
  (`src/wm/wm.lisp`) to `remember-fallbacks`, `remember-fallbacks`
  (`src/wm/seat.lisp`) to `wm-tiers`, and `layout-window` (`src/model/display.lisp`)
  to `drawn-floats`. The prototypes, loaded last, cannot show a warning there. Where
  the lint reports one, use the file's existing `declaim` form (POL-001).
- A test of the fallback needs a `manage` before the change. Without a plan
  there is no drawn order.
- The spec changes (SPEC-003, SPEC-006, REQ-050) wait for reconcile, as the
  design says.
- Two exit criteria meet no design commitment, on purpose: the user documentation
  of the focus commands (PHASE-05/EX-7) and landing beside SL-053 (PHASE-05/EX-9).
