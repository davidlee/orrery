`scripts/lint.lisp` loads `orrery/integration` (and so `orrery/tests`) under its warning handler, **before** the from-scratch compile. FiveAM keeps a test body as data — `register-test` evals `(ALEXANDRIA:NAMED-LAMBDA %TEST-NAME () ...)` — so a body is compiled when its fasl loads, and the load pass is the only thing that ever sees it.

Order is the trap. Compiling `orrery/integration` loads `orrery/tests` on the way, so a `load-system` placed *after* the compile cascade is a no-op (`asdf:component-loaded-p` is already T). Measured while fixing IMP-110: that order still reported `lint: 0 warnings` with the defect deliberately reintroduced.

A body warning lands in the `:deferred` bucket with no file to blame — SBCL reports an undefined name at the end of the compilation unit, and the body compile is its own unit. Search `t/` for the name.

Practical rules:
- A forward reference to a `defparameter` in a test file is the usual cause: the fixture belongs in `t/fixtures/` (STD-003), which loads first.
- `just test` loads every body too, so its output shows such warnings as well; `just lint` is where they now fail the gate (POL-001).
- Cost of the load pass, warm fasl cache: `just lint` 4.5 s → 6.1 s.