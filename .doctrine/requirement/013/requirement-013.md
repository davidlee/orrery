# REQ-013: Scrolling layout

## Statement

<!-- The sister TOML's `description` field is the primary, normative statement.
     Prose here may elaborate, expand upon, or disambiguate it — never
     duplicate it. -->

## Rationale

<!-- Why it must hold — the force behind it, not the implementation. -->

## Note (2026-12-08, SL-020 reconcile, REV-025)

Criteria 1 and 2 are verified by SL-020: `run-h` on a cell's root, with a
camera that follows focus (t/neighbour.lisp, t/cell.lisp, t/properties.lisp,
and the user's river check, RV-093 F-1). Criterion 3, width presets, stays
open; SL-020 gives one fixed `:width` per root (DEC-221).
