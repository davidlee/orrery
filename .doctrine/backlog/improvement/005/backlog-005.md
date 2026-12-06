# IMP-005: Run orrery as the session window manager

Today orrery runs inside a developer's REPL against a nested river. To use it
daily it needs a start path from river's init (`river -c ...`), a way for
Emacs/SLY to attach to the running image, and recovery when the WM thread
stops in the debugger (river stalls meanwhile; ADR-002).

Gated on QUE-001 (embedded slynk and crash survival). Needs IMP-002: a WM
without key bindings is not usable as the session WM.

## Progress (2026-12-06; no slice, by the user's call)

The code, QUE-001's answer and REV-011 are on branch `session-wm`
(`.worktrees/session-wm`), not yet merged to main.

QUE-001 answered. The IMP-008 prerequisite was removed (the user agreed):
starting the session does not need a state feed.

Built:
- `src/session/skipping.lisp`: the session debugger hook. It records an error
  that has a SKIP-EVENT restart in reach (condition, backtrace, time) in a
  bounded `*error-log*`, reports it on stderr, and skips the event. Any other
  error ends the WM thread (`end-wm-thread`), so `main` exits and the restart
  loop starts a fresh orrery. `orrery:recent-errors` reads the log.
  The integration harness now installs this hook too; its own copy is gone.
- `src/session/main.lisp`: `orrery:main` installs the hook, starts orrery,
  prints `orrery: managing <display>`, loads `$XDG_CONFIG_HOME/orrery/init.lisp`
  (a failure in it is reported, not fatal), waits for the WM thread, then
  exits. The exit code is 0 when river finished with orrery.
- `scripts/session` (river's init command, or a unit's ExecStart) runs
  `scripts/session.lisp` with `--disable-ldb --non-interactive --no-sysinit
  --no-userinit`. Not `sbcl --script`: that implies `--lose-on-corruption`,
  and a stack overflow then kills the process before the hook sees it. Found
  in the nested live check (Super+F11 overflow → `fatal error … Control stack
  exhausted`); fixed in `774737e`. The end-to-end test now overflows the stack
  in the session's process and fails under `--script`.
- slynk is started from the user's init file (option A, the user's choice).
  The README recipe was checked against SLY 20261028: `asdf:load-asd` on
  SLY's `slynk.asd`, then `slynk:create-server`.

Evidence, from headless river 0.5.2:
- When orrery is killed after it connects, river keeps running and logs only
  `debug(wm): active river_window_manager_v1 destroyed`. Nothing at info level.
- A second orrery started by a `while true; ... sleep 1; done` init loop
  takes over. The README documents that loop.
- After river ends, no orrery process is left.

Tests: unit (`t/skipping.lisp`, `t/init-file.lisp`), including stack
exhaustion (RSK-003). One end-to-end test (`t/session-script.lisp`): river
runs the script, and the init file sees orrery running. A mutation check
showed it fails when the init file loads before `start`.

REQ-003 AC3 was reworded by REV-011: river 0.5.2 does not report a missing
WM, so the criterion is now that the session recovers without a manual step.

