# Review RV-045 — code-review of IMP-005

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Subject: branch `session-wm` (worktree `.worktrees/session-wm`), code delta
`4a74dce..session-wm` over src/, t/, scripts/, README.md, orrery.asd (530
lines; commits b3eb258, 774737e, bb3e2a4, d568737). The handover's base
`cf46dc6` is older than the branch point and drags in SL-008/SL-009 work, so
it was not used.

Lines of attack:
- QUE-001 invariant: the session WM thread never waits in a debugger. Check
  every path to the debugger on the WM thread, including failures inside the
  hook itself and in `run`'s cleanups after `end-wm-thread` aborts.
- ADR-002: other threads reach WM state only through the mailbox; the init
  file runs on the main thread against a live WM.
- ADR-003 layering: skipping.lisp (L4) against skip-event (L3), mailbox (L1).
- Consistency of containment: `call-in-wm` (serious-condition),
  `run-contained` (error), the event-level hook.
- Docs and comments against behaviour after d568737.
- Tests: do the e2e and unit tests pin the risks (RSK-003/004, slynk global
  hook, river death), and are they maintainable (STD-002, STD-003)?

