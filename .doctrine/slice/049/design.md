<!-- doctrine:section sec-1 -->
## Shape of the change

SL-049 makes every way of ending orrery finish, or say why it could not. Five defects share one path: the stop that `orrery:stop` asks for, the sequences that carry it out, and `main`'s cleanup after the WM thread ends (ISS-020, ISS-021, ISS-043). Two more sit at the edges of a session: a socket file left by a crash (IMP-082), and noctalia's surfaces lost across a restart (ISS-059).

The design keeps the existing machinery and adds three small things:

- **A stop that cannot finish ends the process, under `main` only.** It does not end the WM thread in place. A waiting stop that runs out its deadline asks `main` to exit; `main`'s cleanup runs, and the init loop starts a fresh orrery (DEC-430). Outside `main` the stop reports that the WM is still running (DEC-423).
- **The stop's own sequences do their stop work first.** One bounded re-request covers an unwind before it (DEC-424, DEC-431).
- **A stopping process takes no second SIGTERM** (DEC-425). The SIGTERM handler and the stranded stop share one way to end the process.

```mermaid
flowchart TD
    Caller["Waiting caller: REPL, slynk"] -->|"stop (deadline)"| Ordinary["Ordinary stop: end-session via the mailbox, then join the WM thread"]
    Ordinary -->|thread ended| Stopped[":stopped"]
    Ordinary -->|deadline passed| Main{"under main?"}
    Main -->|yes| Exit["request-process-exit: main's thread exits"]
    Main -->|no| Still["log line + signal still-running; *wm* kept"]
    Term["SIGTERM"] --> Handler["main's handler: ignore SIGTERM"] --> Exit
    Exit --> Cleanup["main's cleanup: ignore SIGTERM, stop saver, stop control socket"]
    Cleanup --> Gone["exit; init loop starts a fresh orrery"]
```

What does not change:

- The WM thread still owns all state. Other threads still reach it only by the mailbox and `manage_dirty` (ADR-002), and the design adds no shared datum to REQ-027's list.
- Decisions stay pure functions below thin appliers (ADR-003).
- A stop started on the WM thread, and `quit`, still rely on river's sequences. Only a caller that waits can escalate (DEC-431). ISS-072 records `quit`'s gap; SIGTERM is its workaround.

<!-- doctrine:section sec-2 -->
## The stop and what it answers

`stop` (`src/session/session.lisp:270-284`) keeps its two-phase ordinary path (DEC-062). The `:requested` sequence leaves every mode and sends the eat cancels; the `:leaving` sequence sends river `stop`. What changes is how long a stop waits, what it answers, and what it does when the WM thread outlives the wait.

**One deadline.** `stop`'s `:timeout` (default 5 s) is a single deadline across both stages, made with `deadline-after` and read with `seconds-until` (`src/model/handoff.lisp:10-17`). The worst case is the timeout itself, not twice it; this amends DEC-423 (4) as agreed in the proportion review. The steps:
1. `call-in-wm` gets the whole timeout for `end-session`. When river withholds sequences, its `no-answer` uses up the deadline.
2. The stop then checks whether the WM thread has ended.
3. It joins only while time is left. SBCL refuses a timeout of zero or less, the rule `join-subscribers` already follows (`src/session/subscribers.lisp:126-134`).
4. When no time is left and the thread lives, the stop goes straight to the stranded-stop path below.

R1 and R2 both take this exhausted-deadline branch. The `call-in-wm` wait after `:running` (`session.lisp:334-335`) stays unbounded: `end-session` only sets a slot, so once it has started, its answer comes at once.

**Answers.** Called off the WM thread, `stop` answers one of:

| what happened | answer |
|---|---|
| nothing was running | NIL |
| the WM thread ended within the deadline | `:stopped` |
| the deadline passed under `main` | `:exiting`; the process exits (DEC-430) |
| the deadline passed outside `main` | one log line, then the error `still-running` |

- **`still-running`** is a new condition beside `not-running` and `no-answer`. Its report says that the WM thread is still running and still holds river's one WM binding. The control socket maps it to `failed`.
- **Called on the WM thread**, `stop` posts `end-session` and returns without waiting, as today.

