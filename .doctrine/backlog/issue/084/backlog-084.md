# ISS-084: A break or a non-serious error in a contained step skips the whole event

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Found (2026-12-26, SL-056 PHASE-04)

`call-contained` (`src/model/contain.lisp`), the one way to run a step whose
failure must not fail its caller, handles only a `serious-condition`. Two things
pass it by and enter the debugger: `(break)`, and `error` of a condition with no
serious parent. On the WM thread the session's debugger hook then skips the whole
event, so the steps after the failed one do not run and the failure is not
reported as that step's.

A review of the classifiers' guard found it. SL-056 closed it for classifiers
only: `run-classifier` (`src/wm/classifiers.lisp`) binds
`sb-ext:*invoke-debugger-hook*` to `fail-at-debugger`, which signals an ordinary
error instead. The other callers of `call-contained` are open to it by reading
the code; none was tried.

## Direction (a sketch, not agreed)

Move the binding into `call-contained`, and drop `fail-at-debugger` from
`classifiers.lisp`. The cost to weigh: `(break)` would then open no debugger in
any contained step, at the REPL included.
