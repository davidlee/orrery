# IMP-244: A window can be named by the process it belongs to: a program in a terminal cannot say which window it is in

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-25 from RFC-011 and zmux IMP-021.

zmux's `zmx-state` writes `zmux/project` and `zmux/state` to the window
tagged `zmx/session=NAME`. Only orrery's session picker writes that tag
(`visit-zmx-session`, `attach-zmx-session` in the user's config). A session
started any other way, such as `zmux` run inside a terminal that is already
open, has an untagged window: every harness report finds no window and writes
nothing. Observed live: of two windows on session `emacs.4`, the
picker-opened one held all three keys and the older one held none.

The cause is orrery's. A window designator is an id or one `KEY=VALUE`
attribute (DEC-456). A program inside a terminal knows neither.

What orrery already has:

- `window-pid` (`src/wm/wm.lisp`), set from river's `unreliable_pid` event
  (`src/river/river.lisp:133`). River calls it racy through pid reuse, and
  several windows may share one pid.
- `descends-from-p` and `proc-parent` (`src/model/process.lisp`,
  `src/session/session.lisp:424`), which SL-052 uses to match a spawned
  process to its window.

Neither is reachable from outside: the `windows` query serves no pid and no
designator reads one.

Wanted: a designator that names the window whose client process is an
ancestor of a given pid, so that a program can address "the window I am in"
by passing its own pid. Sketch of the forms, none agreed:

- `pid=N`, exact match on `window-pid`. The caller walks up to the terminal
  itself.
- `process=N`, the window whose pid is N or an ancestor of N. Orrery walks,
  reusing `descends-from-p`. The caller passes `$$`.

Either should also be a field of the `windows` query.

With it, `zmx-state` can tag its own window on the first report, and the
title reading left in the config's `zmx-window-sessions` can go.

Limits to settle:

- Several windows on one pid (a terminal in single-instance mode). DEC-456
  says a designator names exactly one window; refuse, as for attributes.
- A zmx session is a daemon: the shell inside it descends from the zmx
  server, not from the terminal. The process that does descend from the
  terminal is `zmx attach`. So the hook's own pid will not reach the window;
  zmux must find the attached client's pid. Not checked whether zmx exposes
  it.
- Jails: a jailed harness relays to the host (flakes IMP-070) and its pids
  are in another namespace.
- pid reuse. This writes attributes, which is not security sensitive, but a
  wrong window could be tagged.

Related: IMP-243 (spawn cannot act after adoption), IMP-242 (write to every
matching window), ISS-082.

## Prototype (2026-12-25)

In the user's `integrations.lisp`, recorded in RFC-013: the windows that show
a zmx session are read from the process table (a `zmx attach NAME` process
whose ancestry holds the window's pid), and `set-zmx-session-attributes`
writes to each. Checked against the deployed build with real pids from the
host; not yet run in the live session.

It corrects the limit stated above: zmx does not expose a session's client
pids, but the clients are `zmx attach NAME` processes, so they can be found
by their arguments.

Gaps it marks: `proc-parent` is internal; each call reads the whole process
table (25 ms) on the WM thread.

## Shape agreed (2026-12-26)

The user agreed to RFC-013's split (its "Positions taken", questions 7, 3, 6,
5 and 1). For this item:

- `process=N`: the window whose pid is N or an ancestor of N. Orrery walks
  one ancestry, reusing `descends-from-p`. Several windows on one pid, or
  none, are refused (DEC-456). `pid=N` is not needed.
- The `windows` query serves each window's pid.
- Nothing else. zmux finds a session's client pids, writes `zmx/session`
  with its other keys to each, and runs the sweep from the query. Orrery
  parses no `zmx attach` arguments and keeps no table of processes.

Then zmux needs an item of its own to take over `zmx-clients`, the write and
the sweep from the config's prototype.

Not settled here: jails (RFC-013 question 8).

## Built (2026-12-26)

- `process=PID` is a window designator (`parse-process-designator`,
  `src/model/control.lisp`). It resolves through `windows-of-process`
  (`src/wm/wm.lisp`) to the windows on the nearest pid of the process's
  ancestry that has any. Nearest matters: a terminal started from a terminal's
  shell descends from the first terminal too. None, or several on that pid,
  are refused (`the-one-window`, shared with the attribute designator).
- `process-ancestry` (`src/model/process.lisp`) is new, and `descends-from-p`
  is now written on it. One call reads one `/proc/PID/stat` for each ancestor.
- `proc-parent` is exported from `orrery.session` for the commands layer. It
  is still not on the facade (ISS-082).
- `pid` is a field of the `windows` and `orphans` queries. One test requires
  the state feed's window item to have the query's fields, so the feed's
  window carries `pid` too (`live-window-facts`). A change of pid alone sends
  no event, as for the size.
- `process=N` with N a positive integer no longer reads an attribute named
  `process`; any other value still does. An unprefixed key is orrery's own
  (DEC-490).
- Documented in `docs/control-socket.md`.

Checked: unit tests and lint (0 warnings). In the agent's sandbox seven checks
of the `project-files` tests fail, because the sandbox intercepts `rm`; they
do not touch this change. Not checked: the integration suite, and a live
window, which needs the build promoted.

Left: zmux takes over the prototype's finding of clients, write and sweep
(zmux backlog), then the config's `zmx-clients` and
`set-zmx-session-attributes` go.

## Live (2026-12-26)

Promoted by the user. `set-window-attributes process=PID '{}'` succeeds for a
`zmx attach` client and is refused for pid 1; every window of the `windows`
query has a `pid`. zmux IMP-023 writes through it. The config's prototype is
replaced by readers of the tag (RFC-013, "After the build").
