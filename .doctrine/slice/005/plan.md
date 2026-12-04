# Implementation Plan SL-005: Chrome: borders, gaps, server-side decorations and tab bars

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Eleven phases, bottom up: the pure model (L1) first, then the drawing
layer, then the WM wiring and the one end-to-end test, then documentation
and the human look. Every phase ends green on `just test`, `just lint` and
`just integration`.

```
PHASE-01 style values                              L1 style.lisp (new)
   │
PHASE-02 plan struct, frames, *style*              L1 plan · L2 cell/wm · test helpers
   │
PHASE-03 gaps and padding                          L1 geometry, plan
   │
PHASE-04 reserve trait, tabbed                     L1 rule, builtin-rules, plan · L2 *rules*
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
PHASE-10 applier, render, session, headless test   L2 chrome.lisp (new) · L3 · L4
   │
PHASE-11 docs, slice checks, human check
```

`commitment-ledger.toml` (same folder) quotes each design commitment and
names the exit criteria that satisfy it. Six rows are deferred: the
governance revisions of design § Code impact → Governance (ADR-004 §2 and
§6, CPT-004, REQ-025 criterion 3, PRD-001 §2) and the standing dated
notes. They are written at reconcile, not in a phase. Four rows are weak;
the ledger notes say why.

## Sequencing & Rationale

- **Style first.** Every later layer reads a style, and the style is a
  closed value with its own checks. It lands with `test-style`, so later
  tests never build styles by hand and never touch the default.
- **The plan struct before any inset (PHASE-02).** The struct change
  ripples through every plan reader and several test helpers
  (`plan-literal`, `is-plan`, `plan-sizes`). Doing it with window entries
  unchanged keeps the phase a pure refactor plus frames, so a failure means
  a missed reader, not wrong geometry. `*style*` and `plan-inputs` land
  here because `evaluate` now takes the style.
- **The zero-style guard is a recorded corpus.** The design asks that zero-
  style entries equal "the evaluator before this slice". That evaluator
  is gone after PHASE-02, so PHASE-02 records its outputs for a fixed-seed
  set of generated trees before changing it. The property then guards
  PHASE-03 and PHASE-04, where layout really changes.
