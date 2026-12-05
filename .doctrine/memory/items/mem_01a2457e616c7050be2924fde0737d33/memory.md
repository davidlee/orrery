`(asdf:test-system ...)` may reload changed sources before running the suite.
A redefinition made at runtime before that call (e.g. `(setf (fdefinition
'default-style) ...)`) is then overwritten: the log shows `redefining ... in
DEFUN`, and the suite runs against the shipped definition.

Found in SL-007 PHASE-03: the old `just style-independence` recipe checked
nothing for this reason. Fix: load the systems first, perturb, then call the
suite runner directly (`run-suite`), never `asdf:test-system`. See
`scripts/perturb-defaults.lisp`.

Negative control any perturbation check needs: confirm the perturbed value
is live when the suite runs, and that a known-dependent test goes red.
