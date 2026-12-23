# Notes SL-049: Stop cleanly, restart cleanly: the session ends whatever river does, and a restart leaves nothing broken

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-23 · audit (RV-287 concluded) · 818db97b · next: /reconcile

### Produced
- SL-049 scope — RFC-009 theme A1 cut to five items by the user (commit 21f860f1); objectives aligned to the decisions in review
- SL-049 research — `.doctrine/slice/049/research/research.md` (gitignored; raw threads in `research/raw/`)
- SL-049 design — `.doctrine/slice/049/design.md`, locked (run dr-01a29e75, rev 51)
- DEC-423, DEC-424, DEC-425, DEC-426, DEC-427 (amended), DEC-430, DEC-431, DEC-432 — accepted, shape SL-049
- DEC-422, DEC-428, DEC-429 — superseded by DEC-430 / DEC-431 (proportion review)
- RV-284 — design review, concluded; RV-285, RV-286 — plan reviews, concluded
- SL-049 plan — `plan.toml` (PHASE-01..06), `plan.md`, `commitment-ledger.toml` (C-01..C-87; variances on C-37, C-62)
- Code — PHASE-01 d0b9f53f, PHASE-02 37a28fe3, PHASE-03 93f3b64a, PHASE-04 3e7abff1, PHASE-05 503eddbb (ids after the rebase onto main cb15eafb; other notes sections cite pre-rebase ids: d5aaa9d4, b9c94692, eb3719db, 840258be, 98ca944f). Promoted 2026-12-23: main/stable 87030c54; gate, integration and perturb green on that tip
- `~/.config/river/init` watcher (DEC-432 (2)); original at `~/.config/river/init.pre-sl-049`; not in the repo
- CHR-053, CHR-054 — filed, out of scope
- RV-287 — audit ledger; synthesis and reconciliation brief in `.doctrine/review/287/review-287.md`
- Audit fix 818db97b — stale-socket probe connects only to an own socket (RV-287 F-1)
- RSK-016 — the ready line shares an unlocked stream (RV-287 F-11)

### Learned
- SL-049 research C5 — ISS-059's cause: a surface created in the restart gap; river keeps mapped surfaces on WM disconnect
- SL-049 research F9 — the init loop is serial and runs the launcher on every restart
- DEC-430 context — `sb-ext:exit` from a non-main thread kills other threads before main's cleanup; interrupting main's thread with exit does not (probes)
- DEC-428 context — `wl_display.sync` from a non-WM thread races the binding's unsynchronised proxy table (`vendor/cl-wayland-client/core.lisp:32`)
- mem.fact.orrery.layer-shell-startup-race — corrected (river keeps mapped surfaces on disconnect)
- mem.fact.river.stop-inert-seats — `stop` makes every seat inert before the sequence finishes
- PHASE-01 run — a hand-run sbcl inherits CL_SOURCE_REGISTRY from the main checkout; `just` recipes set the workspace's
- PHASE-03 run — an unhandled error in a fixture thread exits 1 under the disabled debugger, so a red run can pass by accident
- PHASE-05 log — noctalia's comm is `noctalia` or `.noctalia-wrapp` (nixpkgs wrapper)