- **No test runs under the default style (PHASE-02/EX-6).** Once
  PHASE-03 lands, `arrange` and `fresh-plan` use `*style*`. The
  compositor-free fixture binds it; the headless kit must set the global
  (the WM thread does not see a test thread's binding) and restore it.
  Without this, existing command and headless tests would start depending
  on the default gaps.
- **Gaps (PHASE-03) before the reserve (PHASE-04).** The reserve's worked
  case uses the gap insets, and tab-switch stability is only meaningful
  once hidden tabs are inset.
- **Ring strips, then bars, then reconcile (PHASE-05..07).** Bars need
  frames with strips (PHASE-04). Giving way changes ring strips, so it
  lands with the bars. `chrome-operations` needs only items, but it shares
  `chrome.lisp` and `t/chrome.lisp`, and its cost-table tests run through
  `desired-chrome`, so it follows PHASE-06.
- **The painter is late in serial order but independent.** It depends only
  on the picture step forms the design fixes.
- **PHASE-09 before the applier.** `render` needs `window-label`; the
  headless test needs the request observer. Building the observer here,
  and using it at once on `use_ssd` in an existing spawning test, gives
  the kit a real self-test and gives `use_ssd` evidence on the connection
  instead of a code read only.
- **RV-017 F-3 sits on PHASE-10** (PHASE-10/EX-8). The finding requires
  the phase that lands the applier and the headless test together; that
  is PHASE-10, and the earliest possible. Its request-observer
  prerequisite is PHASE-09, gated by PHASE-10/EN-1. RV-017 F-2's teardown
  witness (the failed operation's objects seen destroyed) uses the same
  observer and is in the same test (PHASE-10/EX-7).
- **Failure injection lives in the test kit.** The kit wraps
  `prepare-buffer`, the request after the attach, and `emit-buffer`, as the
  request observer wraps request functions. `src/` gains no test-only
  hook. The two redraw injections hit different surface kinds, so the one
  test shows river accepting unmap-then-destroy for a decoration and for a
  shell surface, as design § Verification asks.

### Parallel candidates

Not parallelised in the plan; named for an orchestrator.

- **PHASE-08** (bindings, painter) touches only `src/foreign/`,
  `src/wm/paint.lisp` and `t/paint.lisp`, plus shared lines in
  `orrery.asd` and `src/packages.lisp`. It has no `needs` path to
  PHASE-02..07 and could run beside any of them after PHASE-01.
- **PHASE-09's window and kit parts** (title/app-id, `use_ssd`, the
  request observer) are disjoint from PHASE-05..07 (L1 chrome). Its
  `set-style` part needs PHASE-04's evaluator only for meaning, not for
  code. Running it beside PHASE-05..07 is possible.
- PHASE-06 and PHASE-07 are not candidates: same files.

## Risks

- **PHASE-10 is large.** It lands the whole L2 applier, the render and
  session wiring, the release adapter and the one headless test. F-3 forbids
  splitting the applier from the headless test, and the applier has no
  compositor-free test surface (ADR-003: requests cannot be faked). The
  kit work moved to PHASE-09 to shrink it. Suggested task order for its
  phase sheet: state and session globals; prepare and emit; the happy path
  with steps 1 and 2; release and buffer ownership; failures with step 3;
  step 4 and the F-3 ordering check; the two controls.
- **PHASE-02 ripples widely.** Every plan reader and several helpers
  change; `plan-sizes` and the headless predictions also change. It is
  mechanical, but touches many test files.
- **Inferences the headless test must confirm** (design § Code impact →
  Open items): that river releases a replaced wl_shm buffer; that a buffer
  may be destroyed right after its surface; that a synced commit with no
  buffer unmaps a decoration. The test sees the first directly (the
  release). The other two it sees only as "river accepts and stays
  connected"; PHASE-10/EX-10 makes the notes say which was seen.
- **Request observation.** Generated request functions are plain `defun`s,
  not generics, so the event observer's `:after` method pattern does not
  carry over. The plan expects function wrapping while installed (for
  example `sb-int:encapsulate`). That works only while calls go through
  the global function; if SBCL inlines a request wrapper inside orrery,
  the observer misses it. PHASE-09's self-test on `use_ssd` would show
  this early.
- **Teardown of the globals.** The design says the session destroys
  `wl_compositor` and `wl_shm` at teardown. In a system `wayland.xml`
  (not the copy the build uses), `wl_compositor` has no destroy request,
  so that is a client-side proxy destroy, and `wl_shm` has `release` only
  from version 2. PHASE-10's sheet should check the protocol the build
  uses and send what exists.
- **Painter tests need the dev shell** (cairo and the pinned font through
  `FONTCONFIG_FILE`). They run in the unit suite, so `just test` outside
  the dev shell fails at PHASE-08.

## Notes

- Extraction and planning surfaced no design defect. Two realisation
  choices the design leaves open and the plan fixes: the recorded corpus
  for the zero-style property, and which surface kinds the redraw
  injections hit.
- Weak rows: C-144 (text centring is read, not measured), C-171 (a release
  after destruction is not provoked), C-175 (stacking is read, not
  asserted), C-261 (two inferences seen only as acceptance).
- `doctrine slice verify-vt 5` before code: missing files report FAIL and
  existing files UNATTRIBUTABLE, as expected; every VT carries a mandate
  with at least one keyword not yet in its file.
- Design § Code impact lists `t/` changes but no new integration file;
  the headless test goes into a new `t/chrome-headless.lisp` component of
  `orrery/integration`, beside the existing suites.
