All test files share the package `orrery/tests`, so a helper defined in two
files is one symbol: the later file's definition wins, and every caller of the
earlier one breaks with an error that names the caller, not the collision.

`just test` runs the unit suite and the integration suite in separate images
(`asdf:test-system` per system), so each image has one definition and nothing
is wrong. `just perturb` (scripts/perturb-defaults.lisp) loads
`orrery/integration` — which pulls in both — and runs *both* suites in one
child, so only there do both definitions coexist.

Seen in SL-024 PHASE-06: `placed-bar-of` was defined as `(subject)` in
t/chrome-headless.lisp and `(plan window)` in t/chrome.lisp; five CHROME tests
died with `invalid number of arguments: 2` under `just perturb` and passed
under `just test`.

Rules:

- Give a helper in one suite a name no other suite file defines. Shout when a
  name is general enough that two suites plausibly want it: the second suite
  picks a qualified name (`settled-bar-of`, not `placed-bar-of`).
- Diagnose a perturb-only, suite-specific failure this way first: sweep the
  files for repeated `defun`/`defmacro`/`defvar`/`defparameter`/`defclass`/`test`
  names before suspecting the perturbed default.
- Read the failure as "which definition won", not "which default leaked": an
  arity error is the fingerprint, since a leaked default changes values, not
  arglists.

Since CHR-065 `just isolation` (scripts/isolation.lisp, about 12 s, not in the gate) does that sweep: it reports each name defined twice, and each helper a test file takes from another (STD-003). Run it after adding or moving a helper. It compares names per kind, so a suite may share a function's name, and it does not see a class named only as a quoted symbol.