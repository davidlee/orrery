# Implementation Plan SL-035: Layer visibility: a saved flag per tier, its commands and its query

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Everything that must cope with a hidden tier comes first, then the switch that
hides one, then the commands that use it. Each phase ends green and leaves an
orrery that runs.

```text
PHASE-01 the flag, saved          PHASE-02 the drag rules
        |                                 |
        +----------------+----------------+
                         |
            PHASE-03 a tier can be hidden
                         |
            PHASE-04 tier commands, the query
                         |
            PHASE-05 moves that show their tier; pin, unpin
                         |
            PHASE-06 river, closing runs, live check
```

## Sequencing & Rationale

- **Saving comes before hiding.** No build can hide a tier and lose the choice at
  a restart.
- **The drag rules come before hiding.** They are the hardest part of the design
  and the part that reading can prove least. Most of it can be tested with no
  tier hidden: focusing a float already changes the history a tile drag
  compares. The cases that need a hidden tier are in PHASE-03.
- **PHASE-01 and PHASE-02 are independent** and share no file in `src` but
  `src/wm/context.lisp` and `src/packages.lisp`. One after the other is simpler,
  and is the default.
- **PHASE-03 is the largest, and stays whole.** The filter, the setter and the
  departures are one behaviour: hiding without settling the seats leaves a
  pointer at a hidden cell. The rename of the departures, the check in
  `press-chrome` and `reveal-float` are small and could each go first, as commits
  of their own. Its phase sheet should order them so.
- **PHASE-04 comes before PHASE-05** because `pin` is written over `show-tier`.
  Between them, floating a window while the floats are hidden puts it out of
  sight. That state is never promoted.

## Notes

- **The test package uses `orrery.commands`.** `t/fixtures/wm.lisp` defines its
  own three-argument `pin-window`. Once the command package exports that name,
  the fixture redefines the shipped function and every test of it tests the
  fixture. PHASE-05 therefore retires the fixture in the commit that exports the
  name. Its callers are in `t/properties.lisp` and `t/context-headless.lisp`;
  `:pin-windows` in `t/neighbour.lisp` is a keyword and unrelated.
- **A fixture that drops the flag makes every comparison pass.** This is why
  PHASE-01 begins with the fixtures and asks for a negative control.
- **`drag-live-under` supplies the premises a test does not name.** It needs a
  default for `:owned`: the windows of the drag's plan. Without one every
  liveness test fails, which is loud and harmless.
- **`drag-live-p` changed after the design was locked.** ISS-045 made a resize
  ignore the camera. The design's "the rest of `plan-current-p` applies as
  before" is read against the fixed function.
- **`just test` prints a compile error when green.** A test compiles a bad keymap
  form on purpose. Read the exit code, and not through a pipe.
- **The user's config defines its own `pin` and `unpin`,** which replace the
  shipped commands when it loads. A live check of the shipped ones needs those
  two forms out of the way, with the user's agreement.
- **SL-036 will bump the restart format after this slice** (DEC-325). It takes the
  next number when it lands, so format 6 is this slice's.
- **Other sessions share this working copy.** Commit by path.
