# IMP-110: Gate the test-body warnings

Found by the RV-094 review of IMP-109. `scripts/lint.lisp` compiles `orrery`,
`orrery/layers`, `orrery/tests` and `orrery/integration`, and counts every
compiler warning in them. It never *loads* them — and FiveAM's `test` macro
compiles each test body at load time (`ALEXANDRIA:NAMED-LAMBDA … %TEST-NAME`).
A warning raised inside a test body therefore passes `just lint`, and so
`just gate`.

Measured: with `*middle-float*` read at `t/drag-session.lisp:396` and defined
at `:623`, loading the suite prints

    ; caught WARNING: undefined variable: ORRERY/TESTS::*MIDDLE-FLOAT*

while `just lint` reports `lint: 0 warnings`, and the test passes anyway
because the whole file loads before any suite runs. POL-001 says orrery's own
code compiles with zero warnings; today nothing checks that for a test body.

Two shapes, either is small:

- load `orrery/tests` (and `orrery/integration`, if it can load without a
  compositor) inside `scripts/lint.lisp`'s existing warning handler, after the
  compile pass — then a body warning lands in `*warnings*` like any other;
- or have `just test` fail on any warning in its own output, which covers the
  same bodies with no change to `scripts/lint.lisp`.

The first is the honest one: the gate is where "zero warnings" is meant to
hold, and `just test` runs the integration suite too.

The usual cause of such a warning is a forward reference to a `defparameter`
in a test file — a fixture that belongs in `t/fixtures/` (STD-003), which
loads first. Worth a line in the lint docstring either way.
