# RSK-003: A runaway recursive rule (stack exhaustion) escapes error containment and can end the session

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-42.

`EVALUATE-CELL` (src/wm/cell.lisp) and `RUN-CONTAINED`
(src/model/mailbox.lisp) handle `ERROR`. A live-redefined rule that recurses
without bound signals stack exhaustion, a `STORAGE-CONDITION`, which reaches
the WM thread's debugger. The plan is emptied first and `skip-event` is
available, so state stays consistent, but with the debugger disabled the
session ends. Options: handle `SERIOUS-CONDITION` (SBCL recovers from control
stack exhaustion) at both containment points, or document the limit for rule
authors. Weigh with IMP-024 (rule-failure diagnostics).

## Resolution (2026-12-06): mitigated, by IMP-005

Closed at the user's request. As the session WM (`orrery:main`), the WM
thread binds the session debugger hook (src/session/skipping.lisp): a stack
exhaustion with SKIP-EVENT in reach, such as a runaway rule in a manage
sequence or an overflowing bound command, is recorded in
`orrery:recent-errors`, reported on stderr, and its event skipped. The
session goes on. `call-in-wm` returns the condition to its caller.
Evidence: unit test `skips-stack-exhaustion` (t/skipping.lisp), e2e
`session-script-starts-orrery-then-loads-the-init-file` (stack overflow in
the session's own process, under a global hook set as slynk sets it), and
the live check (Super+F11 three times, session kept running).

Residual, accepted:
- `evaluate-cell` and `run-contained` still handle only ERROR, so an
  overflow skips its whole event rather than one rule or thunk: ISS-009.
- A developer's REPL session (`orrery:start`, not `main`) still gets the
  debugger, by design.

## Note 2026-12-24 (SL-051 reconcile, REV-056): residual retired

SL-051 retires this risk's residual (ISS-009): every containment point now
stops any serious condition (DEC-442), so a stack exhaustion costs only its
message, and the rest of the sequence runs in the same sequence.
