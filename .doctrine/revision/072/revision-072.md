# REV REV-072 — The ready lines are written whole (RSK-016)

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SPEC-001 names a known fault: another thread's output can garble a line that whoever runs
the session acts on. RSK-016's repair (`write-session-line`, `src/session/main.lisp`) ends
it. The user agreed to this change with the repair's sketch, 2026-12-30.

## Changes

### SPEC-001 § Startup and shutdown

Before:

> session reads both lines from orrery's stderr. Another thread's output can garble one
> (RSK-016).

After:

> session reads both lines from orrery's stderr. Each is one write to the descriptor,
> starting and ending with a newline, so no other thread's output can garble it.
