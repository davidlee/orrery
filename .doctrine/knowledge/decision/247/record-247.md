With one context presented, `showing-cell` and `presented-cell` answer the same cell, so a misclassified site passes every test.

What is checked, and how:

1. **Two-cell behaviour tests** for the resolver's contract and its NIL guard: a window held by a context that is not presented gives `showing-cell` NIL while `presented-cell` is unchanged, and a command acting on that window does nothing. This catches a window-taking site wrongly given `presented-cell` — `edit-command-container` with a target (`src/commands/commands.lisp:345`), `set-float-box`'s window argument (`:431`), `carry-item` (`:817`). Fixtures exist: `t/context.lisp:897` builds two contexts holding one window; CHR-022's `windows-by-name` (`t/fixtures/wm.lisp:345`) is the two-window helper.
2. **The census**, as a pre-closure verification step in the slice's prose rather than a test: no `current-cell` remains in `src/`, and every site uses one of the two names.
3. **The site-by-site table**, written as the slice's record of each site's meaning and the reason for it.

What is not caught: sites acting on the focused window, whose subject comes from the presented cell's focus history, are indistinguishable today under either name, and no test tells them apart.

The user does not treat the table as a gate — they said reading it closely enough to catch errors is fiction — and accepts the residue: what the tests do not catch and user testing does not notice does not matter until a second context is shown, at which point finding nearly all of it is cheap. That second context is IMP-114's pad or pinned layer; it does not need a second display.

A source-text allow-list test in `t/` was considered and rejected: STD-002 rules out shape tests, and it breaks whenever a site is added.