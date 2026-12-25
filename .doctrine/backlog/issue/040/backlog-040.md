# ISS-040: Lint runs on a warm cache, so a warning only a cold build shows passes it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

Retitled from "Lint misses a style warning that only a cold build shows:
context-cell is used in wm.lisp before context.lisp defines its struct".

- **The warning is gone.** A cold `asdf:load-system "orrery"` in a fresh
  `XDG_CACHE_HOME` (2026-12-23) shows no warning from orrery's own code. The
  call site now declares `(notinline context-cell)` (`src/wm/wm.lisp:893`).
  The only warnings left are vendored: 13 generated `wl-*-destroy` functions
  call an undefined `destroy-proxy` (ISS-047; orrery calls none of them).
- **The gap stays.** `scripts/lint.lisp` still compiles against a warm cache,
  so the next warning of this class would pass lint too. The fix is the one
  the "Likely cause" section below gives: lint compiles cold, or in a fresh
  cache. Not v1: no warning of this class exists today.


## Evidence (2026-12-15, found while running SL-033)

A cold `just test` prints a style warning while it compiles `src/wm/context.lisp`:
"Previously compiled call to ORRERY.WM:CONTEXT-CELL could not be inlined because the
structure definition for ORRERY.WM:CONTEXT was not yet seen." The call is at
`src/wm/wm.lisp:750`; `orrery.asd` compiles `wm` before `context`. It predates SL-033.

`just lint` reports 0 warnings on the same tree, so POL-001 (zero warnings) is broken
without the gate failing.

## Likely cause (by reading, not tested)

`scripts/lint.lisp` loads the system with `load-system` and then compiles it again with
`:force`. The warning handler covers both steps. With warm fasls the first step compiles
nothing, and by the second step the struct is already defined in the image, so the
warning cannot appear. In a cold cache lint should report it.

## To do

- Move the struct or the caller, or declare the accessor `notinline` at the call.
- Make lint compile in an image that has not loaded orrery first.

## Seen again, 2026-12-24 (SL-054 audit, RV-306)

SL-054 used a variable in `t/fixtures/plans.lisp` above its definition. The gate stayed
green through the slice: `just test` runs first and warms the cache. `just lint` reported it
only on the first run after an edit, and passed on the next. With an empty
`XDG_CACHE_HOME`, lint now reports the `context.lisp` warning above and nothing else.

## Seen again, 2026-12-25 (SL-052 close)

A cold gate prints the `context-cell` style warning once, still under "lint: 0 warnings".
SBCL reports it while compiling `src/wm/context.lisp` and does not name the call. By
reading, not tested, it is `#'context-cell` in `image-objects` (`src/wm/scope.lisp:67`,
SL-051 PHASE-03): `scope` compiles before `context`, and has no `notinline` declaration,
unlike the call in `src/wm/wm.lisp:1031`. The same declaration there should clear it.

## 2026-12-26: the class came back, and was caught only by a cold lint

`image-objects` in `src/wm/scope.lisp` (added 2026-12-24) calls
`context-cell` before `context.lisp` defines the struct. A warm `just lint`
passed; a lint with an empty `XDG_CACHE_HOME` reported it. Declared
`notinline` there, as in `wm.lisp`. The gap this item names is unchanged.
