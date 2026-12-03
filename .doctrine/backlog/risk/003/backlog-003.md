# RSK-003: A runaway recursive rule (stack exhaustion) escapes error containment and can end the session

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-42.

`EVALUATE-OR-WARN` (src/wm/wm.lisp) and `RUN-CONTAINED`
(src/model/mailbox.lisp) handle `ERROR`. A live-redefined rule that recurses
without bound signals stack exhaustion, a `STORAGE-CONDITION`, which reaches
the WM thread's debugger. The plan is emptied first and `skip-event` is
available, so state stays consistent, but with the debugger disabled the
session ends. Options: handle `SERIOUS-CONDITION` (SBCL recovers from control
stack exhaustion) at both containment points, or document the limit for rule
authors. Weigh with IMP-024 (rule-failure diagnostics).
