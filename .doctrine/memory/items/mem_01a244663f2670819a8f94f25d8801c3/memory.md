In TDD red, a test may `let`-bind a variable that is exported but not yet
`defvar`ed (for example `*switcher-keymap*` before PHASE-06's green). SBCL
compiles that `let` as a lexical binding, and does not change its mind when
the `defvar` arrives later: the compiled test keeps binding a lexical, so the
code under test never sees the value and the test fails or passes for the
wrong reason.

After green adds the `defvar`, make sure the test file is recompiled. ASDF
should recompile dependents of a changed file, but if in doubt touch the test
file, or run `just lint`, which compiles everything from scratch. Source: SL-006 PHASE-06 sheet risk R7.
