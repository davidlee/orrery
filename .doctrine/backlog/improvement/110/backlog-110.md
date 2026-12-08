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

## Fixed: `nyvnxqns`

The first shape, done properly: `scripts/lint.lisp` loads `orrery/integration`
(which pulls `orrery/tests`) inside its existing warning handler.

Order is the whole trick, and it is not obvious. My first attempt put the load
*after* the from-scratch compile and it counted nothing — with the defect
deliberately reintroduced it still said `lint: 0 warnings`. Compiling
`orrery/integration` loads `orrery/tests` on the way, so ASDF has nothing left
to do by the time the load line is reached: `asdf:component-loaded-p` is
already T. Loading first is also what makes a body compile at all, since FiveAM
keeps a body as data (`register-test`) until its fasl loads.

Verified by measurement, both directions:

- added `(test late-probe (is (eq *late-probe* nil)))` at the top of
  `t/drag-session.lisp` with `(defparameter *late-probe* nil)` at the bottom:
  `DEFERRED: undefined variable: ORRERY/TESTS::*LATE-PROBE*`, `lint: 1
  warning`, exit 1;
- removed: `lint: 0 warnings`, `just gate` 9472 checks, 0 failures, and the
  load pass costs no extra warning anywhere in the tree.

The warning is *deferred* — no file to blame — because SBCL reports an
undefined name at the end of the compilation unit, and FiveAM's body compile is
its own unit. The header docstring says so, and says to search `t/`.

Cost: `just lint` 4.5 s → 6.1 s on a warm fasl cache.

No test in `t/` for this: the linter is a script, the check is the measured
red above, and a test would need a second SBCL in the gate to be worth
anything. `just test` loads every body too, so the shape not taken — fail on a
warning in `just test`'s own output — would have covered it at no cost; the
load pass in `lint` is where "zero warnings" is meant to hold (POL-001), and it
now says what `just test` was quietly showing us.
