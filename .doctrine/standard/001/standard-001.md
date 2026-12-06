# STD-001: Tests supply the shipped config they read

## Statement

No test depends on orrery's shipped configuration. A *shipped default* is the
value a source file gives a user-settable variable (`*rules*`,
`*new-window-policy*`, `*style*`, `*entry-policy*`, `*resize-step*`,
`*minimum-share*`, `*cancel-keys*`, `*root-keymap*`, …) or a binding in a
keymap the commands file defines. A test reads one only after it sets or
binds that variable itself, directly or through a fixture. A test that exists
only to pin a default is deleted: a default is config, not behaviour.

**Note:** `required` mandates this standard.

## Rationale

The user's rule (2026-12-04, IMP-036): "no tests must depend on the default
config. If I change default config and a test fails, it was written wrong."
Defaults are meant to be changed by users and by later design. A test that
passes only on today's default blocks that change and hides what the code
actually requires. SL-007 swept the suites and found such reads in unit and
integration tests alike, including through `run-suite` setting `*style*` for
the whole run.

## Scope

- Applies to: every test in `orrery/tests` and `orrery/integration`, and
  every fixture they use.
- A new shipped default adds a row to `scripts/perturb-defaults.lisp` in the
  same change.
- Not covered: whether a shipped keymap's targets exist (RSK-010). Testing
  that a command declares a trait is code, not config, and is allowed.

## Verification

`just perturb` (it runs `scripts/perturb-defaults.lisp` with `ORRERY_CLI`
set, which the integration suite needs) changes each shipped default to
another legal value, one row at a time in a fresh image, and runs both suites;
every row must stay green (POL-002). `just style-independence` runs the style
row in the everyday gate. Review checks that a new default has its row.

## References

- IMP-036; SL-007 design § Test independence; RV-035
- `scripts/perturb-defaults.lisp`, `justfile` (`perturb`, `style-independence`)
- POL-002 (the run is a slice-end gate); STD-002
