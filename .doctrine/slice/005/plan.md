# Implementation Plan SL-005: Chrome: borders, gaps, server-side decorations and tab bars

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Twelve phases, bottom up: the pure model (L1) first, then the drawing
layer, then the WM wiring and the one end-to-end test, then documentation
and the human look. Every phase ends green on `just test`, `just lint` and
`just integration`. Array order is execution order; PHASE-12 runs after
PHASE-10 and before PHASE-11 (it was split out of PHASE-10, so it takes
the next free id).

```
PHASE-01 style values                              L1 style.lisp (new)
   │
PHASE-02 plan struct, container entries, *style*   L1 plan · L2 cell/wm · test runner and helpers
   │
PHASE-03 gaps and padding                          L1 geometry, plan
   │
PHASE-04 reserve trait, tabbed                     L1 rule, builtin-rules, plan · L2 *rules* · facade
   │
PHASE-05 chrome items, ring strips                 L1 chrome.lisp (new)
   │
PHASE-06 tab bars, giving way, desired-chrome      L1 chrome.lisp
   │
PHASE-07 chrome-operations                         L1 chrome.lisp
   │
PHASE-08 cairo/shm bindings, painter               L0 foreign · L2 paint.lisp (new)
   │
PHASE-09 labels, use_ssd, set-style, request observer   L2/L3/L5 · t/headless.lisp
   │
PHASE-10 applier, render, session; headless steps 1–2, F-3 ordering, null attach
   │
PHASE-12 failure rule; cleanup unit tests; headless steps 3–4, F-2 witness
   │
PHASE-11 docs, slice checks, human check
```

`commitment-ledger.toml` (same folder) quotes each design commitment and
names the exit criteria that satisfy it. After the rev 61 refresh it has
352 rows, 81 retired; of the 271 governing rows six are deferred (the
governance revisions of design § Code impact → Governance and the standing
dated notes, written at reconcile) and four are weak (the ledger notes say
why). Retired rows keep their old satisfaction as history.

## Sequencing & Rationale

- **Style first.** Every later layer reads a style, and the style is a
  closed value with its own checks. It lands with `test-style`.
- **The plan struct before any inset (PHASE-02).** The struct change
  ripples through every plan reader and several test helpers; PHASE-02's
  criteria list the callers it breaks. Doing it with window entries
  unchanged keeps the phase a refactor plus container entries, so a
  failure means a missed reader, not wrong geometry. The test helper
  `plan-windows` in `t/properties.lisp` is renamed first: exporting the
  reader would otherwise redefine it silently (lint drops redefinition
  warnings).
- **The zero-style guard is a recorded corpus.** "The evaluator before this
  slice" is gone after PHASE-02, so PHASE-02 records its outputs for a
  fixed-seed set of trees before changing it. The property guards PHASE-03
  and PHASE-04.
- **No test runs under the default style.** `run-suite` sets the global
  `*style*` to the zero style for the whole run of either suite and
  restores it. Global, because the WM thread (headless, shutdown and
  command tests) does not see a test thread's binding. The claim "editing
  the default style must break no test" is made executable by
  `just style-independence`, which runs both suites with a deliberately
  different default; it runs in PHASE-02 and again in PHASE-11.
- **Gaps (PHASE-03) before the reserve (PHASE-04).** The reserve's worked
  case uses the gap insets, and tab-switch stability needs inset hidden
  tabs. PHASE-04 also adds `tabbed` to the facade (design rev 61).
- **Ring strips, then bars, then reconcile (PHASE-05..07).** Bars need
  container entries with reserves. Giving way changes ring strips, so it
  lands with the bars. `chrome-operations` shares files with PHASE-06 and
  its cost-table tests run through `desired-chrome`.
- **The painter is late in serial order but independent.**
- **PHASE-09 before the applier.** `render` needs `window-label`; the
  headless test needs the request observer. The observer marks
  `render_start` with a `:before` method (orrery's handler sends
  `render_finish` inside it, so an `:after` mark would fall outside the
  bracket), and PHASE-09 checks the bracket on an existing test. The
  running cases of `set-style` need a live WM thread, so they are tested
  in `t/bindings.lisp` beside `bind`'s, not in the unit suite.
