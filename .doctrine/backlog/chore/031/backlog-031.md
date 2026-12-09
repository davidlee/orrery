# CHR-031: A check that no test helper name is defined twice across t/

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Why

Every file under `t/` is in the one package `orrery/tests`, so a helper defined
in two suite files is one symbol: the later definition wins, silently.

- `just test` runs the unit suite and the integration suite in separate images,
  so each image holds one definition and the collision is invisible there.
- `just perturb` loads `orrery/integration` (which pulls both), so both
  definitions coexist and the earlier one's callers die — with an arity error
  that names the caller, not the cause.

SL-024 PHASE-06 hit this: `placed-bar-of` was defined `(subject)` in
`t/chrome-headless.lisp` and `(plan window)` in `t/chrome.lisp`; five CHROME
tests passed under `just test` and failed under `just perturb`.

## Sketch

A check — a small script beside `scripts/lint.lisp`, run by `just lint` or its
own recipe — that reads every `t/*.lisp` and `t/fixtures/*.lisp` form and
reports any name bound by `defun`, `defmacro`, `defvar`, `defparameter`,
`defclass` or `test` in more than one file. A reader-based sweep (SBCL reading
the files) is enough: the guard is on the top-level `cdr` of those forms.

Do not forget the `test` macro: its name is the second element, like `defun`'s.
