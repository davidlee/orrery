# Implementation Plan SL-002: Key bindings via river-xkb-bindings-v1

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Six phases, bottom-up through the layers of ADR-003. Execution order is PHASE-01, 02, 03, 04, 06, 05: PHASE-06 was split out of PHASE-04 at plan review (RV-005 F-8), and phase ids are never renumbered. Each ends with
`just test`, `just integration` and `just lint` green, so any phase boundary
is a safe place to stop. The commitment ledger
(`commitment-ledger.toml`) maps every design commitment to the exit criteria
that satisfy it.

```mermaid
flowchart LR
  P1["PHASE-01<br/>layer packages<br/>+ layer check"] --> P2["PHASE-02<br/>keys, keymaps<br/>(L0, L1)"]
  P2 --> P3["PHASE-03<br/>seats, focus history,<br/>contained mailbox,<br/>focus harness"]
  P3 --> P4["PHASE-04<br/>keymaps reach river:<br/>reconcile, bind/unbind/defkeymap"]
  P4 --> P6["PHASE-06<br/>presses run commands:<br/>dispatch"]
  P6 --> P5["PHASE-05<br/>default commands,<br/>docs, manual check"]
```

## Sequencing & Rationale

- **PHASE-01 first, as a refactor that changes no behaviour.** Every later
  file has a layer directory and package to land in, and the layer check
  guards every later phase. The move is mechanical. The existing tests are
  its proof: if they stay green, behaviour is unchanged. One point is subtle:
  an exported higher-layer symbol written with one colon compiles silently,
  so VA-1 is a negative control that the source scan catches it.
- **PHASE-02 is pure.** Keys and keymaps have no WM dependency and are the
  vocabulary for everything after. libxkbcommon comes in here, so the FFI
  risk (soname, NIL for NoSymbol) surfaces early and in unit tests.
- **PHASE-03 restructures WM state before bindings exist.** Replacing
  `wm-seat`/`wm-focus` with seat records and MRU histories changes existing
  focus behaviour (fallback after close). Landing it alone means a regression
  shows up against the existing integration test, not tangled with binding
  code. The integration harness (wtype, recording windows) also lands here.
  Its first use checks focus on today's behaviour, a new window taking focus.
  That confirms the cat-in-foot assumption, and the RV-003 F-3 negative
  control runs, before any binding test depends on the harness.
- **PHASE-04 makes keymaps reach river.** Reconciliation and the REPL API
  together: `bind` is the only way to put a key in a keymap, and binding
  objects in headless river are observable through `in-wm` without any key
  press. That makes the phase testable end to end on its own (binding objects
  appear, persist across rebinds, survive restart).
- **PHASE-06 makes presses run commands.** Dispatch is small but carries the
  press-time capture rule (RV-003 F-1) and every wtype-driven test. It also
  confirms the remaining assumption, the wtype Shift path, before the default
  Super+Shift+q binding relies on it.
- **PHASE-05 is the visible surface.** Default commands are thin, using only
  APIs from PHASE-03, PHASE-04 and PHASE-06. Docs come last because they describe the
  finished layout. The manual check and the test-helper leftovers close the
  slice's verification intent (DEC-016).

Within each phase, TDD: unit tests red before code, integration tests red
before wiring. Regression guards (e.g. `call-in-wm-resignals-error`) pass
before and after, and are named as such.

**Parallel candidates, not taken.** The layer checker (PHASE-01 EX-4/EX-5)
is file-disjoint from the package move, and PHASE-02's new files touch
nothing the move does. Both could run on side branches. The slice stays
serial in the main tree: the phases are small, and a parallel run would share
`orrery.asd` and `src/packages.lisp`.

**Environment.** PHASE-03 adds `wtype` to `flake.nix`; the dev environment
must be rebuilt before its integration tests can pass (PHASE-03 EX-6). Run
`just`/`sbcl` through `direnv exec .` in agent shells.

## Notes

- Premise re-grep at plan time: every path and symbol the design names
  exists. One sentence in design § Moving the existing code is imprecise.
  `wm.lisp` also sends a protocol request (`river-seat-v1-focus-window`,
  `src/wm.lisp:53-54`). That is allowed, because L2 `:use`s the protocol
  packages (sec-2). The split still has no upward references.
- Plan review: RV-004 (`commitments`) and RV-005 (`sequencing`), first pass by pi reviewers.
- RV-003 has no findings routed to `demonstrate`, `probe` or `control`. F-3's
  negative control is carried as PHASE-03 VA-1 anyway.
- DEC-008's two-seats-one-window question stays unverified. Headless river
  has one seat (DEC-016 known gap).

## PHASE-07 (appended by the audit, 2026-12-04)

RV-006 found that the design did not cover the session's edges. The user
ruled (2026-12-04) that ISS-004, IMP-011 and ISS-005 fold into SL-002 rather
than wait for their own slices. PHASE-07 carries the fix-now findings F-1..F-4,
plus the two docstrings behind F-5 and F-6. The design prose follows at
/reconcile (RV-006 § Reconciliation Brief), so this phase changes code to
match intent the brief already states.

**F-3 approach (chosen at plan time, ISS-005's first option).** river makes
seats inert when it processes `stop`, so a `get_xkb_binding` sent after it
creates nothing, and the next request on that id is a protocol error. Only
the WM thread knows whether it is about to create objects. So orrery's
`stop` posts the request to the mailbox. The WM thread sends `stop` inside
a manage sequence, marks the WM as stopping, and that sequence sends no
further object-creating requests. The rejected option was treating a
dispatch error after a stop as a normal end, because it would also hide real
protocol bugs. Residual (unverified, as on ISS-005): river events already
in flight when the stop is sent, such as a `window` event whose handler sends
`get_node`.

**F-1 approach.** "Running" means the WM thread is still dispatching. The
phase plan chooses the mechanism: either `run` gives up the session when it
exits, or callers test the session's gate. Either way, `update-keymap` reads
the state once.

One phase, because the items share `src/session/` and the shutdown tests.
Commitment-ledger variances: C-30, C-36, C-38.
