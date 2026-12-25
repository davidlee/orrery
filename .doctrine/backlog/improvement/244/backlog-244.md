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