- **The PHASE-10 / PHASE-12 split** (RV-019 F-4). PHASE-10 lands the
  applier's operations, render wiring, session globals, reaping, buffer
  ownership and release, and the headless test's steps 1 and 2 with the
  ordering and null-attach checks and their controls. PHASE-12 adds the
  failure rule, compositor-free unit tests of each cleanup branch (request
  functions swapped for recorders, as `requests-sent` already does), and
  steps 3 and 4 with RV-017 F-2's teardown witness. Between the two, a
  failing chrome operation is not contained; that interim state lives
  only inside the slice.
- **RV-017 F-3 stays on PHASE-10** (PHASE-10/EX-8). The finding requires
  the phase that lands the applier and the headless test together;
  PHASE-10 does, and is the earliest possible. The check cannot pass
  vacuously: it fails when no chrome commit lies in any render bracket.
- **The live table's three writers.** `apply-chrome`,
  `destroy-window-chrome` (called by reap, removing the window's keys) and
  `destroy-all-chrome` (teardown) are the only writers (design rev 61,
  RV-018 F-1). PHASE-10's headless test closes a window and checks that
  nothing is later sent on its strips.
- **Null attach** (RV-018 F-2). `emit-buffer` with no buffer sends a null
  attach; PHASE-10 asserts it on the connection with a control, and
  PHASE-12 extends the check to the failure unmaps.
- **Failure injection lives in the test kit.** The fourth point is pinned
  after the ownership transfer and before the record (RV-018 F-4). `src/`
  gains no test-only hook.

### Parallel candidates

Not parallelised in the plan; named for an orchestrator.

- **PHASE-08** (bindings, painter) touches only `src/foreign/`,
  `src/wm/paint.lisp` and `t/paint.lisp`, plus shared lines in
  `orrery.asd` and `src/packages.lisp`. It could run beside any of
  PHASE-02..07 after PHASE-01.
- **PHASE-09's window and kit parts** are disjoint from PHASE-05..07.
- PHASE-06 and PHASE-07 are not candidates (same files); nor are PHASE-10
  and PHASE-12 (same files, and PHASE-12 needs PHASE-10's applier).

## Risks

- **PHASE-02 ripples widely.** Mechanical, but it touches many test files
  and the runner; its criteria list them.
- **PHASE-10 is still the largest phase.** Suggested task order: state and
  session globals; prepare and emit; operations and render; release; the
  headless steps 1 and 2; the ordering and null-attach checks; the three
  controls.
- **Inferences the headless test must confirm** (design § Code impact →
  Open items): river releases a replaced wl_shm buffer (seen directly);
  a buffer may be destroyed right after its surface, and a synced null
  attach unmaps a decoration (seen as "river accepts and stays
  connected"). PHASE-12/EX-5 makes the notes say which was seen.
- **Request observation** swaps the global definitions of plain request
  functions while installed. A call SBCL compiled inline would be missed;
  PHASE-09's self-test would show this early.
- **Faked constructors in PHASE-12's unit tests.** Request functions that
  create proxies (pool, buffer, surface, role) need recorders that return
  stand-in objects.
- **Teardown of the globals.** In a system `wayland.xml` (not the copy the
  build uses), `wl_compositor` has no destroy request, so that is a
  client-side proxy destroy, and `wl_shm` has `release` only from version
  2. PHASE-10's sheet should check the protocol the build uses.
- **Painter tests need the dev shell** (cairo and the pinned font).

## Notes

- Plan reviews: RV-018 (commitments) and RV-019 (sequencing), 12
  findings, all accepted and integrated; RV-018 F-3 and RV-019 F-2 share
  one mechanism (the runner's global test style plus the
  style-independence recipe).
- The split moved criteria by editing PHASE-10 in place, since no phase
  has been materialised: PHASE-10's EX-4, EX-10 and VA-4 were removed
  (their ids are not reused) and their content is PHASE-12's EX-1 and
  EX-5; PHASE-10/EX-7 now holds steps 1 and 2 only, steps 3 and 4 being
  PHASE-12/EX-3 and EX-4.
- Weak rows: C-144 (text centring is read, not measured), C-171 (a release
  after destruction is not provoked), C-175 (stacking is read, not
  asserted), C-344 (two inferences seen only as acceptance).
- `doctrine slice verify-vt 5` before code: missing files report FAIL and
  existing files UNATTRIBUTABLE, as expected; every VT has at least one
  keyword not yet in its file.
- New test files: `t/style.lisp`, `t/chrome.lisp`, `t/paint.lisp`,
  `t/chrome-applier.lisp` (unit) and `t/chrome-headless.lisp`
  (integration).
