# ISS-009: A serious condition in one mailbox thunk drops the rest of the batch

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From RV-045 F-1 (code review of branch `session-wm`, IMP-005).

`run-contained` (src/model/mailbox.lisp) handles only ERROR. `manage`
(src/wm/wm.lisp) runs the whole mailbox batch through it, and bound commands
reach the mailbox as posted thunks. A STORAGE-CONDITION (stack overflow) in one
thunk escapes, the session hook skips the whole manage_start event, and with it:

- the other thunks in the batch: a `call-in-wm` answers NO-ANSWER after its
  timeout (seen in t/session-script.lisp, which retries around it); other key
  presses are lost silently (inference);
- the sequence's reap/adopt/reconcile/arrange steps, until river starts another
  sequence (inference).

It also splits reporting: an ERROR in a bound command is a warning on stderr;
an overflow in the same command is a skipped event in `orrery:recent-errors`.

Options: widen `run-contained` to SERIOUS-CONDITION; or give each thunk its own
skip restart so the session hook records it (with backtrace) and skips only
that thunk. The restart's name must live at or below L1 (ADR-003), not in
orrery.river. Either way, drop the retry loop in the e2e test.