### Open
- RV-287 § Reconciliation Brief — what reconcile owes (supersedes this file's § Governing deltas as the list to work from; that section stays as its source)
- ISS-059 live check by the user (PHASE-06/EX-3; recorded on ISS-059): needs an orrery restart and a new river session (the promoted 87030c54 suffices; 818db97b awaits the user's promote)
- Possibly resolved, close's call: ISS-020, ISS-021, ISS-043, IMP-082, RSK-009
- RSK-016; CHR-053, CHR-054; friction: no single-test `just` recipe (observation, PHASE-02)
- Id allocation: the default workspace's chain holds ISS-074, IMP-225/226 and lacks CHR-053/054; ids minted on either chain can collide at rebase

## Scoping observations (2026-12-23, read in code at 21f860f1)

- ISS-021 is partly mitigated since it was raised: the drain re-requests a
  sequence when a message unwinds it, unless the phase was already `:stopped`
  (`src/wm/wm.lisp:423-428`, `:on-stranded`). Not covered: an unwind in
  `clear-ended-drags` (runs before the drain) or inside `leave-for-stop`.
- ISS-020's line cite is stale: `stop` is `src/session/session.lisp:270-284`;
  the teardown's own CAS of `*wm*` is at `:179`.
- `main`'s cleanup: `src/session/main.lisp:84-115` (saver, then socket, then
  `sb-ext:exit :timeout 2`).
- `~/.config/river/init:81-100` restarts orrery while river lives; after a
  failure it rebuilds the tools before the next start, so a restart after a
  crash is slow (why RSK-013 went post-v1). noctalia starts once, at
  `:49-56`, after the first "orrery: managing" line.

## Design surface triage (2026-12-23, design run dr-01a29e75)

Evidence: `research/research.md` (cited below by its ids F*, R*, C*).

Open questions (design inquiry nodes):
- OQ-1 last-resort stop: how the WM thread learns of a stop with no manage
  sequence. Lead: flag + `wl_display.sync` wakeup, WM thread sends `stop` (C1).
- ISS-020 report: what a stop that cannot finish returns, and `*wm*` kept (F1, C2).
- OQ-2 re-request bound for an unwinding stop sequence, and its sites (F5, C3).
- OQ-3 SIGTERM during `main`'s cleanup: masking mechanism, and each wait bounded (F6, F7).
- OQ-4 stale socket at launch: where the probe lives, what proves stale (F8, F9, C4).
- OQ-5 noctalia restart in `~/.config/river/init` (C5). User agreed to change the
  init on 2026-12-23 ("yes, i agree").
- Test seams: a stop with no manage sequence needs an orrery seam (C6).

Risks:
- A last-resort `stop` skips DEC-062's first phase: river's key-eating flag
  survives `stop` and a cancel applies only at `manage_finish`, so one key may
  be eaten after it (memory: river's key-eating flag).
- Ignoring SIGTERM makes a hung cleanup need SIGKILL; holds only if each
  mutex holder never blocks while holding (F7).
- A refused connect on a regular file: check the socket type first (C4).

Assumptions:
- River answers `wl_display.sync` while it withholds manage sequences (river's
  core protocol is outside the WM state machine; inferred, R6).
- The init loop is serial, so no orrery from it is alive at launch (F9).

Shaping decisions to make: OQ-1 mechanism; bound form; signal mechanism;
stale-probe home; init shape.

Constraining governance: ADR-002, ADR-003, REQ-027, REQ-028, REQ-032, DEC-062,
DEC-121, DEC-197/203, DEC-204, DEC-298/303, ASM-003, STD-004, STD-005.
Amendment candidates at reconcile: DEC-062, DEC-121, REQ-027, SPEC-001 § Shutdown,
`docs/control-socket.md:512`.

## Design review passes (2026-12-23)

RV-284, one adversarial pass by orrery.73 (Codex) on design rev 40: F-1..F-3
blockers (shutdown claim vs natural cleanup; non-positive join timeout; R4's
oracle), F-4 minor (re-request accounting beside on-stranded), F-5 nit (cleanup
bound row). All fixed and verified at rev 45; pass concluded.

No further pass is needed. The pass covered every section against the code and
the accepted decisions, and both mechanisms that are new to SBCL (exit on main's
thread, the shutdown claim) were checked by probe. What a further pass would
probe: R1's way of withholding sequences and R4's observable, both left to the
plan by design; the plan's own review covers them.

## Implementation run (2026-12-23, /super-orchestrator)

- **Workspace:** jj workspace `sl-049` at `.worktrees/sl-049` (user ruling: a jj workspace, not the main worktree). Base: the SL-049 planning commits rebased onto main `56841ff8` (tip `99569fc9`). Commit with `jj commit <paths> -m …` from the workspace; never `git stash`/`git checkout`. Phase sheets are gitignored: regenerate with `doctrine slice phases SL-049` if missing.
- **Workers (user ruling):** Claude subagents (`capsule-worker`, model `sonnet` or `opus`), not quotient pi. pi is for quick read-only research only.
- **Host gate:** `nix develop -c just gate` (unit + luau + zero-warning lint), plus `nix develop -c just integration` for phases with river tests, run from the workspace. POL-002 `nix develop -c just perturb` at PHASE-06. Baseline at `99569fc9`: gate green (lint 0 warnings); integration 206 tests, 1551 checks, 0 failed (13.1 s).
- **Line refs:** design and plan cite lines read at the pre-rebase base; main's RSK-007 change touched `src/wm/wm.lisp`, `src/session/keymaps.lisp`, `src/wm/bindings.lisp`. Re-locate by symbol.
- **Outside the repo:** PHASE-05 EX-3 edits `~/.config/river/init` (planned). Keep a copy of the original at `~/.config/river/init.pre-sl-049` before editing; it takes effect at the next river start only.
- **Other writers:** other sessions work in the default workspace and in other `.worktrees/*`; this workspace is ours alone.

## Autonomy log
<!-- phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · rewrote 4-5 unit tests (t/restore.lisp `no-request-after-the-stop-is-sent`, `a-focus-not-yet-sent-is-not-published` stop case, `an-edit-in-the-stop-s-last-sequence-is-published`; t/seat.lisp `stopping-sequence-sends-only-stop`) to assert sec-3's new behaviour: a :leaving or :stopped sequence runs no message · they pinned the drain in those phases, which DEC-424 removes; each keeps its negative control (no request after stop; only stop reaches river) · decided (flag for audit)
- PHASE-01 · CHR-053 opened: duplicate test helper `focused-after` (t/pending-split.lisp, t/embeds.lisp) seen in the gate log · out of scope · deferred
- PHASE-01 · design sec-8 places the `post-to-manage` docstring in src/model/mailbox.lisp; it lives in src/session/session.lisp, edited there · line-ref drift, no contract change · decided (flag for audit)
- PHASE-01 · the drain's `:on-stranded` lambda lost its `(unless (eq phase :stopped))` guard: the drain now runs only in NIL/:requested sequences, so the guard was dead; drain itself untouched · keeps EX-3's "unchanged" in substance · decided (flag for audit)
- PHASE-02 · t/layers.lisp `*facade-exports*` gains `still-running` (outside sec-8's path list) · `facade-exports-public-api` pins the facade; one-word adjacent change · decided
- PHASE-02 · docs/session.md documents `:exiting` under scripts/session now; the hook is set only in PHASE-03 · the doc describes the slice's end state; PHASE-03 must land before promotion · decided (flag for audit)
- PHASE-02 · VT-1/VT-2 red was shown as the old stop crashing the image (it cleared `*wm*` under a live WM thread: NO-APPLICABLE-METHOD on WM-MOTION-HANDOFF NIL), not as a clean assertion failure · the crash is ISS-020's hazard itself; still-running did not exist before · decided (flag for audit)
- PHASE-03 · `install-process-exit` gathers main's thread, WM, hook and SIGTERM handler in one function, installed after the control socket starts (a SIGTERM before it keeps SBCL's default, as today) · sheet placed them inline; within "after start-restored, before the unwind-protect" · decided
- PHASE-03 · `*main-wm*` records main's WM so the argumentless hook can compute `(if (wm-finished-p wm) 0 1)` · `*wm*` may be cleared or kept by stop; the claim and these two are main's own, not REQ-027 data · decided (flag for audit)
- PHASE-03 · VT-1's "hook NIL" negative control is the red run on old main (state file lacked the name, socket file remained), not a standing test · a standing variant would need a fixture to clear the hook; R2 (PHASE-02) already pins the hookless answer · decided (flag for audit)
- PHASE-03 · docs/control-socket.md `:512` held no SIGTERM caveat at this base; the `stopping` row gained a sentence that a SIGTERM, a second too, does not cut it short · line-ref drift · decided
- PHASE-04 · `remove-stale-control-socket` takes the identity from its one lstat (the facts and dev/ino together) and re-reads it with `file-identity` before the unlink · EX-2 names `file-identity` for the record; one lstat cannot pair facts of one file with the identity of another · decided (flag for audit)
- PHASE-04 · `connect-outcome` maps SBCL's exported `interrupted-error` to `:again`; SBCL signals EAGAIN and EINTR alike as it, so an EINTR reads as `:again` · both leave the file; replaces the worker's internal reach `sb-bsd-sockets::socket-error-errno` · decided
- PHASE-04 · the unlink is guarded: a file gone between the identity re-read and the unlink returns NIL, no report · the launcher runs before `main`; an error there would cost the session its start · decided
- PHASE-04 · `remove-stale-control-socket` takes `&key path` (default: the environment's path, `environment-socket-path`, now shared with `start-control-socket`) so VT-2 never touches the process env; exports it, `stale-socket-p`, `connect-outcome`, `environment-socket-path` from `orrery.session`, not the facade · `facade-exports-public-api` pins the facade · decided
- PHASE-05 · `on-ready` lives in a WM slot (`wm-on-ready`, a `:on-ready` initarg `start` passes to `connect`), which `run` and the `ready-callback` read, not an argument threaded through `make-wm-thread` · written once at creation, read on the WM thread only (as `on-restore-failed`); t/ticker.lisp stubs `make-wm-thread` with one argument · decided (flag for audit)
- PHASE-05 · `request-ready` flushes the sync explicitly · the dispatch loop's flushing was not verified; an explicit flush is cheap and certain · decided
- PHASE-05 · added U-level table `ready-only-when-managing-with-layer-shell` (t/layer-shell.lisp, 16 rows over finished × stopping × layer shell) for `ready-p`, beyond the plan's VT-1/VT-2 · VT-2 covers only the refused branch end to end (STD-005) · decided
- PHASE-05 · VT-2 also asserts the second process logged "refused window management", and bounds its exit wait · without it, a second process that never connected would pass "no ready line" · decided
- PHASE-05 · EX-3: edited `~/.config/river/init` (outside the repo, not committed); original kept at `~/.config/river/init.pre-sl-049`. The comm check accepts `noctalia` and `.noctalia-wrapp`: the nixpkgs wrapper is a bash script (comm `noctalia`) that execs `.noctalia-wrapped` (comm truncated to 15 chars); noctalia's stdin is /dev/null, not the watcher's pipe. Not restarted, not loaded live; the live check is the user's after promotion (PHASE-06) · planned change; comm values observed on the running noctalia · decided
- PHASE-06 · unit time: no test change; 10.5 s on two fresh gate runs, as at baseline, so PHASE-05's 15.6 s was a one-off · no regression to fix · decided
- PHASE-06 · ISS-059 and IMP-082 set `started`, not resolved; ISS-059's body records the live check as outstanding · resolution is close's, after audit and the user's check · decided
- PHASE-06 · delta list adds SPEC-001's § Startup ready line and § Control interface socket line, and names ISS-043, RSK-009, ISS-020 as possibly resolved · beyond sec-8's list; audit judges · decided (flag for audit)

## Governing deltas for reconcile (PHASE-06/EX-2, 2026-12-23)
<!-- what reconcile owes; this list does not edit governance -->
Checked against design sec-8 ("Normative deltas, settled at reconcile") and the ledger variances.

- **DEC-062**, choice ("Every stop takes two manage sequences"): add a last-resort clause. Under `main`, a stop that outlives its deadline ends the process (DEC-430); that exit skips the first phase, so no eat cancel and no mode exits.
- **DEC-121**, choice (5) ("orrery never removes a file it finds at the path") and the stale-socket amendments: add the launcher-only carve-out (DEC-426 (1), (2)) and its residual (DEC-426 (4): a second launcher for the same display can unlink a live socket in its bind-to-listen moment; only a manual launch can, since the init loop is serial).
- **SPEC-001 § Startup and shutdown / § Shutdown**:
  - "When called from another thread, `stop` also waits for the WM thread, up to a separate join timeout" and "On the join-timeout path, `stop` can clear `*wm*` while the old WM thread is still active (RSK-009)": replace with one deadline, the answers (NIL, `:stopped`, `:exiting`; else a log line and `still-running`), and `*wm*` cleared only by tear-down (DEC-423, DEC-430).
  - Add the last resort: under `main`, a stranded stop exits the process through main's cleanup (DEC-430; `*stranded-stop-hook*`).
  - "A second SIGTERM during this cleanup can cut it short (ISS-043)": replace with SIGTERM ignored from the cleanup's first step, one shutdown claim shared by SIGTERM and the natural path (DEC-430, C-37).
  - § Startup's `main` paragraph: the ready line "orrery: managing" is printed only once river processed this instance's binds, not finished, not stopping, layer shell bound (DEC-432 (1)).
  - § Control interface, line "orrery never removes a file it finds at the path": the launcher carve-out, as DEC-121 above.
- **IMP-082** body ("For the launcher, which runs once at session start, the residual may be acceptable"): the premise becomes "the init loop is serial" (DEC-426 (5); research F9: the launcher runs on every restart).
- **DEC-423 (4)**: checked as recorded. `stop` (src/session/session.lisp, `stop`) takes one `deadline-after timeout`; `call-in-wm` waits up to `timeout` for the call to start and the join gets what is left. Observation: a started `end-session` call is waited for (DEC-121 (3)), so the worst case is `timeout` plus that call's run time.
- **DEC-432 (2)** ("kills the noctalia it started (by recorded pid)") and design sec-6's pid premise ("The pid stays the child's until it is reaped"): false under bash (C-62 variance, RV-286 F-7). The watcher kills only while `/proc/PID/comm` is noctalia's (`noctalia` or `.noctalia-wrapp`, PHASE-05 log); a reused pid that is another noctalia is the accepted residue.
- **Design sec-4 claim placement** (C-37 variances, RV-286 F-4): the claim is taken at the cleanup's first step, and the transition is interrupt-protected; the design text says "after its join returns and before its cleanup begins".
- **docs/control-socket.md**: design sec-8 cites `:512`; it held no SIGTERM caveat at this base. The `stopping` row (now `:519`) gained the sentence. Line drift only.
- **ADR-002, REQ-027**: unchanged (no new shared datum, no new path into the WM thread). Main's own records `*shutdown-claimed*`, `*main-thread*`, `*main-wm*` are not REQ-027 data (PHASE-03 VA-1).
- **Possibly resolved by the slice, for audit to judge**: ISS-043 (second SIGTERM cuts the cleanup), RSK-009 (`stop` clears `*wm*` under a live thread), ISS-020, IMP-082, ISS-059 (pending the live check).
- **Autonomy-log lines flagged for audit**: PHASE-01 (4-5 tests rewritten to sec-3; `post-to-manage` docstring placement; dead `:on-stranded` guard removed), PHASE-02 (docs/session.md `:exiting`; VT-1/VT-2 red as a crash), PHASE-03 (`*main-wm*`; VT-1 hook-NIL control as a red run only), PHASE-04 (one lstat plus `file-identity` re-read), PHASE-05 (`wm-on-ready` slot).

## PHASE-01 run (2026-12-23)
- Worker: capsule-worker (Sonnet), 2 rounds. Round 1 stopped on 4 unit tests pinning the old drain-in-:leaving/:stopped behaviour (sheet STOP rule); ruled and re-briefed. VT-1 shown red against a NIL stub; VT-2 red on old code ("the WM thread is still alive"), green after.
- Gate (orchestrator run): `just gate` 30084 checks 0 failed, lint 0 warnings; `just integration` 207 tests, 1554 checks, 0 failed, 13.0 s. Unit suite reports "10.5 s, over its 5 s budget" (advisory; exit 0).
- Gotcha: a hand-run sbcl / `nix develop -c bash` inherits CL_SOURCE_REGISTRY pointing at the main checkout; `just` recipes set it to the workspace.

## PHASE-02 run (2026-12-23)
- Worker: capsule-worker (Sonnet), 1 round. Added `still-running`, `*stranded-stop-hook*` (NIL; PHASE-03 sets it to `request-process-exit`), helpers `thread-ended-p` and `stranded-stop` in src/session/session.lisp; `*headless-river*` and `with-river-stopped` in t/headless.lisp; VT-1 `a-stop-that-cannot-finish-says-so`, VT-2 `a-stop-whose-join-times-out-keeps-the-wm` (t/shutdown.lisp); control test `a-call-that-finds-the-wm-still-running-replies-failed`. Orchestrator tightened VT-1's log check to the line's text.
- Gate (orchestrator run): `just gate` 30084 checks 0 failed, lint 0 warnings (unit 10.5 s, advisory); `just integration` 209 tests, 1570 checks, 0 failed, 14.5 s.
- Note: unit check count varied 30083/30084 between two runs, 0 failed both; pre-existing variance, not investigated.
- Friction: `just` has no single-test recipe; the worker used a scratch loader with the workspace's CL_SOURCE_REGISTRY.

## PHASE-03 run (2026-12-23)
- Worker: capsule-worker (Sonnet), 1 round, from the sheet's worked mechanism. Added in src/session/main.lisp `*shutdown-claimed*`, `*main-thread*`, `*main-wm*`, `claim-shutdown`, `ignore-sigterm`, `exit-code`, `exit-process`, `request-process-exit`, `handle-sigterm`, `install-process-exit`; main's body runs under `without-interrupts`/`with-local-interrupts`, the cleanup takes the claim and ignores SIGTERM first. Fixtures `stranded-stop`, `stalls-cleanup` (sb-int:encapsulate over orrery internals, named in headers). `session-command`/`launch-session` gain `:status-file` (not exec'd; writes `$?`). VT-1..3 in t/session-script.lisp, red on the old main (VT-1: name missing, socket left; VT-2: SigIgn and stopping fail; VT-3: no `.interrupted`).
- Worker's catch: VT-1's first red run passed by accident (an unhandled error in the fixture thread exits 1 under the disabled debugger); the fixture now reports stop's error instead.
- Gate (orchestrator run): `just gate` 30085 checks 0 failed, lint 0 warnings (unit 10.3 s, advisory); `just integration` 212 tests, 1584 checks, 0 failed.
- Check-count variance (30083/30084/30085): not identified in a short look; CHR-054 records it.
- VA-1 (orchestrator read): one claim shared by both paths; ignore in the handler and at cleanup start; cleanup waits unchanged (stop-saver 2 s, stop-control-socket bounds, exit :timeout 2); the claim, thread and WM records are main's own (no REQ-027 datum); fixture headers name their reaches.

## PHASE-04 run (2026-12-23)
- Worker: capsule-worker (Sonnet), 1 round. Added `environment-socket-path`, `stale-socket-p`, `connect-outcome`, `remove-stale-control-socket` (src/session/control.lisp); fixture `stale-socket-file` (t/fixtures/control-socket.lisp); VT-1 `only-a-refused-own-socket-is-stale` (16-row table), VT-2 `the-launcher-removes-only-a-stale-socket` (stale removed and reported; live listener, regular file, missing file, NIL path left), VT-3 `a-session-starts-over-a-stale-socket`; docs/control-socket.md paragraph under the path rule. Red: VT-1/VT-2 undefined function; VT-3 "the session did not answer on its control socket" with scripts/session.lisp unwired.
- Orchestrator edits: exported conditions instead of the internal errno reader; one lstat; guarded unlink (Autonomy log). Mutation check: `stale-socket-p` ignoring the outcome fails VT-2 ("a live listener was removed").
- Gate (orchestrator run): `just gate` 30106 checks 0 failed, lint 0 warnings (unit 10.6 s, advisory); `just integration` 213 tests, 1585 checks, 0 failed (VT-3 included, fresh nix develop).
- Not exercised live: `:again` (a full backlog); covered by the table only. Another owner's socket needs a second uid; table only.

## PHASE-05 run (2026-12-23)
- Worker: capsule-worker (Sonnet), 1 round. Added `ready-callback`, `ready-p`, `request-ready` (src/river/river.lisp), `wm-on-ready` slot (src/wm/wm.lisp), `start`'s `:on-ready` and `run`'s first sync (src/session/session.lisp), `start-restored`'s `:on-ready` and `announce-managing` (src/session/main.lisp); main's own print removed. VT-1 `on-ready-runs-once-river-has-the-binds` (t/shutdown.lisp), VT-2 `a-refused-bind-is-never-ready` (t/session-script.lisp). Red: VT-1 with `request-ready` stubbed ("on-ready was not called"); VT-2 with main's unconditional print restored ("the refused process printed its ready line"). The worker wrote code before tests and reached red by reverting; noted.
- Orchestrator edits: VT-2 refused-log assertion and bounded exit wait; `ready-p` unit table; docstring reflow.
- Gate (orchestrator run): `just gate` 30122 checks 0 failed, lint 0 warnings (unit 15.6 s, advisory); `just integration` 215 tests, 1594 checks, 0 failed (15.3 s, fresh nix develop).
- VA-1 (orchestrator, scratch run at the session scratchpad with a fake noctalia that logs start/TERM and can exit early): a line before the offset started nothing; each ready line restarted it (start A; term A, start B); one child alive at a time; B exited early and, at the next line, `/proc/B/comm` was read and no kill sent (sh -x trace), C started; at the harness's exit tail ended (--pid) and C got TERM. `sh -n`, `bash -n`, shellcheck clean.
- Consumers of the old print: none in t/, scripts/, docs/; the river init's watcher is the only reader.

## PHASE-06 run (2026-12-23)
- No worker: gates, delta list and records by the orchestrator.
- `just gate` twice, fresh nix develop: 30123 / 30124 checks, 0 failed, lint 0 warnings; unit 10.5 s both runs (advisory 5 s budget, as at baseline).
- `just integration`: 215 tests, 1594 checks, 0 failed, 15.1 s. Then `just perturb` (POL-002): `all: pass`.
- Unit time: PHASE-05's 15.6 s did not recur (10.5 s twice); a one-off, likely host load. No test change.
- EX-3: ISS-059 records the live check as outstanding, with its prerequisite; ISS-059 and IMP-082 set to `started`. The check itself is the user's.
