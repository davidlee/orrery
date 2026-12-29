# IMP-274: Notice an installed orrery that hangs after it has started managing

The session supervisor (`packaging/orrery_session.py`, SPEC-011) has one deadline: orrery must
say that it is managing within 30 s of its start. After that it watches only for the process
to end. If the WM thread then hangs, for example in a loop in the user's code, nothing
restarts orrery. River's sequences go unanswered, and the user has to kill orrery from a
console.

Found while writing SPEC-011 (§ Concerns), by reading the code. It has not been seen to happen.
QUE-001 (how a session survives a crash) deferred a watchdog in its answer, part 4.

## What a design has to settle

- **How a hang is told from an idle orrery.** With nothing to do the WM thread is silent for
  hours, so silence proves nothing. Something has to ask for an answer. River may also
  withhold sequences for reasons of its own (ISS-072).
- **How long is too long.** A command may be slow, and a developer may have paused the WM
  thread from a REPL on purpose. A false alarm restarts a working orrery.
- **What follows.** Inference: stopping orrery as at a missed start would do. It gets TERM,
  then KILL 2 s later, the end counts as a failure (DEC-512), and the restart state brings
  the arrangement back (SPEC-004).
- **Whether it is worth it.** A simpler step is a documented way to restart by hand:
  `docs/session.md` says how to reach a console, but not what to do there about a hang.

When this is resolved, update SPEC-011 § Concerns.
