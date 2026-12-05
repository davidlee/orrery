# IMP-046: Loading orrery floods the REPL with redefinition warnings for its protocol event handlers

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-05)

The first `asdf:load-system "orrery"` in a SLY session prints a
`COMMON-LISP:WARNING: redefining <EVENT> (#<…PROXY-CLASS>) in DEFMETHOD`
block for every protocol event orrery handles (`wl-buffer-release`,
`river-window-manager-v1-finished`, `…-manage-start`, …). Dozens of
lines bury real output. Later loads in the same image are quiet because
ASDF skips unchanged systems.

## Cause

Each generated event function has a default no-op method on the exact
proxy class. orrery's handlers (e.g. `src/river/river.lisp:98`) are
primary methods on the same specialisers, so they *replace* the defaults
(vendor/README.md, Known limits;
mem.fact.wayland.generated-default-methods-replaced). SBCL signals a
`sb-kernel:redefinition-warning` per replacement. It is expected and
harmless; `scripts/lint.lisp` already ignores this warning type.

## Current workaround (user config)

```lisp
(handler-bind ((sb-kernel:redefinition-warning #'muffle-warning))
  (asdf:load-system "orrery"))
```

## Fix directions

- Muffle `sb-kernel:redefinition-warning` while orrery loads the files
  that define handlers (e.g. an `:around-compile` hook, or around
  `perform load-op`, scoped to those files). Cheapest. It fixes only the
  noise.
- Address the shared root with ISS-003: handlers that do not replace the
  generated defaults (qualified methods, or the generator omitting
  defaults for handled events) stop the warnings and the reload
  clobbering together. Prefer this direction if ISS-003 is taken up.
