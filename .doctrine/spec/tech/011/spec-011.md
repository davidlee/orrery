# SPEC-011: The installed session

A user who installs orrery picks it on the login screen. What then runs is two programs of
orrery's and river between them:

- **the supervisor**, `orrery-session`: a Python program that starts river, keeps an orrery
  running in it and ends the session;
- **the image**, `orrery-wm`: orrery, its Lisp libraries and the SBCL runtime saved as one
  executable. Once started it is the WM process of SPEC-001.

```mermaid
flowchart TD
  Login[Login screen] -->|starts| Outer[orrery-session, outer mode]
  Outer -->|starts once| River[river]
  River -->|init command| Sup[orrery-session, supervisor mode]
  Sup -->|starts, and again when it ends| WM[orrery-wm]
  Sup -->|starts at each managing line| Hook[the user's ready hook]
  Sup ---|private socket| Outer
```

The user's windows are river's clients, so they live as long as river does, however often
orrery ends. The supervisor decides how long that is.

## Boundary

| Subject | Where |
|---|---|
| What orrery does once it runs, and when it prints its two ready lines | SPEC-001 § Startup and shutdown |
| What a restart brings back | SPEC-004 |
| The noctalia plugins that a package installs | SPEC-009 |
| How a release is made: the pins, the archive, the protocol XML, the Arch and Nix recipes | `packaging/README.md`; DEC-509, DEC-510, DEC-516 |
| How a user installs, runs and mends a session | `README.md`, `docs/session.md` |

A checkout has none of this. There, river's init is a loop around `scripts/session`, with
no limit on failures, no hook and nothing published (`docs/session.md`).

## The supervisor

### Two modes, one connection

One program runs in two modes. The *outer* mode is what the login starts. It starts river
once, with the *supervisor* mode as river's init command, and waits. It alone ends river.
The supervisor starts everything else.

They share one connection, on a Unix socket in a private directory under
`XDG_RUNTIME_DIR`. The supervisor says two things on it, each a line:

| Said | Means |
|---|---|
| `hello` | the supervisor is up |
| `exhaust` | orrery has failed too often: end the session |

The outer mode says nothing. For either side the end of the connection is an order to shut
down, so a side that is killed needs no last words.

The outer mode ends river when it is told to stop (TERM, HUP or INT), when it hears
`exhaust`, when the connection ends, and when no `hello` has come within 30 s of starting
river. When river ends by itself, for example by `exit-session`, there is nothing left to
end.

### What counts as a failure

The supervisor learns how orrery is doing from its exit status and from two lines on its
stderr. SPEC-001 § Startup and shutdown says when orrery prints them and exits 0.

| Seen | The supervisor |
|---|---|
| `orrery: managing …` | takes orrery as *ready*: ends its deadline, forgets earlier starts that never got this far, and runs the hook |
| `orrery: startup-complete` | takes it that the init file is done |
| exit status 0 after both lines | starts orrery again at once. This is a restart the user asked for, and it is free. |
| any other end | counts a failure |
| not ready within 30 s | stops orrery, which counts as a failure |

The time the init file takes has no deadline: the managing line does not wait for it. The two
run at once, so the init file can finish, or stop orrery, before that line. An init file that
stops orrery each time is caught, because `startup-complete` never comes.

The next start follows 1 s after a first failure and 5 s after a second. The session ends at
the third failure within 30 s, or the third start in a row that was never ready, whatever
the time between them (DEC-512). The first limit catches a crash that comes back; the second
catches starts that hang for longer than 30 s in all. `after_failure` decides this as a pure
function of the history.

A line counts only for the orrery that printed it, and not once that orrery is being
stopped. What an ended orrery left in its pipe is read before its end is judged.

**Ending the session closes every window.** It is deliberate: river without a window manager
takes no key, and the user could do nothing but switch to a console (DEC-512).

### Every wait is bounded

Both modes are one loop: read what is ready, a bounded chunk at a time, then act on the
clock. Output cannot delay a timer, and a pipe held open by a grandchild cannot hide that a
child ended.

A child is stopped by TERM, and after 2 s by KILL. If it still cannot be reaped 2 s later the
session is abandoned, which is a failure. No child is started before the one it replaces is
reaped. A shutdown takes precedence over a retry.

The programs that publish and clear run to their end, outside the loop, with 2 s each.

### The exit status

0 when river exited 0 and nothing went wrong, else 2. Never 1: the display manager SDDM takes
1 for a failed login, and leaves a black screen in place of its greeter (DEC-512).

### What the session publishes

A program that D-Bus or the systemd user manager starts, such as a desktop portal, is not a
child of the session and inherits nothing from it. So before it starts orrery the
supervisor publishes `WAYLAND_DISPLAY`, `DISPLAY` when there is one, `XDG_CURRENT_DESKTOP`,
`XDG_SESSION_TYPE` and `ORRERY_SOCKET` to both (DEC-513). A service that is missing is logged
and changes nothing else.

At the end it takes them back: emptied in D-Bus, which cannot unset, and unset in the user
manager. When the user manager names another display by then, another session has published
since, and its values are left alone.

