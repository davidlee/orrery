# POL-001: orrery's own code compiles with zero warnings

## Statement

orrery's own source compiles from scratch with no compiler warnings of any
kind: full warnings, style warnings, and other `warning` conditions SBCL
signals at compile time. A change that introduces one is not done.

Silence a warning only by fixing its cause, or by a local, commented
declaration where the warning is a known false positive (for example
`(declare (ignore …))` for a required but unused argument). Never suppress
warnings globally or by muffling them in the build.

## Rationale

Agents and humans both lean on the compiler as the first reviewer. A warning
that is tolerated once becomes noise, and noise hides the next real defect
(an undefined function, a wrong argument count, a type conflict SBCL
inferred). Zero is the only threshold that stays enforceable.

## Scope

- Included: every file of the `orrery`, `orrery/tests` and
  `orrery/integration` systems.
- Excluded: vendored code under `vendor/` and generated protocol bindings.
  They are compiled, but their warnings are not counted. orrery's edits to
  vendored code (marked `orrery:`) should still not add warnings.
- Excluded: load-time redefinition notices.
- SBCL is the only linter today. Adding a further checker extends this
  policy; it does not replace it.

## Verification

`just lint` (`scripts/lint.lisp`) recompiles all three systems from scratch
and exits non-zero on any warning in orrery's own files. It is part of every
task's completion checklist and every slice's closure evidence.

## References

- `scripts/lint.lisp`, `justfile` (`lint` recipe)
- `.doctrine/project-orientation.md` § Tooling
- ADR-001 (SBCL client)
