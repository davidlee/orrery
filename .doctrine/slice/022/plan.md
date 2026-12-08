# Plan — clip each window to its placement

**Abbreviated, informal.** Prototype-exercise plan: ordered steps with a
verification each, no phase sheets and no criteria ids. Design is `design.md`;
scope is `slice-022.md`.

## 1. Red: the render operation — **done**

In `t/plan.lisp`, beside the existing `render-operations` tests: a plan whose
window reports a size larger than its tile yields the tile as its clip box in
window-local coordinates; a window that fits yields the same box; a hidden
placement yields `:hide` and no `:clip`.

*Green when:* the tests fail for the want of the operation, and the failure
names the shape the design fixes.

## 2. Green: emit and send — **done**

`:clip` from `window-render-operations`, its case in `send-operation`
(`river-window-v1-set-content-clip-box`; the first cut sent `set-clip-box`, DEC-226).

*Green when:* step 1 passes and the request path compiles with no warnings
(POL-001).

## 3. Red then green: chrome reads the placement — **done**

A ring round a client that outgrows its tile hugs the tile: red against
`window-drawn-rect`, green once `window-ring-strips`, `window-shadow-strips`
and `swap-tile-outline` take the placement. Rename `window-drawn-rect` to
`window-client-rect` with its narrowed docstring; `hit-tile` is its only caller.

*Green when:* the chrome test passes, `rg window-drawn-rect` finds nothing, and
the existing chrome suite is unchanged in what it asserts.

## 4. Suite, lint, perturbation — **done** (9592 pass, 0 warnings, 19/19 perturb runs)

`just test` (or the repo's recipe), zero warnings, then the
default-perturbation run green (POL-002).

*Green when:* both are green and no test was amended to accommodate the change
— if one has to be, that is a behaviour change to justify in the notes, not a
test to edit quietly.

## 5. Human probe (VH) — **done**

With the `accordion` prototype loaded: a terminal in a folded strip stays
inside its strip; the open child is no longer covered. Then click the
clipped-away part of a trimmed window and say what received it.

*Recorded as:* the answer to open question 1 in `slice-022.md`, on IMP-115 and
as a memory — it decides whether a strip can be clipped client content or must
be orrery's own chrome surface.

## 6. Close the loop — **done**

IMP-115 resolved by SL-022; IDE-021 unblocked; note on IMP-052/102/103 what
this does and does not give them. Harvest into `notes.md`.
