`scripts/lint.lisp` *compiles* `orrery`, `orrery/layers`, `orrery/tests` and `orrery/integration` — it never loads them. FiveAM's `test` macro compiles each test body at load time (`ALEXANDRIA:NAMED-LAMBDA ... %TEST-NAME`), so a warning raised inside a test body is invisible to `just lint` and therefore to `just gate`.

Measured (RV-094 F-8): with `*middle-float*` read at t/drag-session.lisp:396 and defined at :623, loading the suite prints

    ; caught WARNING: undefined variable: ORRERY/TESTS::*MIDDLE-FLOAT*

while `just lint` — and `just gate` — still report "lint: 0 warnings". The test passes too, because the whole file loads before any suite runs.

Practical rules:
- A warning-free `just gate` does not mean the tests are warning-free; `just test`'s own output is the only witness to test-body warnings.
- A forward reference to a `defparameter` in a test file is the usual cause: put the fixture in t/fixtures/ (STD-003), which loads first.
- If the gate ever needs to cover this, it must load `orrery/tests` under the same warning handler the script already installs.