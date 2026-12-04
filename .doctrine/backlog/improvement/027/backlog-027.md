# IMP-027: Export not-running and no-answer from the facade

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`not-running` and `no-answer` are conditions a REPL user meets (for
example from `call-in-wm` when the WM is not running or does not answer),
yet the `orrery` facade does not export them, so handling them needs a
package-qualified internal name. Raised at SL-003 PHASE-10 verification
(slice notes); deferred out of SL-003's refactor scope.

Done when: the facade exports both, t/layers.lisp's export list follows,
and the README's REPL section names them where it shows `call-in-wm`.
