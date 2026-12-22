# IMP-215: A control command that stops orrery, so the session loop restarts it when keys are broken

## Request, 2026-12-22 (user)

"orrery needs a stop / restart cli command for when my bindings stuff up."
Same day, a config key the promoted build lacked (IMP-150's `:pinned`) aborted
the init file and left the session on default style and keys.

## What exists

- `orrery:stop` (`src/session/session.lisp:270`) ends window management. Its
  docstring allows a call on the WM thread "as a command would": it returns
  without joining, and the thread ends after two manage sequences.
- `main` (`src/session/main.lisp`) then exits 0 when river finished with it.
- `~/.config/river/init` runs orrery in a loop: a clean exit restarts on the
  same tools at once; a failure rebuilds the tools first. The restart reads
  the saved restart state, so contexts and windows come back.
- `exit-session` ends river itself, a different thing.
- Today the only ways to stop orrery are SLY and a signal.

## Sketch (agent, not agreed)

One command, `quit`, through `defcommand`, so `orrery stop` on the socket and a
key binding both reach it. Its body calls `orrery:stop`. Under the session loop
that is a restart; elsewhere it stops. No default key binding.

Naming: `orrery.commands` uses `orrery.session`, so a command named `stop`
would redefine `orrery:stop` itself, and `restart` is a CL symbol (package
lock). Hence `quit`.

Limits: the socket runs commands on the WM thread, so a hung WM thread cannot
take it; a signal (`pkill -TERM`) remains the fallback.

Test: the command ends the WM (a headless test).

## Implemented, 2026-12-22 (agreed by user: "yes")

- `quit` in `src/commands/commands.lisp`: posts `end-session` with
  `post-to-manage` (now exported from `orrery.session`) rather than calling
  `orrery:stop`. A command runs on the WM thread, where `stop` calls
  `end-session` at once and asks for no sequence; from a key press, which runs
  after the sequence has read the stop flag, nothing would then follow until
  some other event. Posting asks for the sequence, from a key or the socket.
- Test: `quit-ends-window-management-over-the-next-two-sequences`
  (`t/commands.lisp`): the command asks for a sequence, and river's stop is the
  last request of the two that follow. `just gate` green, lint 0 warnings.
- `docs/keys.md`: `quit` among the unbound commands.

Latent, not fixed: `orrery:stop` called on the WM thread from a key press has
the gap above (a key bound to `(stop)` waits for the next sequence). Candidate
fix: have `stop` post on the WM thread as `quit` does, and `quit` call it.

Not tried live: needs a promote.

Live, 2026-12-22: user reports it works after promote; session.log shows two
clean exits (status 0) at 12:08 each followed by a restart.
