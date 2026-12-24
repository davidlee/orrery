# Running orrery as your window manager

## Starting it

river runs one init command. Make that command a loop around orrery's session
script, run with an SBCL that can find orrery's Lisp libraries (the flake's
dev shell provides one; [without Nix](projects.md#getting-the-libraries), note that
`bordeaux-threads` is among them):

```sh
river -c 'while true; do /path/to/orrery/scripts/session; sleep 1; done'
```

Don't skip the loop. If orrery exits without it, river carries on with no
window manager and no key does anything. With it, a new orrery starts within a
second, adopts the windows that are still open and puts them back where they
were.

That makes restarting cheap, and it's the intended way to get a fresh Lisp
image: call `(orrery:stop)` from the REPL and the loop does the rest. You need
that now and then, because some changes (a struct's layout, most often) can't
be loaded into a running image.

## Stopping it

`(orrery:stop)` waits for the window manager thread to end, for `:timeout`
seconds in all (5 by default): one deadline covers asking and waiting. It
answers:

- `nil`, when orrery was not running;
- `:stopped`, when the thread ended within the deadline;
- `:exiting`, when the deadline passed under `scripts/session`: the process
  then exits, which ends the thread. This is the last resort. The exit goes
  through the session's own cleanup, which saves the state, stops the control
  socket and tells event streams `stopping`, and the exit code is 1, so the loop
  in [Starting it](#starting-it) starts a fresh orrery;
- otherwise it writes one line to `*error-output*` and signals
  `still-running`. The thread is still running and still holds river's one
  window manager binding, so a new orrery cannot start. `*wm*` stays set, so
  you can still reach it. Over the control socket the call answers `failed`.

Called from a command, on the window manager thread, `stop` asks and returns at
once.

SIGTERM ends orrery the same way, with the same cleanup. Once one SIGTERM is
being handled, or the cleanup has begun, further ones are ignored, so a second
signal cannot cut the cleanup short.

## Attaching Emacs

Set `ORRERY_SLYNK_PORT` in river's environment, to 4008 say. orrery then
starts a slynk server on localhost at that port, and you connect with
`M-x sly-connect`.

slynk starts before anything else does, so you can still get in when the rest
of startup hangs. If slynk itself fails to start, orrery says so in river's
log and runs without it.

One piece of setup: slynk has to match your SLY. orrery loads it from
`$XDG_DATA_HOME/sly/slynk/slynk.asd`, so link `$XDG_DATA_HOME/sly` to SLY's
package directory.

## The init file

After it starts, orrery loads `~/.config/orrery/init.lisp` (or the equivalent
under `$XDG_CONFIG_HOME`) if there is one. This is where your
[style](configuration.md), [key bindings](keys.md) and anything else you've
written go. It's ordinary Lisp with orrery already loaded.

Three things to know:

- Don't load orrery again from the init file. Reloading it in a running
  session can stall river.
- If the file signals an error, orrery logs it to river's log and carries on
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
starts.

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

The state file has a format number. orrery reads its own, 13, and the five before it.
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
of their keys, whatever order the file held them in.

A bare `(orrery:start)` from a REPL, as in a nested development session,
neither restores nor saves.

## When something goes wrong

A window manager can't afford to sit in the debugger. If its thread stopped
there, river would stall, and so would the Emacs you'd need to get it out
again. So as the session WM, orrery never does:

| the error is in | what happens |
|---|---|
| a command bound to a key | logged to river's log as a warning; the command is abandoned |
| work sent with `call-in-wm` | signalled again in the caller, so a REPL mistake lands in the REPL |
| anything else on the WM thread while handling an event (a stack overflow, say) | recorded and logged; that event is skipped |
| outside any event (river going away, say) | orrery exits, and the loop starts a fresh one |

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
