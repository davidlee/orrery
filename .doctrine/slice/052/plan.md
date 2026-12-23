# Implementation Plan SL-052: spawn tags the window it starts; commands target a window by attribute

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Ten phases, bottom up: the pure pieces first, then the claim, then holds,
then the river seam that feeds them, then `spawn`, which only composes what
exists. River tests come once everything they exercise is in place. The
user's acceptance closes the slice, in its own phase after promote.

```text
01 pid + descent ──────────────┐
02 attribute designator        │ (independent)
03 claim: optional placement ──┤
04 holds + deadline + wake ────┤
05 activation seam + bind pass ┤
06 restart projection          │
07 spawn ◀─────────────────────┘ (needs 01, 03, 05; 06 before, so a spawn's
08 river tests                       hold never leaks into the image)
09 close-out before promote
10 after promote: running-build probe, config, VH
```

The river fork side of sec-02 (protocol, `ActivationManager.zig`, token
expiry, fork tests) is delivered at `activation-3`, pinned by `a3db884e`, by
another agent. This plan builds only orrery's seam; PHASE-08 runs the fork's
own test as its entry evidence.

## Sequencing & Rationale

- **PHASE-01 and PHASE-02 first** because they are pure, small and
  independent of the claim work. Either could run in parallel with
  PHASE-03 (disjoint files: `model/process.lisp`, `model/attributes.lisp`,
  `commands.lisp` against `wm/claims.lisp`). The order is serial by default;
  the designator lands early so the held-window tests can target holds with
  `@ID` and `KEY=VALUE`.
- **PHASE-03 before PHASE-04.** Holds release through `admit-claimed-window`
  with a NIL box and rely on placement-keyed settlement. Changing the claim's
  shape first, with pads unchanged, keeps PHASE-04's diff to the new
  machinery.
- **PHASE-04 before PHASE-05.** A hold with no token release is fully
  testable by deadline. The bind pass then adds one branch to a step that
  already works. Claims carry a token from PHASE-03, so PHASE-04's tests make
  holding claims directly with `add-window-claim :token`.
- **PHASE-06 is separate** because it touches the restart-state model, a
  different module with its own invariants (DEC-304 publication). It follows
  PHASE-05 so all hold exits (token, deadline, drop) exist to test against.
- **PHASE-07, `spawn`, is late** because it composes the descent predicate
  (01), the claim's keywords (03), and the token (05). SL-051's command units
  and slot classification check are on main now (`src/wm/scope.lisp`,
  `define-owned-slots`). So SL-052 lands second: each phase classifies the
  slots it adds, and PHASE-07 runs the ADR-006 rollback test. That settles
  sec-07's ordering question.
- **PHASE-08, river tests**, after the whole mechanism exists. STD-005:
  only what a unit test cannot show.

- **Every phase ends with gate and integration green.** Integration takes
  about 15 s, and several phases touch code only it exercises
  (`process-alive-p`, CONNECT's binding, new ASDF components). RV-299 F-1.
- **PHASE-10 is separate** because promote does not change the running
  image: the config must not use `spawn`'s keywords until a probe shows the
  live session carries SL-052 (RV-299 F-12; SL-050 PHASE-05/EN-2's pattern).
  PHASE-09's former EX-3, VH-1, VH-2 and VA-1 moved there; their PHASE-09
  ids are not reused.
- **PHASE-04 stays one phase.** RV-299 judged it large but cohesive. If it
  runs long, `send-manage-request`'s move (EX-6) and the pure
  `hold-outcome` (EX-3) can each land green first, within the phase.

## Plan-time findings

- **Suites on the activation-3 pin.** `nix develop -c just integration`
  green on main `f5d328f5` (216 tests, 1599 checks, 0 failed). This
  satisfies PHASE-01/EN-1's integration half at plan time. The gate result
  is in notes.md.
- **foot activates before its first configure** (EVD-004, disputes
  ASM-007). foot 1.28 sends `xdg_activation_v1.activate` right after its
  initial bufferless commit, 14 ms before its first configure. River then
  has no `river_window_v1` for the window, so the fork drops the activation.
  For SL-052's own cases this costs nothing: foot descends from the spawn
  and pid descent tags it; ghostty runs as a fresh process from a shell;
  Emacs pgtk raises only a visible frame. It does mean ASM-007 is false as a
  general claim, which the user should weigh (see Notes).
- **River test 1's client.** foot cannot be gated, so it cannot drive test
  1. The plan uses an in-process Lisp test client on its own connection,
  following `t/fixtures/pointer.lisp` (virtual pointer) and the bar fixture
  in `t/workspaces-headless.lisp`. A spawned command writes
  `$XDG_ACTIVATION_TOKEN` to a file and the in-process client reads it. So
  the window does not come from the spawned process, as with
  `emacsclient -c`, and the test controls when it activates. No new
  dependency: cl-wayland-client already generates bindings for xdg-shell,
  xdg-activation and single-pixel-buffer. The alternative was a pywayland
  client as the fork's harness uses. It would add pywayland to the dev
  shell and a second language to orrery's test tree.
- **Premise check.** The design's paths and symbols resolve, with small
  drift: `admit-claimed-window` is in `src/wm/claims.lisp` (sec-07's table
  lists the change under `wm.lisp`); the minimise slot is
  `minimize-requested-p` (protocol spelling); `adopt-windows` is in
  `t/fixtures/requests.lisp` and `recording-spawn` in `t/fixtures/wm.lisp`;
  line numbers moved with SL-051. None changes the design.
- **The RV-295 plan-time notes.** F-21 → PHASE-08's test 1 claims the
  mechanism only, and ASM-007's witness is PHASE-09/VH-1. F-22's verifier
  note (observe the first `window_opened` already tagged) → PHASE-08/EX-3.
  F-23's verifier note (suppress the wake but keep timer setup working, so
  the fallback cannot mask the mutant) → PHASE-08/EX-3's negative control.
  The design-review RVs have no findings routed to demonstrate, probe or
  control.

## Notes

- Config (`config/projects.lisp`, the user's bindings) changes only after
  promote: `config` is the live config (a symlink).
- Governance to amend at reconcile, through revisions: DEC-287, DEC-178,
  REQ-020, DEC-100, IMP-084, DEC-336 (design sec-07).
- Fork obligation outside this plan: at `activation-3`, the comment on
  `activationRequested` still says "between manage sequences". The design
  (sec-02) says it takes the design's wording at the next re-pin. No phase
  here re-pins, so it stays open in notes.md's Harvest.
- Open for the user: whether foot's early activation (EVD-004) warrants a
  fork change, i.e. queueing an activation for a window with no WM object
  until its first manage sequence. That reopens DEC-452's "sent at once"
  trade. SL-052's own cases do not need it.
