ISS-029 introduced a stop channel for `tree-move`: `(values tree stop)` with `nil` when an outcome was taken, else `(:no-subject)`, `(:no-candidate)` or `(:inadmissible CONSTRAINT RULE)`. That shape is only right there because `tree-move` is **pure** — it cannot signal, so a failure must be a value and success can be the unmarked one.

An **effectful** operation has a second channel: `refuse` (`src/model/control.lisp`) signals a `refusal`, the control path answers `:refused` over the socket, and `refuse` answers `nil`. So for these the return value describes *what happened*, not *why not*, and it is answered on every path. `move-window-to-context` is the first (`DEC-269` amends `DEC-255`): `:moved`, `:detached`, `:unchanged`, and `nil` when a refusal changed nothing.

Two consequences a future agent will otherwise get wrong:

- **Truthiness means "not refused", not "it moved".** `:unchanged` is true. A caller that asks "did the window arrive" must test `:moved` (or `:detached`), never truth. The docstring of `move-window-to-context` says this in those words.
- **A partition is not an outcome.** `move-items-to-context` answers the windows that arrived, which is a set, not a keyword; it keeps that shape deliberately (a run can arrive for some and be already held for others).

Refusals that already exist keep signalling; converting them to values is `IMP-125`'s property work, not a licence to add a third convention.

Test support: `warnings-from` (`t/fixtures/wm.lisp`) answers `(values text-of-each-warning what-the-thunk-answered)`, so one call asserts both what an operation said and what it did.