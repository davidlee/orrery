# REV REV-073 — The installed session: SPEC-011, the lock in SPEC-001, and a session that fails

## Rationale

IMP-272, from RV-320 F-8: SL-057 added a session supervisor, a saved image and a lock that no
spec covers. SPEC-011 is new and covers the first two. This revision changes the accepted
texts around it.

PRD-001 is the product intent that SPEC-011 realises (REQ-003, orrery as the session's window
manager). It does not yet allow what the user decided in DEC-512: after repeated failures the
session ends, and every window closes. § Principles says that a bug in orrery "must not close
windows or end the session", and REQ-003 says that a new orrery always takes over.

## Changes

### PRD-001 § Principles

Before:

> - **Failure pauses; it never destroys.** A bug in user code or in orrery may
>   stop a command, but must not close windows or end the session.

After:

> - **Failure pauses; it never destroys.** A bug in user code or in orrery may
>   stop a command, but must not close windows or end the session. The one exception is an
>   installed orrery that keeps failing as it starts or soon after: with no window manager
>   the user can do nothing with the windows, so the session ends (DEC-512).

### REQ-003, third criterion

Before:

> If orrery exits, the session recovers without a manual step: a new orrery takes over the running river session.

After:

> If orrery exits, the session recovers without a manual step: a new orrery takes over the running river session. An installed orrery that keeps failing gives the login screen back instead, and a log says why (DEC-512).

### SPEC-001 § source anchors (three added)

`src/model/lock.lisp` (`orrery.model`), `src/session/lock.lisp` and
`src/session/reports.lisp` (`orrery.session`).

### SPEC-001 § Startup and shutdown

Before:

> Whoever runs the
> session reads both lines from orrery's stderr.

After:

> Whoever runs the
> session reads both lines from orrery's stderr; SPEC-011 § What counts as a failure says
> what the installed session's supervisor makes of them and of the exit status.

### SPEC-001 § What the user is told, and the lock (new, before § Source boundaries)

> ## What the user is told, and the lock
>
> **Reports.** `report-to-user` (`src/session/reports.lisp`) says one line on stderr and on
> screen, from any thread. On screen it is a notification from noctalia. When noctalia is
> missing, fails or does not answer within 1 s, it is orrery's own message (SPEC-010
> § Orrery's own message). It waits for nothing and signals nothing. A unit that fails
> after it does not take it back (ADR-006).
>
> **The lock.** Orrery asks another program to lock the session, and only river's
> `session_locked` says that it is locked. A locker's own success proves nothing. One
> attempt at most is pending, and it has up to two phases of 2 s each (DEC-514):
>
> 1. noctalia is asked to lock. The phase ends when noctalia fails or its time is up.
> 2. swaylock is started, once. When its time is up the user is told "Lock unconfirmed".
>
> Without noctalia the attempt begins with the second phase. When swaylock is due and
> missing, the user is told at once that the screen is still unlocked. Both messages are
> orrery's own, since noctalia has just failed.
>
> `lock-attempt-after` (`src/model/lock.lisp`) decides each step as a pure function of the
> attempt and an event. The WM thread applies it: at the press, at `session_locked`, at the
> phase's deadline (`call-at`, § The wake service) and when a thread that watches noctalia
> posts its failure. A lock ends the attempt as the event arrives. Each phase is an object
> of its own, so a late timer or reply for an earlier one changes nothing. An attempt is
> not undone by a unit that fails after the press (ADR-006).

### SPEC-001 § Verification (one row added)

> | The lock's phases, stale timers and messages; one locker after a silent noctalia | `t/lock.lisp`, `t/lock-headless.lisp` |

### SPEC-007

Before:

> Orrery comprises the WM process (SPEC-001), an independently

After:

> Orrery comprises the WM process (SPEC-001), the installed session that runs it (SPEC-011), an independently

In the diagram, two lines added:

> login[Login screen] --> session[Installed session]
> session -->|starts and restarts| wm

and after "SPEC-001 governs the WM process, its runtime, protocols and components.":

> SPEC-011 governs the installed session: the supervisor that runs river and restarts the WM process, the saved image and the installed files.

### DEC-510 (dated amendment, not a row: a decision is amended in its body)

> ## Amendment 2026-12-30 (IMP-272)
>
> "In CI" means the gate: the comparison is the recipe `just protocol-drift`. The repository
> has no CI service.

## Approval

The user approved this wording on 2026-12-30 (reply "yes").
