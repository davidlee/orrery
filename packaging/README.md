# Packaging

| File | What it is |
|---|---|
| `archive.py` | writes the release archive |
| `libraries.toml` | the pinned Lisp libraries; its header describes the fields |
| `licences/` | texts for the libraries that ship none |
| `release.lisp` | the ASDF registry of an unpacked release |
| `orrery_session.py` | the login session supervisor, installed as `orrery-session` |

## The release archive

    just release-archive OUTPUT [--revision REV | --tree DIR] [--libraries DIR]

It takes the committed tree of `HEAD` or `REV`, or a plain source tree. It
prints the digest and `OUTPUT`. The same tree gives the same bytes.

Without `--libraries` the library files are kept in
`$XDG_CACHE_HOME/orrery/libraries` (default `~/.cache/...`) and fetched into it
when missing. With it nothing is fetched: each file is there under the last
segment of its URL.

The archive is an uncompressed tar with one top directory:

    orrery-VERSION/       VERSION is :version of system orrery
      orrery.asd src/ ... what the build, the installer and the suites need
      lib/NAME/           each library, patched
      licences/COMPONENT/ every licence text, for the installer to copy

What is taken from the tree is `CONTENTS` in `archive.py`. A file that the build
or a suite reads from anywhere else belongs in that list.

To build from the unpacked archive, load `packaging/release.lisp` in an SBCL
without site or user files, then load system `orrery`.

## Changing a pin

Edit the library's `version`, `url` and `sha256` in `libraries.toml`; take the
files nixpkgs pins. Read the new licence text and update `licence`. Then run
`just package-test`, which builds the release offline. A patch goes in this
directory and is named in the library's `patches`.

## The session supervisor

    orrery-session [--manager PROGRAM]

`PROGRAM` is `orrery-wm` beside `orrery-session` unless given. It gets no
arguments.

The outer mode, which a login runs, starts `river` once and ends it when the
session cannot go on. River runs the supervisor mode (`--supervise SOCKET`) as
its init. That mode publishes the session, runs `PROGRAM`, starts it again
while River lives, and runs the ready hook each time `PROGRAM` is managing.

A restart is immediate and free after exit status 0 when `PROGRAM` had said
both that it was managing and that startup was complete. Every other end is a
failure. A start that is not managing within 30 s is stopped. Retries follow
after 1 s, then 5 s. The session ends at the third failure within 30 s, or the
third start in a row that never managed.

Environment read:

| Variable | Use |
|---|---|
| `PATH` | finds `river`, `dbus-update-activation-environment` and `systemctl` |
| `XDG_RUNTIME_DIR` | required: the private socket, and the default control socket |
| `XDG_CONFIG_HOME` | the hook, `orrery/ready` (default `~/.config`) |
| `XDG_STATE_HOME` | the log, `orrery/session.log` (default `~/.local/state`) |
| `ORRERY_SOCKET` | kept if not empty, else `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock` |
| `ORRERY_HAD_*`, `ORRERY_OLD_*` | saved variables, restored for the hook only |

River is started with `XDG_CURRENT_DESKTOP=orrery:river` and
`XDG_SESSION_TYPE=wayland`. Those two, `WAYLAND_DISPLAY`, `DISPLAY` when set
and `ORRERY_SOCKET` are published to D-Bus activation and, if there is one, the
systemd user manager. At the end they are cleared, unless the user manager
names another display.

Files: the hook (optional, executable) and the log, which also has the output
of River, `PROGRAM` and the hook. The supervisor does not touch control
sockets.

Exit status: 0 when River exited 0 and nothing went wrong; 1 after too many
failures, when the supervisor never answered, when River failed or could not
start, and without `XDG_RUNTIME_DIR`.

Limits:

- One graphical session per account.
- A child gets 2 s after TERM, then KILL, and 2 s more. If it still cannot be
  reaped the session is abandoned.
- `orrery-session` can return before the supervisor has finished clearing. With
  a child that ignores TERM the clearing can come some seconds after the return,
  so a login made at once could have its values emptied.