Next:
1. Supervision: tracked in `flakes:IMP-077`. A systemd user unit in `~/flakes` (agreed in principle,
   2026-12-06), modelled on `umbriel.service` / `umbriel-session.target`.
   The README's `while true` loop stays as the option without systemd.
   Points the unit must get right:
   - river's init imports `WAYLAND_DISPLAY` into the user manager
     (`systemctl --user import-environment`) and starts a session target;
   - `Restart=always`, because `(orrery:stop)` exits 0 and is meant to
     restart orrery;
   - `StartLimitIntervalSec=0`, because giving up leaves a session with no
     working keys;
   - the unit stops when river ends (`PartOf=`/`BindsTo=` a session target
     that is stopped on river's exit). Otherwise it restarts against a
     display that no longer exists.
   `ExecStart` runs `<orrery>/scripts/session` (not `sbcl --script`; see
   above). The flakes agent updated IMP-077 to match, and pointed
   `~/.config/river/init` at this worktree's `scripts/session` under a restart
   loop, logging to `~/.local/state/orrery/session.log` (tested headless; the
   real boot is the user's).
2. Live check (VH, the human's), IN PROGRESS 2026-12-06: a nested river
   (`wayland-2`) runs `scripts/session` in a loop; `~/.config/orrery/init.lisp`
   starts slynk on port 4008, guarded by `(unless (find-package "SLYNK") …)`,
   using SLY's store path (stale after an Emacs package update). The user is
   attached over SLY. Results so far:
   - the restart loop recovered the session after the `--script` fatal;
   - Super+F12 `(error …)`, pressed 8 times: each contained by the mailbox
     runner (`run-contained`) and logged as a warning; the session ran on.
     Such errors never reach the hook, so `recent-errors` does not list them
     (README corrected);
   - Super+F11 (stack overflow) parked the WM thread in SLY's debugger and
     stalled river (input queue full) until the user chose SKIP-EVENT. Cause:
     slynk sets `sb-ext:*invoke-debugger-hook*` globally on each connection
     (SLY 20261028, `set-break-hook`), replacing the session hook. Fixed in
     `bb3e2a4`: the hook is bound around the WM thread's run when
     `*skip-wm-errors*` (set by `main`); unit tests for both settings, and the
     end-to-end test replays this (red with the binding removed).
   On `bb3e2a4`, nested check passed (2026-12-06):
   - `(orrery:stop)` → `orrery exited: 0` → the loop started a new orrery
     → SLY reconnected;
   - live edits (AC2): `orrery:bind` forms evaluated from SLY took effect at
     once on the running WM;
   - Super+F11 pressed three times with SLY connected: three `skipped an
     event: Control stack exhausted` lines, the guard page re-armed between
     them, no debugger;
   - `(error "repl")` opened SLY's debugger, and the WM stayed live while it
     was open (the user's report).
   Not observed by me: the `(orrery:recent-errors)` listing.
   - Then the nested river crashed (its host display went away as the user
     logged into River: `wlr_backend_finish` assertion). orrery did not exit:
     dispatch failed outside any event, the hook passed it to the global
     hook (slynk's), and it waited for good with no Emacs, ignoring SIGTERM.
     It also held port 4008, so the real session's slynk failed `bind`
     (EADDRINUSE, reported, session ran on). Fixed in `d568737`: with no
     event to skip, the session hook reports the error and aborts the WM
     thread; `main` exits 1. End-to-end test: SIGKILL river under a global
     debugger that never returns; orrery must exit (red with the old
     fallback).
   Real session (2026-12-06): booted via `~/.config/river/init` (flakes
   agent's loop). After a restart freed port 4008 the user attached over SLY
   from a terminal Emacs. `emacs.service` (the GUI daemon) failed: it needs
   `graphical-session.target`, which nothing starts yet (flakes:IMP-077; the
   flakes agent predicted it). A crashed river also leaves the init's
   `while true` loop retrying against a dead display; the systemd unit's
   binding to the session target covers that (IMP-077). Original plan: first in the nested river, with slynk
   started from `~/.config/orrery/init.lisp` and `M-x sly-connect` from the
   desktop Emacs. That covers AC2. Then in the real session, which is the only
   setup where the Emacs doing the debugging is itself a client orrery manages
   (the reason for QUE-001). In both, force an error from SLY, for example by
   redefining a manage step to signal, and check that `(orrery:recent-errors)`
   shows it while the session keeps running.
   Logging out of the real session back to the greeter worked (2026-12-06,
   the user's report) from SLY, by sending river's
   `river_window_manager_v1.exit_session` (protocol v4+) through
   `orrery.session::send`. orrery has no command for it yet (follow-up below).
   The user's init file starts its services (noctalia, vicinae server,
   1password, signal) inside `(unless orrery:*wm* …)`, so as the session WM
   they never start (`main` has started orrery first). Not changed (the
   user's call). Spawning them on every orrery start would duplicate them
   after each restart; they belong to the river session (river's init or
   flakes:IMP-077's session target).
3. Code review DONE (2026-12-06): RV-045, 4 findings. F-2..F-4 fixed on
   branch `session-wm-rv045` (`03e049a`, worktree `.worktrees/session-wm-rv045`,
   cut from `session-wm` so the live session's source is untouched); gate
   3570/3570, integration 451/451, lint 0. F-1 → ISS-009 (a serious condition
   in one mailbox thunk drops the batch). Merged to main (2026-12-06,
   the user's word): merge commit `ba0f3e4d` (jj change `wnoxsryx`),
   parents SL-010 trunk `b39c133c` and `session-wm-rv045`. One conflict,
   `orrery.asd` (both integration files kept). On the merge: unit 3985/3985,
   integration 514/514, lint 0. Then the
   stable deployment, agreed 2026-12-06:
   - the session loads orrery's source from a worktree at every restart, so
     it must not run from `main`;
   - after the merge, create branch `stable` at the merge commit, with a
     worktree at `.worktrees/stable`; never edit there;
   - advance it only by `git -C .worktrees/stable merge --ff-only <commit>`,
     naming a trunk commit on which the gate and integration are green; not
     `main`: git's `main` ref is stale (jj owns the trunk). Roll back by
     resetting it and restarting orrery. Automated 2026-12-06 as
     `just promote [REV]` (scripts/promote): gate and integration in a
     throwaway worktree, then main and stable move to REV. Changed
     2026-12-07 at the user's request: the bookmarks are set, not
     fast-forwarded (jj rewrites commits, and a fast-forward of the detached
     stable worktree failed on divergence), and the worktree moves by
     `git reset --keep REV`;
   - DONE 2026-12-06: `stable` created at merge `ba0f3e4`, worktree
     `.worktrees/stable`, fasls built. `session-wm` fast-forwarded to the same
     commit (the user's request, to check SL-010 in the live session) and its
     fasls built; it takes effect at the next orrery restart;
   - DONE 2026-12-06 (flakes agent): `~/.config/river/init` and IMP-077's
     `ExecStart` point at `.worktrees/stable/scripts/session`. river's init
     reads the path once per river session, so the switch needs a river
     re-login (the user re-logged 2026-12-06). orrery's flake environment is
     also built once per river session: a change to stable's flake.nix (a new
     Lisp dependency) needs a river restart, not only `(orrery:stop)`;
   - DONE 2026-12-06, after the user's re-login: the session's SBCL runs
     `.worktrees/stable/scripts/session.lisp` and holds slynk's port 4008.
     The `session-wm` and `session-wm-rv045` worktrees and branches are
     removed (both contained in `stable`);
   - ASDF caches fasls by absolute source path, so dev builds never touch
     the stable copy;
   - the flakes agent repoints `~/.config/river/init` from
     `.worktrees/session-wm` to `.worktrees/stable`; remove the `session-wm`
     worktree only after the session has restarted onto the new path;
   - later, maybe: a Nix-built pinned image (IMP-077 territory).
4. RSK-003 resolved (mitigated), 2026-12-06. Decide whether to close
   RSK-004: handled when orrery runs through `main`; a developer's REPL
   session still gets the debugger, by design.

`call-in-wm` handled only `error`: a stack overflow in its function was
skipped on the WM thread and the caller waited forever. Confirmed by a test
that hung; fixed in `bb3e2a4` (it handles `serious-condition`).

Open edge (not fixed): the mailbox runs its whole batch in one event, so a
skipped overflow in one posted thunk drops the thunks taken with it; a
`call-in-wm` among them answers `no-answer` after its timeout.

Follow-up: an `orrery:exit-session` command over river's `exit_session`
request, bindable to a key (the protocol says to send it only on the user's
explicit request).

Deferred: a watchdog for a hung WM thread. QUE-001's recorded answer (point 3)
still cites AC3's old wording.