`ORRERY_SOCKET` keeps the user's value, or is the path that `bin/orrery` would work out. To
publish it does not promise that anything listens there. The supervisor never touches the
socket: orrery removes a stale one itself (SPEC-001 § Control interface).

### The ready hook

`$XDG_CONFIG_HOME/orrery/ready`, when it exists, runs each time orrery is ready, so after
each restart too. It is for what needs a window manager to be there first, such as a bar.

The last run is stopped and reaped before the next starts, and at the end of the session.
Only that one process is stopped. What it left in the background is the user's to look
after. A hook that cannot run or fails is logged, and orrery goes on.

The hook gets the user's environment, not the supervisor's, by the private pairs of
SPEC-001 § Startup and shutdown. The format has two readers: `client_environment` here and
`client-environment-words` in `src/session/client-environment.lisp`, whose header defines it.

### The log

River, orrery and the hook write to `$XDG_STATE_HOME/orrery/session.log`, and the supervisor
adds each start, end and retry. A log that cannot be opened or written never stops the
session.

## The image

A saved image is a Lisp heap from another machine and another time. It resumes where the
build stopped, with everything that loading orrery computed. The rule is that a start from
the image is a fresh checkout's start, so whatever belongs to the machine, the user or the
moment is made anew.

`start` (`packaging/image.lisp`) does it in this order, then calls `run-session`, which a
checkout also calls (SPEC-001):

1. disables the debugger, restores UIOP's state and seeds a new random state;
2. sets how much is allocated between garbage collections;
3. works out the project registry's paths from the user's home;
4. opens the C libraries. One that is missing is named on stderr, and the process exits
   with status 1;
5. rebuilds the Wayland interface structures, whose saved addresses point into the
   builder's memory.

A new global that holds a path, an address, an open file or anything of the environment
when orrery loads needs a step here, or must be computed when it is used.

The build leaves out what cannot be carried over:

- The C libraries are closed before the save. SBCL would otherwise open them itself at the
  start, before step 4 could report one that is missing.
- The build's registry of Lisp systems is forgotten, so that ASDF finds the user's own.
- Each definition names its source file where the package installs it, for an editor's
  jump to a definition (DEC-508).

**Live changes.** The image compiles Lisp, so the init file and a REPL can redefine what is
in it. The systems it holds are registered as immutable: a user's system that needs a newer
version of one gets an error, and does not replace a library under the running window manager
(DEC-511). The SBCL modules that SLY needs are in the image, since the user may have no SBCL.

**It must never be stripped.** The heap is appended to the SBCL runtime. Without it the file
still runs, as a bare Lisp prompt that reports success. So `check-image`, the last step of
the build, judges an executable by what it says to `--version` and not by its exit status.

## What is installed

`packaging/install` is the one list of what a package holds, and both the Arch and the Nix
package run it on the same release archive (DEC-516). `packaging/README.md` § The installer
has the table. A package adds its dependencies and wrappers, and no file of its own.
`compare_packages.py` compares two installed packages and names each file that only one has.

- The session entry runs the `orrery-session` of its own package, by its full path, and
  `orrery-session` runs the `orrery-wm` beside it. An upgrade cannot mix two versions.
- A wrapper that changes a variable saves the user's value first (SPEC-001 § Startup and
  shutdown).
- Nothing at run time reads the installed sources. They are for an editor. To change
  orrery's source and restart into it takes a checkout.

## Verification

| Contract | Where to check |
|---|---|
| The retry limits and delays | `Decision`, `Restarting` in `t/packaging/test_orrery_session.py` |
| Bounded stops, deadlines, a session that ends whatever dies first | `Bounded`, `Ending`, `Deadlines`, the same file |
| The hook, the published variables, the log | `Hook`, `Environment`, `Logging`, the same file |
| The same faults with the installed programs, a real river and the shipped timings | `t/packaging/test_installed_session.py` |
| The image in another home, its environment, redefinition, a missing library, a stripped file | `t/packaging/test_image.py` |
| The ready lines, each one write | `t/init-file.lisp` |
| The files, their modes, the wrappers, two packages alike | `t/packaging/test_packages.py` |
| Login, a return to the login screen, an editor's jump to source | by hand in the Arch guest: `scripts/arch-guest`, SL-057's `evidence.md` |

## Decisions

- Who ends the session, the limits and the exit status: DEC-512.
- The published variables and the hook: DEC-513.
- The image's modules, libraries and live changes: DEC-511.
- The installed sources, examples and first login: DEC-508.
- One archive and one installer for both packages: DEC-509, DEC-516.

This spec is a container beside SPEC-001, not a component of it: the supervisor is a process
of its own, in another language, and outlives every orrery it starts.

## Concerns

- **One graphical session per account.** D-Bus and the user manager have one set of
  variables for each account. Two sessions would overwrite each other's.
- **`orrery-session` can return before the clearing is done.** It waits for river, not for
  the supervisor. After a slow end, a login made at once could have its variables emptied.
- **An orrery started right after a killed one can be refused by river** (RSK-013). It then
  counts as a failure, and the retry a second later is expected to succeed.
- **The log is never shortened** (IMP-269).
- **A hung orrery that had said it was managing is not noticed.** Readiness is the only
  deadline. River stays up, and the user must end the session from a console (IMP-274).