**`*wm*` has one clearer.** `stop` no longer clears `*wm*` (today's `compare-and-swap` at `:284`). `tear-down` (`:160-179`), the WM thread's last step, is the only clearer, apart from a start that fails before its thread runs. So a stop that times out leaves `*wm*` set, and the REPL can still reach the WM (ISS-020).

**The stranded-stop hook.** `session.lisp` comes before `main.lisp` in the load order, so `stop` does not call `main` directly. It reads a hook, `*stranded-stop-hook*`: NIL by default, and set by `main` to `request-process-exit`. When the deadline passes, `stop` calls the hook if there is one and answers `:exiting`; otherwise it logs the line and signals `still-running`. A REPL start leaves the hook NIL.

<!-- doctrine:section sec-3 -->
## Stop sequences that cannot strand the stop

`manage` (`src/wm/wm.lisp:399-457`) reads the stop phase at its start and acts on it. Today a `:leaving` sequence runs `clear-ended-drags`, `settle-restore` and the drain before it sends river `stop` (`:422-431`). An unwind in any of those strands the stop: nothing asks for another sequence unless messages were left queued (ISS-021).

**Order (DEC-424).**

| phase at the sequence's start | the sequence does |
|---|---|
| `:leaving` | sends river `stop`, sets `:stopped`, and nothing else: no drag clearing, no restore, no drain |
| `:requested` | runs `leave-for-stop` first, then the ordinary steps |
| NIL | as today. A drained `end-session` marks `:requested`, and `leave-for-stop` runs after the drain, in the same sequence |
| `:stopped` | nothing |

A `:leaving` sequence drops whatever is still queued. Those callers get `not-running` when `tear-down` closes the gate (`await`, `session.lisp`). The docstring of `post-to-manage`, which says a post is "never dropped", gains this exception.

**`leave-for-stop` sends first (DEC-431).** It sends `manage_dirty`, then sets `:leaving` (today the order is reversed, at `wm.lisp:395-397`). If the send fails, the WM stays `:requested`, and the rule below asks again.

**One re-request per stop.** `manage`'s cleanup asks a pure decision, in the model layer, whether to request one more sequence. The rule: re-request when the sequence ends in `:requested` and this stop has not re-requested yet.
- The WM records the re-request in one slot, set by `end-session`'s stop and never cleared, so the bound is one per stop.
- The request goes through `call-guarded`, as the drain's `:on-stranded` does.
- The drain's `:on-stranded` request stays as ordinary drain recovery: it asks again whenever an unwind leaves messages queued, stop or not. The two requests can coincide, and river coalesces them. The one-per-stop bound counts only the stop's own re-request.
- A fault that recurs past the bound leaves the stop stranded. A waiting caller then escalates by its deadline (DEC-430). A stop with no waiting caller waits for river (DEC-431).

```mermaid
stateDiagram-v2
    [*] --> NIL
    NIL --> requested: end-session (drained)
    requested --> leaving: leave-for-stop sent manage_dirty
    requested --> requested: unwind, one re-request
    leaving --> stopped: next sequence sends river stop first
    stopped --> [*]: river finished, loop ends, tear-down
```

`settle-keyboards` and `publish-state` still run at every sequence's exit (DEC-204).

<!-- doctrine:section sec-4 -->
## Ending the process under main

`main` (`src/session/main.lisp:84-110`) gains one way to end the process, used by both SIGTERM and a stranded stop, and its cleanup becomes immune to a second SIGTERM.

**`request-process-exit`** (in `main.lisp`) ends the process by unwinding `main`'s own thread:
- **One shutdown claim.** A process-wide flag, taken by compare-and-swap, says which path is ending the process. The function that calls `sb-ext:exit` takes the claim when it runs on `main`'s thread, and does nothing if the claim is already taken. `main`'s natural path takes the same claim as its cleanup's first step. `main`'s body and cleanup run under `without-interrupts`, with interrupts re-enabled for the body and for the cleanup's waits, so nothing can interrupt between the join's return and the claim. An exit request that arrives while the natural cleanup is running is therefore a no-op. Without the claim, the queued exit would unwind the running cleanup and skip its last steps (orrery.73 reproduced this, RV-284 F-1).
- **Which thread exits.** On `main`'s thread, `request-process-exit` calls that function directly. On any other thread it interrupts `main`'s recorded thread with it. Two requests make two interrupts; the second finds the claim taken.
- **Why `main`'s thread.** `exit` called on a non-main thread terminates the other threads first and bounds them by `:timeout`. In a probe, that killed the worker and cut `main`'s cleanup short. Interrupting `main`'s thread ran the cleanup to completion, with the other threads alive, and then exited (SBCL 2.6.9, 3 of 3 and 1 of 1 runs; orrery.73 found the same).
- **Exit code.** `main`'s exit code stays `(if (wm-finished-p wm) 0 1)`. A stranded stop therefore exits 1, and the init loop rebuilds its tools before the restart, as after any failure.

**SIGTERM (DEC-425).**
- `main` installs its own SIGTERM handler with `sb-sys:enable-interrupt`. The handler calls `ignore-sigterm` (`enable-interrupt sigterm :ignore`), then `request-process-exit`.
- The handler reproduces what SBCL's default `sb-unix::sigterm-handler` does (end the process through `exit`), routed through `request-process-exit` so that the exit runs on `main`'s thread. It does not wrap that SBCL internal.
- The ignore is set inside the handler, where SIGTERM is blocked, so a second signal cannot land while the first one unwinds.
- `main`'s cleanup also begins with `ignore-sigterm`. That covers the path on which river ends the WM thread with no signal.

**Every wait in the cleanup is bounded.**

| wait | bound |
|---|---|
| `main`'s join on the WM thread (`main.lisp:105`) | unbounded; but it is the body, not the cleanup, and SIGTERM or a stranded stop unwinds it |
| `stop-saver` | 2 s join (`saver.lisp:106`) |
| `stop-control-socket` | its accept join-bound, then one join floor (default 2 s) for all subscribers together (`control.lisp:442-455`, `:487-491`; `subscribers.lisp:126-155`) |
| `sb-ext:exit :timeout 2` | 2 s for the remaining threads, the WM thread among them |

Residual, accepted in DEC-425: a saver final write that hangs in the kernel (write, fsync, rename of a local file) needs SIGKILL.

**On the last-resort path:**
- `exit`'s `:timeout` terminates the WM thread, which is blocked in `wl_display_dispatch`. Its `tear-down` may not finish, and that is harmless: the process exits, and river sees the WM disconnect, as on every restart.
- River keeps mapped windows and layer surfaces on a WM disconnect (`WindowManager.zig:137-160`) and accepts the next bind.
- DEC-062's first phase is skipped on this path: no eat cancel or mode exits. River may eat one key across the restart; DEC-062 gains this clause at reconcile.

<!-- doctrine:section sec-5 -->
## A stale socket at launch

A crash leaves the control socket file behind, and orrery's start never removes a file it finds (DEC-121 point 5). So today the next session runs without a socket (IMP-082). DEC-426 adds a check that only the launcher runs.

**`remove-stale-control-socket`**, in `src/session/control.lisp`, sits beside the path rule. `scripts/session.lisp` calls it just before `main`. `start-control-socket`, REPL starts and tests' starts never call it, so DEC-121 point 5 holds for orrery's own start. It:

1. Resolves the path with `default-socket-path` and checks it with `socket-path-problem` and `directory-problem`, the server's own rules. A path or directory with a problem is left alone.
2. Records the file's identity (`file-identity`: device and inode) and checks, with `lstat`, that it is a socket owned by the user.
3. Makes a non-blocking connect to it:
   - **ECONNREFUSED** means stale.
   - **EAGAIN** (a live server with a full backlog) means live.
   - **Any other outcome**, success included, means live or unknown.
4. Only when the socket is stale, re-reads the identity, and unlinks the file if it is unchanged. It logs one line naming the file.

Anything else leaves the file, and orrery's start reports it as today.

```mermaid
flowchart LR
    P["path + directory rules"] -->|problem| Leave["leave it"]
    P -->|ok| S{"lstat: socket, ours?"}
    S -->|no| Leave
    S -->|yes| C{"non-blocking connect"}
    C -->|ECONNREFUSED| I{"same identity?"}
    C -->|EAGAIN, success, other| Leave
    I -->|yes| U["unlink, log one line"]
    I -->|no| Leave
```

The classification is a pure function of the lstat facts and the connect outcome, tested as a table (U2). Only the syscalls are effectful.

**Residual** (written into DEC-121's amendment): a second launcher for the same `WAYLAND_DISPLAY` and `XDG_RUNTIME_DIR` could unlink a live orrery's socket in the moment between its bind and its listen. The init loop is serial, so only a manual launch in that moment can do this; accepted. IMP-082's premise "the launcher runs once" is corrected to "the init loop is serial".

<!-- doctrine:section sec-6 -->
## Readiness, and noctalia across a restart

**ISS-059's cause, from the evidence (DEC-427):**
- River closes a layer surface that is created while no WM has bound `river_layer_shell_v1` (`LayerShell.zig:131-135`). It keeps mapped surfaces when the WM disconnects.
- On 2026-12-21, DP-3 dropped (a kernel DRM event). noctalia recreated its bar and wallpaper in the gap between one orrery's exit and the next one's bind, and river closed them.
- Every restart has such a gap.

The fix restarts noctalia after each orrery is ready. That makes "ready" a claim the log line must be able to carry.

**The ready line means river has processed this instance's binds (DEC-432).**
- River's `supported()` (`LayerShell.zig:105-112`) needs the WM object and a layer-shell object from the same client. `bind` adds the object as soon as river processes it (`:57-65`).
- Today `main` prints "orrery: managing" (`main.lisp:102`) after `start`, when the binds may still be unflushed: `connect`'s only round-trip comes before them (`session.lisp:91`).

Instead:
- **`start` gains `:on-ready`**, a function of the WM, or NIL. With one, the WM thread's first act is `wl_display.sync`.
- **The callback is a `wl-callback` subclass that the WM thread owns.** Its `done` method destroys it and calls `on-ready` only when the WM is not finished (a refused bind is answered `unavailable` and marks it finished, `WindowManager.zig:118-122`, `river.lisp:16-18`), is not stopping, and has `wm-layer-shell` bound.
- **`main` passes a function** that prints and flushes "orrery: managing …". `main`'s own print goes.
- **A REPL start passes NIL**, so no callback is made. A process that exits before `done` leaves nothing to tidy.
- The callback is created and dispatched on the WM thread only, so no proxy crosses threads.

**One watcher in `~/.config/river/init`** replaces the one-shot block at `:49-56` (the user agreed to this change on 2026-12-23):
- It records `session.log`'s byte offset before forking. It follows the log from that offset with `tail -F --pid=$$`, so a late attach misses no line and the watcher ends with init. A crashed river sends no SIGTERM (`init:81-88`).
- On each ready line it kills the noctalia it started, waits for it, starts a new one and records the new pid. The shell can reap an exited child before `wait`, so the recorded pid alone does not prove the process is the watcher's: it is signalled only while `/proc/PID/comm` is noctalia's (`noctalia`, or `.noctalia-wrapp` after the nixpkgs wrapper's exec).
- At end of input it kills its noctalia.
- The comment states the gap rule.

**Accepted residue:**
- A late line from an orrery that has already died may start a noctalia that river closes. The next real ready line heals it.
- A noctalia that ignores SIGTERM is not handled.
- A reused pid that is another noctalia is signalled.
- Each restart flickers the bar.

<!-- doctrine:section sec-7 -->
## Verification

The tests follow STD-001 to STD-005. Pure decisions are tested as tables. A river test covers only what a unit test cannot show, and every wait is for an event, not a guessed time. No test reads the user's config. Fixtures go in `t/fixtures/`, and the session launch support in `t/headless.lisp` is extended rather than copied.

| witness | behaviour |
|---|---|
| U1, the re-request decision | every (phase at the sequence's end, re-requested yet) pair: re-request only for `:requested` with none yet |
| U2, staleness | every (lstat facts, connect outcome) pair: unlink only for an own socket with ECONNREFUSED; EAGAIN, success, other errors, a non-socket and another owner all leave the file |
| R1, the last resort under `main` | in a fresh process (`t/session-script.lisp`), a non-main caller stops while manage sequences are withheld, with a saver write pending. The process exits with `main`'s cleanup completed: the state file holds the pending write, and the socket file is gone |
| R2, still-running outside `main` | with river SIGSTOPped, `stop` signals `still-running` within its deadline, writes its log line and leaves `*wm*` set. After SIGCONT, a second `stop` answers `:stopped` |
| R3, an unwinding stop sequence | `end-session` has already marked `:requested`, and the last queued message unwinds the sequence with a non-error condition, so the drain's `:on-stranded` does not ask again. The stop still completes (`:stopped`), and only the stop's own re-request can have carried it |
| R4, two SIGTERMs | the second SIGTERM lands inside the cleanup, while a stalled subscriber holds `finish-subscribers`. The witness is a cleanup step that had not happened when the signal was sent and must happen after it: the remaining subscriber finish and the exit, shown to follow the signal. A socket file already gone, or a saver write already made, proves nothing, because both come before `finish-subscribers` (`main.lisp:106-109`, `control.lisp:485-491`) |
| R7, an exit request during natural cleanup | under `main`, an exit request that arrives while the natural cleanup runs leaves the cleanup to complete |
| R5, the launcher | a stale socket file is removed; a live listener and a regular file at the path are left alone |
| R6, a refused bind | a second orrery against a river that has a WM prints no ready line |

**How the plan settles the open details:**
- **R1:** how sequences are withheld (a caller-thread seam that suppresses `manage_dirty`, or a SIGSTOPped river), and which observable shows the saver had an unwritten state.
- **R4:** the observable that proves the remaining cleanup ran after the second signal.
- **R7:** whether it is a river test or a fresh-process test of `request-process-exit` alone.
- **R1 and R6** use the fixture config home and an isolated runtime directory, as `a-kill-recovers-recent-state` does.

**ISS-059** has no automated test (DEC-427). Its cause is evidenced on the item. After promotion, the user checks a first start and several restarts live: one owned noctalia each time, and the bar and wallpaper are back after `orrery quit`.

**The gate:** `just gate` (unit tests and lint at zero warnings, POL-001) and `just perturb` (the default-perturbation run, POL-002), both green.

<!-- doctrine:section sec-8 -->
## Code impact and governing deltas

| path | intent |
|---|---|
| `src/session/session.lisp` | `stop`'s single deadline, answers, `still-running` and `*stranded-stop-hook*`; no clearing of `*wm*`; `start`'s `:on-ready` and the ready callback's first sync; the `post-to-manage` docstring's stop exception |
| `src/session/main.lisp` | `request-process-exit` with its one-shutdown flag, `ignore-sigterm`, the SIGTERM handler, the cleanup's first step, the hook, and the ready line through `:on-ready` |
| `src/wm/wm.lisp` | `manage`'s phase order, the `:leaving` sequence's stop first, `leave-for-stop`'s swap, the cleanup's re-request |
| `src/river/river.lisp` | the ready callback's `done` method, beside the WM's other river handlers |
| `src/model/stop.lisp`, `orrery.asd` | U1's pure re-request decision, `re-request-stop-p`, and its place in the load order |
| `src/session/control.lisp` | `remove-stale-control-socket` and its pure classification |
| `src/packages.lisp` | `still-running`, and exports the tests need |
| `scripts/session.lisp` | calls `remove-stale-control-socket` before `main` |
| `t/stop.lisp`, `t/shutdown.lisp`, `t/headless.lisp`, `t/session-script.lisp`, `t/control.lisp`, `t/layer-shell.lisp`, `t/fixtures/` | U1, U2 and R1 to R7, and the `ready-p` table, with the shared launch support |
| `t/restore.lisp`, `t/seat.lisp`, `t/layers.lisp` | tests that pinned the drain in a `:leaving` or `:stopped` sequence, rewritten to sec-3; the facade's export list gains `still-running` |
| `docs/session.md`, `docs/control-socket.md` | stop's answers and deadline, the last resort, SIGTERM during cleanup (`:512` narrowed), the launcher's stale-socket rule |

**Outside the repository:** `~/.config/river/init`'s noctalia watcher (DEC-432). The user agreed to change it, and it takes effect at the next river session.

**Normative deltas, settled at reconcile:**
- **DEC-062:** a last-resort clause. A process exit skips the first phase, so no eat cancel or mode exits.
- **DEC-121:** the launcher-only exception and its residual (DEC-426).
- **SPEC-001 § Shutdown:** stop's answers, the deadline, the last resort and SIGTERM.
- **IMP-082's premise:** "the init loop is serial".
- **DEC-423 (4):** one deadline, not one per stage, as recorded on the decision.
- ADR-002 and REQ-027 need no change: no new shared datum, and no new path into the WM thread.

**Out of scope:**
- ISS-072 (`quit` while sequences are withheld).
- ISS-013, IMP-179 (RFC-009 theme A1).
- Why river withheld sequences on 2026-12-07.

