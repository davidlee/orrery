# Running orrery as your window manager

## Starting it

### Installed

Choose Orrery at the login screen, or run `orrery-session` at a console. The
[README](../README.md#install) has the installation.

`orrery-session` starts river, which runs orrery and starts it again whenever it ends.
Your windows belong to river, so they stay open meanwhile, and orrery
[puts them back where they were](#what-survives-a-restart).

```
login screen ─► orrery-session ─► river ─► orrery-session ─┬─► orrery-wm, the window manager
                                           (supervising)   └─► ~/.config/orrery/ready, if there
```

It assumes that your account has one graphical session at a time. Two would overwrite
each other's [published variables](#what-the-session-publishes).

#### Keyboard and monitors

Orrery has no settings for these.

- river takes the keyboard layout from the variable `XKB_DEFAULT_LAYOUT`, which must be set
  before you log in: `XKB_DEFAULT_LAYOUT=de` in `/etc/environment` on Arch, or
  `environment.sessionVariables.XKB_DEFAULT_LAYOUT = "de";` on NixOS.
- For the resolution, scale and position of monitors, use a tool such as `wlr-randr` or
  `kanshi`. [Several displays](outputs.md) says what orrery does with them.

### From a checkout

river runs one init command. Make that command a loop around orrery's session
script, run with an SBCL that can find orrery's Lisp libraries (the flake's
dev shell provides one; [without Nix](projects.md#getting-the-libraries), note that
`bordeaux-threads` is among them):

```sh
river -c 'while true; do /path/to/orrery/scripts/session; sleep 1; done'
```

Don't skip the loop. If orrery exits without it, river carries on with no
window manager and no key does anything. With it, a new orrery starts within a
second. The loop has no limit on failures, publishes nothing and runs no ready hook:
those belong to the installed `orrery-session`.

Rebuilding orrery from edited source is a checkout's work. An installed orrery is one
saved Lisp image, and its source files are there to read.

## Restarting and logging out

| do this | and |
|---|---|
| press Super+Ctrl+Shift+F12, or run `orrery quit` | orrery restarts, and your windows stay |
| call `(orrery:stop)` from Lisp | the same |
| run `orrery exit-session` | the session ends, with every program in it |

`exit-session` has no key. noctalia's session panel, Ctrl+Alt+Delete, can also log you out.

A restart loads your [init file](#the-init-file) afresh and undoes whatever you changed
from the REPL. In a checkout it also runs the source as it is now. You need that now and
then, because some changes (a struct's layout, most often) can't be loaded into a running
image.

### When orrery keeps failing

An installed orrery that you restart in one of the first two ways, once its init file has
loaded, starts again at once, as often as you like. Any other end is a failure: a crash, a
kill, or a stop before the init file is done. So is a start that hasn't taken charge of
river within 30 seconds, which is stopped. The time your init file takes doesn't count.

Orrery starts again 1 second after a failure. After a second one within 30 seconds, or a
second start in a row that never took charge of river, it waits 5. The session ends at

- the third failure within 30 seconds, or
- the third start in a row that never took charge of river.

**That closes every program**, and returns you to the login screen. [The log](#the-log) says
what failed. If your init file is the cause, switch to a console with Ctrl+Alt+F3 (river's
own key), log in and move the file away.

### Stopping it from Lisp

`(orrery:stop)` waits for the window manager thread to end, for `:timeout`
seconds in all (5 by default): one deadline covers asking and waiting. It
answers:

- `nil`, when orrery was not running;
- `:stopped`, when the thread ended within the deadline;
- `:exiting`, when the deadline passed and orrery is the session's window manager: the
  process then exits, which ends the thread. This is the last resort. The exit goes
  through the session's own cleanup, which saves the state, stops the control
  socket and tells event streams `stopping`. The exit code is 1, so an installed orrery
  counts it as a failure and starts again;
- otherwise it writes one line to `*error-output*` and signals
  `still-running`. The thread is still running and still holds river's one
  window manager binding, so a new orrery cannot start. `*wm*` stays set, so
  you can still reach it. Over the control socket the call answers `failed`.

Called from a command, on the window manager thread, `stop` asks and returns at
once.

SIGTERM ends orrery the same way, with the same cleanup. Once one SIGTERM is
being handled, or the cleanup has begun, further ones are ignored, so a second
signal cannot cut the cleanup short.

## The log

An installed session writes `~/.local/state/orrery/session.log` (or `orrery/session.log`
under `$XDG_STATE_HOME`): what river, orrery and the ready hook print, and each start, end
and retry. Every session adds to the same file, and nothing shortens it. Delete it when you
like, best before you log in.

In a checkout orrery writes to river's standard error, which you can redirect where you
start river.

On a river without wheel bindings, which includes river 0.5, each start of orrery logs one
warning, with 12 bindings if you haven't changed them:

```
WARNING:
   orrery: river offers no river_axis_bindings_v1, so these wheel bindings are left out: …
```

It is harmless: every other key works. `unbind` the wheel keys in your init file to silence
it.

## The ready hook

`~/.config/orrery/ready` (or `orrery/ready` under `$XDG_CONFIG_HOME`) is a program of yours
that an installed session runs each time orrery takes charge of river: at login, and after
every restart. It's the place to start a bar: river closes one that appears while orrery isn't
running.

The [example](../README.md#copy-the-examples) is a shell script that ends in `exec noctalia`.

- It must be executable (`chmod +x`) and start with a `#!` line, such as `#!/bin/sh`.
  Otherwise it doesn't run, and the log says `cannot start hook`.
- Its output goes to [the log](#the-log).
- Before it runs again, and at logout, the previous run is told to stop, and killed after 2
  seconds. Only the hook's own process is stopped, which is why the example uses `exec`:
  noctalia then is that process.
- A program that it starts in the background is its own to look after. Check that the
  program isn't running already, or every restart adds one.

A hook that fails changes nothing else, and isn't run again until orrery next starts.

## What the session publishes

Programs started by D-Bus or by systemd's user manager don't descend from river, so they
don't inherit its environment. An installed session gives them what they need to reach it:

| variable | value |
|---|---|
| `WAYLAND_DISPLAY`, `DISPLAY` | river's displays; the second for X11 programs, if river offers one |
| `XDG_CURRENT_DESKTOP` | `orrery:river` |
| `XDG_SESSION_TYPE` | `wayland` |
| `ORRERY_SOCKET` | the path of the [control socket](control-socket.md) |

The session starts nothing else: neither `graphical-session.target` nor the desktop's
autostart entries.

The variables are cleared after you log out. That can take a few seconds, so a login made at
once may find them empty. If portals or services can't reach the new session, log out and in
again.

### Sharing the screen

Install `xdg-desktop-portal` and `xdg-desktop-portal-wlr`, which rely on those variables. The
second asks which screen or window to share, and needs a menu to do it with: `wmenu`, `wofi`,
`rofi`, `bemenu`, `mew` or `fuzzel`. **Without one it refuses to share**, and the program that
asked says only that it isn't allowed. noctalia has a menu too, which takes two lines in
`~/.config/xdg-desktop-portal-wlr/config`:

```ini
[screencast]
chooser_type=dmenu
chooser_cmd=noctalia dmenu --prompt Share
```

## Attaching Emacs

Orrery can serve SLY, the Common Lisp mode for Emacs, through a *slynk* server: SLY's half
inside the Lisp process. It loads the slynk of your own SLY, since the two must match.

In an installed session, start it from the init file:

```lisp
(orrery.session:start-slynk
 :port-value "4008"
 :asd #p"/home/you/.emacs.d/elpa/sly-1.0.43/slynk/slynk.asd")
```

`:asd` names the file `slynk/slynk.asd` in SLY's directory, which `M-: sly-path` shows in
Emacs. Without `:asd` it is `$XDG_DATA_HOME/sly/slynk/slynk.asd`, in `~/.local/share` by
default, so you can link `~/.local/share/sly` to that directory instead. Then connect with
`M-x sly-connect`, to `localhost` and port 4008. Only this machine can connect, but any
program on it can, and then run code as you.

[The log](#the-log) says `Slynk started at port: 4008`, or why it didn't; orrery runs without
it then. Orrery's own names have the prefix `orrery:` at the prompt, as in
`(orrery:recent-errors)`.

To get in even when the init file hangs, start slynk before everything else instead: set
`ORRERY_SLYNK_PORT=4008` where you would set the [keyboard layout](#keyboard-and-monitors),
and link `~/.local/share/sly` as above.

### What you can change from there

`M-.` on one of orrery's functions opens its definition: in a checkout, or in the sources
installed under `/usr/share/orrery/src/`, which match the installed program. The code
generated for the Wayland protocols isn't among them.

Evaluate a changed function or method and the running window manager uses it from the next
call. Some limits:

- A restart brings back the installed definitions. To keep a change, put it in your init
  file, or load a file of patches from there.
- SBCL copies an *inline* function into its callers, and they keep the old version until
  you evaluate them again too.
- A change to a struct needs a rebuild, and so a checkout.
- The libraries inside an installed orrery are fixed. A system of your own that asks for a
  newer version of one gets an error.

## The init file

After it starts, orrery loads `~/.config/orrery/init.lisp` (or the equivalent
under `$XDG_CONFIG_HOME`) if there is one. This is where your
[style](configuration.md), [key bindings](keys.md) and anything else you've
written go. It's ordinary Lisp with orrery already loaded. The packages have an
[example](../README.md#copy-the-examples) to copy.

Three things to know:

- Don't load orrery again from the init file. Reloading it in a running
  session can stall river.
- If the file signals an error, orrery writes it to [the log](#the-log) and carries on
  without the rest of the file.
- The file has to return. orrery adopts no windows until it does (see the
  next section), so an init file that blocks forever leaves you with an empty
  screen.

### Projects

Once the init file has finished, or failed, orrery loads your
[project declarations](projects.md), if you have any, on a thread of their own.
Nothing waits for them, so a file that is wrong, or never returns, can't stop the
session: orrery logs what happened and goes on. Settings such as
`orrery:*project-registry-file*` belong in the init file. The project commands find no
projects until the first load is done.

## What survives a restart

orrery keeps saving the arrangement (contexts, layout trees, focus) to
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`, and reads it back when it
starts. The file holds what each monitor had, including one that is
[unplugged](outputs.md#unplugging-a-display), and which of them are
[on hold](outputs.md#holding-a-display).

The restore waits for the init file to finish, and then it wins: if a saved
state applies, it replaces whatever the init file, or an early control-socket
command, did to the window manager's state before that point. Those early
socket commands are acknowledged and then thrown away. Anything changed after
the restore stands as usual. In practice this means the init file is for
configuration, such as style, keys and your own commands, and not for
arranging windows.

If the state file can't be read, or the restore fails, orrery starts fresh and
moves the file aside to `.bad` at its next save. If a restore succeeds but
leaves things in a mess, delete the state file and restart.

The state file has a format number. orrery reads its own, 15, and the seven before it.
A file of any other format is reported and refused, and orrery starts fresh: your windows are
there, but not their arrangement. Its next save writes the file in its own format.
Format 6, which added whether a context's floating windows are shown, refuses a
file of format 5, so the first start after that update is a fresh one. Format 7,
which can hold a minimised window or container, refuses a file of format 6 in the same
way. Minimised windows are minimised again after a restart. Format 8, in which each
floating window has its own box in each context, refuses a file of format 7.
Format 10, which keeps a context's own gaps and title bars, reads formats 8 and 9, but
an older orrery refuses a file of format 10. Format 11, which keeps embeds, reads
formats 8 to 10, and an older orrery refuses it in the same way. Format 12, in which a
container's param may be a rule, as a strip's `:column-rule` is, reads formats 8 to 11,
and an older orrery refuses it too. Format 13, which keeps a context's attributes as an
`:attributes` entry in each context, reads formats 8 to 12, and an older orrery refuses
it as well. A file of format 8 to 12 has no such entry, and its contexts have no
attributes. The entry is optional when reading, so a context without one has none, but
a save always writes it, as an empty list when there are none. A context's attributes
that are not valid, by the same rules as a window's, make orrery refuse the whole file
and start fresh, not drop that one context's attributes. They are read back in the order
of their keys, whatever order the file held them in. Format 14, which keeps a window's
size, and format 15, which names the monitors and what each holds, read the formats from 8
on, and an older orrery refuses them. A file of format 8 to 14 names no monitor: it is
read as one monitor's, and the next save writes it as format 15.

A bare `(orrery:start)` from a REPL, as in a nested development session,
neither restores nor saves.

### Going back to an older orrery

An orrery from before format 15 starts fresh, and its next save overwrites the file, with
no copy kept. Your windows stay open, in one context. So copy the file before you change
to a newer orrery, and again before you go back. A copy is good only until you log out.

To go back to the arrangement in a copy, have the older orrery ready to start, leave your
windows alone for a few seconds, then put the copy back and restart in one line:

```sh
cp ~/orrery-before.state "$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state" && orrery quit
```

A change that orrery hasn't saved yet when it stops is saved over the copy. You then get the fresh
start, and nothing worse.

## When something goes wrong

A window manager can't afford to sit in the debugger. If its thread stopped
there, river would stall, and so would the Emacs you'd need to get it out
again. So as the session WM, orrery never does:

| the error is in | what happens |
|---|---|
| a command bound to a key | written to [the log](#the-log) as a warning; the command is abandoned |
| work sent with `call-in-wm` | signalled again in the caller, so a REPL mistake lands in the REPL |
| anything else on the WM thread while handling an event (a stack overflow, say) | recorded and logged; that event is skipped |
| outside any event (river going away, say) | orrery exits, and [is started again](#when-orrery-keeps-failing) unless river has gone |

The skipped errors are kept, with their backtraces:

```lisp
(orrery:recent-errors)   ; oldest first
(orrery:skipped-error-backtrace (car (last (orrery:recent-errors))))
```

Other threads behave normally. An error at the REPL opens SLY's debugger as
you'd expect.

`call-in-wm` itself can fail in two ways, each with its own condition:
`orrery:not-running` when there's no WM to call, and `orrery:no-answer` when
the WM thread doesn't pick the call up in time.

```lisp
(handler-case (orrery:call-in-wm (lambda () (orrery:wm-windows orrery:*wm*)))
  ((or orrery:not-running orrery:no-answer) (condition)
    (format t "~A~%" condition)))
```
