# Containment: a failed command or step leaves WM state as it was, and the rest of the sequence runs

## User Impact

When a command fails part-way (a bound key, a socket command, a config
function), the windows, trees, seats and contexts are as they were before the
command started. The session does not show or act on a half-done edit, and
the rest of that manage sequence still runs: windows are reaped and adopted,
the layout is arranged, focus is sent. A chrome surface that fails to destroy
is reported, and the other surfaces are still destroyed.

## Context

RFC-009 (v1 programme) theme A is PRD-001's fourth v1 gate: no
session-ending failure in two weeks of use. A1 (SL-049, stop and restart) is
done; IMP-179 (promotion checks the user's config) is resolved. The user
split the rest of RFC-009's A2 group on 2026-12-23, and chose this part,
containment, as the next slice. River's protocol limits (ISS-031, ISS-049,
ISS-026) are a later slice.

The three items, with what the code shows on 2026-12-23 (read, not probed,
unless marked):

| item | gap | state of the code |
|---|---|---|
| IMP-099 | A command can unwind part-way, and the sequence then publishes the state it left. Example: `detach-from-context` (`src/wm/membership.lisp:327`) removes windows from the cell, then forgets the seats' occurrences; an unwind between the two leaves a seat focused on a window its cell no longer holds (DEC-095). Codex showed the shape with SBCL fault injection on SL-018's container move (RV-078 F-3). | unchanged. Commands are not transactional; SL-018 orders its own steps so each intermediate state is valid. |
| ISS-009 | A serious condition that is not an ERROR (stack overflow, for example) in one mailbox message escapes containment. | partly changed: `drain` (`src/model/mailbox.lisp:42`) now runs one message at a time; an ERROR loses only that message. A non-error serious condition still unwinds `drain` and with it the rest of `manage` (`src/wm/wm.lisp:411`): reap, adopt, reconcile, arrange, send-focus. `:on-stranded` asks river for another sequence for the messages left queued. The condition reaches `skip-event` (`src/river/river.lisp:10`). |
| IMP-040 | Render's and reap's chrome destroy steps run with no handler. | unchanged in substance; the item text is out of date: `raise-tab-bars` is now `raise-operations` / `send-raise-operation` (`src/wm/wm.lisp:846`, called from render at `wm.lisp:1095`). `destroy-unmapped-chrome` (`src/wm/chrome.lisp:201`) empties the list with `shiftf` before it destroys, so one failure strands the rest. `destroy-window-chrome` (`chrome.lisp:211`) has the same shape. |

The containment primitives already in the code:

- `call-contained` / `run-contained` (`src/model/mailbox.lisp:20-32`): an
  ERROR becomes a warning with the condition's text.
- `call-guarded` (`src/wm/restore.lisp:8`): any SERIOUS-CONDITION is
  reported by type only, never by its text, and NIL returned.
- `skip-event` restart around every Wayland dispatch (`src/river/river.lisp`),
  chosen by the session (`src/session/skipping.lisp`) and recorded in the
  error log (`skipped-errors` query).

There are two primitives with different rules for the same job. Whether they
become one is a design question.

Relevant memory: an interactive interrupt and an `sb-ext:timeout` are
SERIOUS-CONDITIONs, not ERRORs (`mem.fact.sbcl.interrupt-is-serious-condition`):
a handler that contains them is right for containment and wrong where it
judges its input. A test that only checks "nothing was sent" can pass while
every press signals (`mem.test.a-manage-sequence-swallows-what-escapes`).

Governing: ADR-002 (the WM thread owns all state; others reach it by
mailbox), ADR-003 (pure decisions below, thin appliers above; a restart's
name lives at or below L1). Related decisions: DEC-009 (a pressed binding is
queued on the mailbox and runs, contained, in the next manage sequence),
DEC-085 (minted ids only grow), DEC-095. Related resolved risks: RSK-003
(runaway recursive rule), RSK-004 (nothing chooses `skip-event` with the
debugger disabled). STD-002, STD-003 and STD-004 shape the tests.

## Scope & Objectives

1. **A command is atomic over WM state (IMP-099).** A command that unwinds
   leaves the WM's cells, seats, context list and contexts as they were
   before it started, and the sequence publishes that state. The style and
   keymaps set through SET-STYLE and UPDATE-KEYMAP are restored with them
   (their global values, DEC-445 item 4). The boundary is
   where user-reachable work is dispatched, one scope per unit: a mailbox
   message posted by a command or config, a key-binding or bar press, a
   cross-thread `call-in-wm`, a claim callback, and a drag's drop (DEC-441).
   What river has already been sent cannot be taken back: a unit holds close,
   op_start, mailbox posts and the stop and exit latches until it commits;
   `spawn` stays immediate (DEC-446).
2. **A serious condition in one message costs only that message (ISS-009).**
   The rest of the batch and the rest of the manage sequence run. The failure
   is reported once, through the error log, with a backtrace of frame names
   (DEC-442, DEC-444).
3. **Render's and reap's chrome steps are contained (IMP-040).** A surface
   that fails to destroy is reported; every other surface is still
   destroyed; a surface not yet destroyed is not lost from the WM's lists,
   and a later render finishes it. Each operation of render's raise list is
   contained on its own (DEC-448).
4. **One containment rule.** `call-contained` and `call-guarded` become one
   primitive that stops any serious condition; handlers that judge their
   input keep narrower types (DEC-442, DEC-444).
5. **An ADR:** "A command is a transaction over WM state", proposed in the
   design and accepted by the user by name (DEC-449).

## Non-Goals

- River's protocol limits: ISS-031, ISS-049, ISS-026 (a later RFC-009 theme A
  slice).
- Undo or redo for the user. Rollback here is only for a command that fails.
- Taking back requests already sent to river.
- Stop and restart (SL-049, done), and errors in the config's load (IMP-179,
  resolved).
- A watchdog for a command that runs forever. An interrupt from the REPL is
  a serious condition and is in scope only in how it is contained.
- Containment of each manage step as its own unit (DEC-447; offered as a
  follow-up). A persistent fault in a non-message step still skips the rest
  of every sequence, logged each time.
- Rollback of river's own input handlers (drag steps, clicks, modifier
  changes, the lock), apart from a drag's drop; they are contained and keep
  their ordered steps (DEC-441).
- Rollback of a command whose failure config code catches and goes past
  (DEC-441).
- RSK-006, chrome create and draw cleanup that fails part-way (DEC-448).

## Process

The user chose an adversarial design (2026-12-23): two agents, one Opus and
one GPT, argue the design over postal (the agents' message service); the user
sets them up and watches, and steps in as needed. The design run records
their result through the usual design verbs; the user's design acceptance is
still the user's act.

## Verification intent

- Fault injection: replace a step of a real command with one that signals,
  before and after each of its writes, and check by independent behaviour
  (not the published snapshot alone) that the state is as before the
  command, with a positive control (DEC-450).
- ISS-009: a message that overflows the stack, then a message after it in the
  same batch: the second runs, and the sequence arranges and sends focus.
  Proven in one sequence at unit level; the river test drops the retry loop
  in `t/fixtures/config-homes/overflow/orrery/init.lisp` that works around
  it.
- IMP-040: a destroy that signals for one surface; the others are destroyed
  and the failing one is still listed.
- Unit tests at L1 where the state is a value; a river test only for what a
  unit test cannot show (STD-005).

## Summary

Make every failure inside a manage sequence local: a command that fails is
undone, a message that fails costs only itself, a chrome step that fails
costs only its surface.

## Follow-Ups
