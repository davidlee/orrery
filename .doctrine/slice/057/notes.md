# Notes SL-057: Install without Nix: a standalone orrery on stock river, packaged for Arch

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-30 · done (45feb589; REV-071; RV-320, Reconciliation Outcome)

### Produced
- SL-057 design locked at revision 57. RV-317 concluded at 332a6620.
  All eleven verifications cover design text only.
- DEC-508 through DEC-516. IMP-264 and IMP-268 captured separately.
- The plan, and commitment-ledger.toml. RV-318 (commitments) and RV-319
  (sequencing) concluded; their verifications cover plan text only.
- DEC-514 amended 2026-12-29 (user): messages go through noctalia when available.
- RV-320 — the audit, with the reconciliation brief.
- minted: IMP-271 — fork-only features other than the wheel say that they are missing.
- REV-071 — the governing texts reconciled. REQ-002 and REQ-047 active.
- minted: IMP-273 — a host-side script for the Arch guest.
- minted: IMP-272 — a spec for the installed session, with the coverage census.

### Learned
- DEC-512, DEC-513 — readiness, restart limits and hook ownership.
- DEC-514 — compositor lock confirmation and delayed fallback.
- DEC-515 — separate installed executable and source suite evidence.
- RV-319 F-2 — a Nix store copy hard-links equal files, which changes a tar's bytes.
- mem.fact.session.sddm-exit-status-one — a failed session must not exit 1.
- PHASE-12 — xdg-desktop-portal-wlr shares nothing without a menu program.
- RV-319 F-7 — docker's default seccomp profile refuses namespaces.

### Open
- RV-317's five obligations are criteria now: F-1 PHASE-05/EX-4, F-2 PHASE-05/EX-5,
  F-3 PHASE-05/EX-6, F-5 PHASE-07/EX-3, F-6 PHASE-08/EX-6.
- PHASE-06/VH-1, the look of orrery's own message: accepted for now by the user, 2026-12-29
  ("its ok for now"); no change asked.
- PHASE-12/VH-1, the user's review of the clean login: accepted by the user, 2026-12-30
- ISS-089, IMP-270, from the guest.
- RSK-016 — a garbled ready line can stop a healthy packaged session; the first repair after the slice.
- IMP-272 — which spec owns the supervisor, the packages and the lock.

## Implementation run

Set down at planning, 2026-12-29. The seat's preflight adds to this section.

- **Workers (user, 2026-12-29):** Anthropic models only for SL-057. No pi, no
  quotient. Nothing was said of Codex.
- **Workspace:** the jj workspace of PHASE-01/EN-1, not the default one: other
  sessions work there. .doctrine/state is gitignored, so phase status and sheets
  live in the copy in that workspace.
- **The host shell belongs to the user's live desktop.** Its WAYLAND_DISPLAY,
  XDG_RUNTIME_DIR and DBUS_SESSION_BUS_ADDRESS are the live session's. The
  supervisor publishes to D-Bus and the systemd user manager, and clears values at
  teardown. Any run of it on the host (PHASE-05, PHASE-11) therefore has a private
  runtime directory and either stand-ins for dbus-update-activation-environment and
  systemctl or a private bus and no user manager. Never the live ones.
- **Not in the run:** scripts/promote, moving `stable`, loading anything into the
  live session, publishing, pushing.
- **Not established:** the gate and integration suite were not run at planning.
  PHASE-01/EN-2 is the baseline.
- **The workspace starts from a merge** of the plan's line and main 11f3607f, so the
  grid layout (IMP-256) is already in it. The rebase the handover expected is not
  needed unless main moves again. Landing is fast-forward only.

### User rulings before the run, 2026-12-29

- **PHASE-06/VH-1:** the look of orrery's own message is provisional. Finish
  everything else in PHASE-06, leave VH-1 open, and take PHASE-06 as complete for
  PHASE-07/EN-1 and what follows. The user judges it later; do not record it as
  accepted.
- **PHASE-12 runs unattended:** the Arch download and a VM window on the user's
  desktop are allowed. PHASE-12/VH-1 stays open for the user, and the guest is kept.
- **Network:** the planned downloads are allowed: pinned Lisp sources (PHASE-03),
  Arch packages and images (PHASE-10 to PHASE-12), Nix build inputs. Any other
  outward reach still halts the affected work. Nothing is published or pushed.

### Baseline, 2026-12-29 (PHASE-01/EN-2)

At 67325553, before any SL-057 code: `nix develop -c just gate` green (35903 and 488
checks, lint 0 warnings); `nix develop -c just integration` green (237 tests, 2044
checks, 19.7 s of a 25 s budget).

### PHASE-01, 2026-12-29: complete

Change wvzuttnl: protocols/, the search order, `rebuild-interfaces`
(vendor/cl-wayland-client/core.lisp), READMEs. Change vwuxwvvr: the drift check.
All criteria met.

- **The drift check:** `just protocol-drift` (scripts/protocol_drift.py) and
  `just package-test` (unittest over t/packaging/) are in `just gate`, which therefore
  needs python3 and $WAYLAND_PROTOCOL_DIRS, both in the flake's tools and projectEnv.
  Final runs with it: gate green (35932 and 488 checks, 7 packaging tests, lint 0
  warnings), integration green (20.0 s of 25 s). ruff check and pyright clean.
- **Evidence (VA-1):** gate green (35931 and 488 checks, lint 0 warnings); integration
  green (237 tests, 2044 checks); lint on an empty XDG_CACHE_HOME 0 warnings; system
  orrery built on an empty cache with WAYLAND_PROTOCOL_DIRS empty and both XDG data
  variables at /var/empty. The ten files were compared with the shell's by hand: equal.
- **Mutations:** protocols/ last in the roots, a rebuild that fills before all structs
  are allocated, and a reload that allocates again each fail their test. So do a
  drift check that stops at the first fault, one that accepts a file the environment
  lacks, and a generator that ignores the environment (the test-only protocols).
- The cold build prints undefined DESTROY-PROXY warnings from vendor/: ISS-047, known.

### PHASE-02, 2026-12-29: complete

Changes klrqmnpp (session start) and tryolxmo (clients' environment). All criteria met.

What later phases build on:

- **`orrery.session:run-session`** (src/session/main.lisp): removes a stale control
  socket, then MAIN. scripts/session.lisp calls only it. It does not set the paths.
- **`orrery.session:use-default-project-paths`** (src/session/projects.lisp): sets the
  registry and both export paths from the present home and XDG directories. PHASE-04
  calls it before `run-session`. No other defvar reads the environment at load.
- **Lines**, on MAIN's stderr, each at the start of a line and flushed:
  `orrery: managing <display>` and `orrery: startup-complete`. The second is posted, so
  their order is what River's answers make it: managing came first in every run, but
  nothing enforces it.
- **`orrery.wm:wm-running-p`**: River has not finished with the WM and no stop is pending.
- **Saved variables:** the header of src/session/client-environment.lisp is the format's
  only definition. `ORRERY_HAD_<NAME>` is `1` when NAME was set, anything else when it was
  absent; `ORRERY_OLD_<NAME>` is its exact value. In sh:
  `[ "${ORRERY_HAD_X+1}" ] || export ORRERY_HAD_X="${X+1}" ORRERY_OLD_X="${X-}"`.
  A launcher leaves a pair it finds, so the first to save keeps the user's value: this
  matters when a wrapped supervisor starts a wrapped manager. Every name with either
  prefix is withheld from clients.
- **scripts/session** states five names absent (`ORRERY_HAD_<NAME>=0`):
  LD_LIBRARY_PATH, ASDF, CL_SOURCE_REGISTRY, ASDF_OUTPUT_TRANSLATIONS,
  WAYLAND_PROTOCOL_DIRS. `*own-environment*` is gone; that script is the only list.
- **`checked-argv`** answers a bare program, and the `sh` of a shell command, as the path
  found on orrery's PATH. What a shell command names is searched on the client's PATH.

Evidence:

- **Final runs (VA-1):** gate green (35993 and 489 checks, 7 packaging tests, lint 0
  warnings); integration green (20.4 s of 25 s); lint on an empty XDG_CACHE_HOME 0
  warnings; scripts/check-config green on a fixture config directory with one form.
- **Mutations, each failing a test:** the script calling MAIN; no live-owner check; MAIN
  before the removal; startup-complete before the init file; no condition on it; one
  path left unset; an empty value as absent; an absent one as empty; private names left
  in; a bare program or `sh` unresolved; a name dropped from scripts/session; a name
  always withheld.
- An init file that fails has no test of its own: LOAD-INIT-FILE reports and returns.
- **A consequence of EX-5:** orrery started by hand in the development shell (a REPL, not
  scripts/session) now gives its clients the shell's LD_LIBRARY_PATH and Lisp variables.
- `doctrine slice verify-vt 57` passes PHASE-02 and calls PHASE-01's tests
  unattributable: the rebase broke that phase's recorded source range.
  `doctrine slice record-delta 57 PHASE-01 --start <wvzuttnl>- --end <vwuxwvvr>`, with
  commit ids, records it again; not done.

### PHASE-03, 2026-12-29: blocked on a permission, pins done

The pins and located licence texts are committed. The archive command, its tests and the
recipes are not written. The worker's brief, with the command's design, is the phase
sheet, `.doctrine/state/slice/057/phases/phase-03.md`.

- **What was denied:** auto mode refused two of the worker's commands as "Destructive or
  Unwanted Actions". One created t/packaging/support.py and test_archive.py, edited
  test_protocol_drift.py and ran `just package-test`. The other edited orrery.asd (a
  `:version`), flake.nix (git, gnupatch, bubblewrap, a bare sbcl) and the justfile (the
  quick and full split, ruff and pyright in lint) and ran `just lint`. Neither was retried.
- **The pins** (packaging/libraries.toml, TOML: tomllib and builtins.fromTOML): 17
  libraries, Quicklisp's files. Each unpacks to the hash the flake's nixpkgs pins, so the
  development shell and the release use the same sources. None needs a patch so far.
- **Four libraries ship no licence file**, not three: flexi-streams too. All four texts are
  the authors' own, in packaging/licences/. The unpacked global-vars, trivial-garbage and
  flexi-streams equal an upstream commit file for file, and their texts are the headers of
  their sources. closure-common equals commit e3c5f5f; its sources cite a COPYING that the
  repository held from its first commit (0a7fe86) until bfacce5 removed it. That is the text.
- **Uncommitted and never run:** packaging/release.lisp (the release's ASDF registry) and
  ruff.toml, left in the working copy.

### PHASE-06, 2026-12-29: complete, VH-1 accepted for now

Changes szvuxwor (wake service), yzlxkqnq (message), vozwkymq (report-to-user), nrnlzsyw
(commands state their programs), spksvslm (river test, docs). Every criterion is met except
**VH-1, which is open and not waived**: the look is provisional by the user's ruling.

**VH-1, 2026-12-29, later:** the user's words are "its ok for now". Accepted for now, no change asked.

**To see the message (VH-1).** In this workspace, `nix develop -c just nested` prints a
display name. Then, in a second terminal here, with that name in place of `wayland-N`:

```sh
nix develop -c sh -c 'CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" exec sbcl --noinform \
  --eval "(require :asdf)" --eval "(asdf:load-system :orrery)" \
  --eval "(orrery:start :display \"wayland-N\")" --eval "(orrery:spawn \"foot\")" \
  --eval "(defun say () (orrery.session:call-in-wm (lambda () (orrery.wm:show-message orrery.wm:*wm* \"screenshot-area needs slurp, which is not on PATH\"))))" \
  --eval "(say)"'
```

`(say)` at its prompt shows it again; `(orrery:stop)` ends it. It does not involve noctalia.
To judge: the look, the place (centred, a font size below the top or the bar) and the time
(`orrery.wm:*message-seconds*`, 4). Its picture in the shipped style was painted and
looked at: dark text on the focused bar's amber, a thin border, legible.

What PHASE-07 builds on:

- **`(orrery.wm:wake-at wm deadline)`**: a manage sequence at DEADLINE, an internal real time
  (`(deadline-after 2)`), from any thread. True, or NIL when no wake service runs, so that no
  wake will come. Never cancelled: decide on the WM thread, from the clock, whether anything is
  due. Several deadlines may stand at once, and one sequence may serve several.
- If the service ends after it accepted a deadline, it asks for one last sequence, with
  `(wakes-closed-p (wm-wakes wm))` true. The lock must treat that as its deadline.
- **`(orrery.wm:show-message wm text)`**: orrery's own message, on the WM thread, for
  `*message-seconds*`, in place of any before it. Not taken back when the unit fails. The lock
  calls it directly. Another thread posts: `(post-now wm (lambda () (show-message wm text)))`.
  There is no way to take a message away early; none was needed.
- **`(orrery.session:report-to-user message &key popup wm)`**, src/session/reports.lisp: stderr,
  noctalia for `*notification-wait*` (1 s), else SHOW-MESSAGE. Any thread; waits for nothing.
- **`(orrery.session::exit-code-within seconds process)`**: waits for a client, killing it when
  time is up. Never on the WM thread.
- **`with-programs`, `define-tool-commands`** (src/commands/commands.lisp): a command's programs,
  looked up at each call; a missing one is said on screen and refused. `lock-session` is still
  the noctalia line there: PHASE-07 replaces it. `spawn-on-own-path` runs a line on orrery's PATH.

Evidence:

- **Final runs, on spksvslm:** gate green (36299 and 489 checks, lint 0 warnings); integration
  green (242 tests, 2064 checks, 20.9 s of 25 s); perturb green; lint on an empty XDG_CACHE_HOME
  0 warnings. EN-1's gate was green before any change.
- **VA-1, by reading src/:** SHOW-MESSAGE has one caller, reports.lisp. The new defaults
  `*message-seconds*` and `*notification-wait*` are in scripts/perturb-defaults.lisp.
- **Mutations, each failing a test:** 14 of the wake service (order, early and late wakes,
  cadence, close, last request); the message's end, raise, wake and legibility; noctalia taken as
  always or never answering, its client not killed, the WM thread waiting; no program check, the
  client's PATH for a shipped line. VT-4 fails when SHOW-MESSAGE sets no wake.
- **Tests after code:** the workers of the wake service and report-to-user wrote tests and code
  together, so the mutations stand in for a red run there.

Known limits:

- A noctalia that shows a notification but takes over a second to exit gets orrery's message too.
- A missing program gives two lines on stderr: the report, and the refusal for a caller over the
  control socket.
- One failed request ends the wake service for every user of it; before, a held window's timer
  failed alone. A failed request means that river is gone.

For reconcile: DEC-453 is amended. SPEC-010 (chrome) and SPEC-001 lack the message and the wake
service, SPEC-009 describes OPEN-PICKER, not checked against its new argument, and SL-037's design names the ticker.

## Autonomy log

- PHASE-01: reloading after a rebuild is shown on viewporter, which has no events, so
  that no handler of orrery's is replaced (tier: decide).
- PHASE-01: the cold-cache test's child now has no protocol in its environment, so EX-2
  has a permanent test (tier: decide).
- PHASE-02: scripts/session is the only list of withheld names, so EX-4's and EX-5's
  *own-environment* means the names that list held (tier: decide).
- PHASE-02: the pair's format says that the first save stands (tier: decide).
- PHASE-02: open-terminal's command is resolved like any other argv, since the terminal
  may search another PATH than the one the command was checked on (tier: decide).
- PHASE-02: `just lint` shellchecks scripts/session (tier: decide).
- PHASE-03: flexi-streams joins the three libraries whose licence text is located
  (tier: decide).
- PHASE-03: designed, not built: the archive is an uncompressed tar, because a
  compressor's output changes with its version and the two digests must agree; 0.1.0 is
  stated once, in orrery.asd (tier: decide).
- PHASE-06: run before PHASE-03 to PHASE-05, as the plan allows: it needs only PHASE-02
  (tier: decide, by the seat's charter).
- PHASE-06: the ticker joins the wake service, though EX-2 would let it stay apart
  (tier: decide).
- PHASE-06: the client of an unanswering noctalia is killed after its second, so that a late
  one does not repeat the message (tier: decide).
- PHASE-06: a missing program is refused as well as shown, so that a caller over the control
  socket hears of it (tier: decide).
- PHASE-06: commands whose program is a setting (terminal, editor, file manager) and the file
  actions name what they miss by the same mechanism (tier: decide).
- PHASE-06: the message falls back to plain dark colours and a sans-serif font where the style
  has no opaque focused-bar fill or no font (tier: decide).

### User ruling during PHASE-01, 2026-12-29

- **Drift check:** auto mode denied the command that wrote it; the user then approved
  creating scripts/protocol_drift.py and t/packaging/test_protocol_drift.py, and adding
  their recipes to the justfile and to `just gate`.
- The user promoted this line while PHASE-01 was open, and rebased it: commit ids
  written before 18:39 that day are superseded; change ids still hold. main and stable
  may again be set on this workspace's head. Before editing, look: if a bookmark is on
  `@`, run `jj new` first, or the edit carries the bookmark with it.

### User ruling during PHASE-03, 2026-12-29

- Auto mode denied two commands of PHASE-03. The user then approved: creating
  t/packaging/support.py and t/packaging/test_archive.py; moving shared helpers out of
  t/packaging/test_protocol_drift.py; the edits to orrery.asd (version 0.1.0), justfile
  (quick and full packaging tests; ruff and pyright in lint) and flake.nix (git, gnupatch,
  bubblewrap and an SBCL without libraries, in the development shell only); and running
  `just package-test` and `just lint`.
- PHASE-03 runs in the jj workspace .worktrees/sl-057-archive, beside PHASE-06 in
  .worktrees/sl-057. The seat merges the two.

### PHASE-03, 2026-12-29: complete

Changes xmnolszz (the pins and located licence texts) and lqotttwr (the command, tests and
recipes). This replaces the "blocked" section above. All criteria met.

What later phases build on:

- **The command:** `packaging/archive.py OUTPUT [--revision REV | --tree DIR] [--libraries DIR]`,
  or `just release-archive OUTPUT …`. The default is the committed tree of HEAD, which in a
  jj workspace is `@-`. It prints `<sha256>  <OUTPUT>`; an error is one line and exit 1.
  `--tree DIR --libraries DIR` uses no network, no cache and no version control: that is
  the Nix form. Each library file is there under the last segment of its URL. It needs
  Python 3 (3.12 or later), `git` for a revision and `patch` only when a pin has a patch.
- **The layout,** under `orrery-0.1.0/`: orrery.asd, src, projects, vendor, protocols, bin,
  contrib, docs, README.md, both images, LICENCE-GPLv3.txt, packaging, scripts and t from
  the tree; `lib/<library>/`; `licences/<component>/`, with `licences/protocols/<name>.txt`.
  The list is `CONTENTS` in archive.py. A new top-level file that a later phase installs
  must be added there; the justfile and flake.nix are not in it.
- **packaging/release.lisp** is the release's ASDF registry. PHASE-04's build loads it.
- **An uncompressed tar.** The design asks for one archive digest and names no format, so
  this meets it. One compressed for distribution would need its own digest.
- **fiveam is not in the archive:** system orrery does not need it, but the source suite
  does. PHASE-11 must get it for the Arch container.

Evidence (VA-1):

- **The archive** of lqotttwr: sha256
  62e2c0633393c3fa1b64de05107747ff033191f9c4c18b5ea0b06814acce44ca, 20,510,720 bytes, the
  same by `--revision` and by `--tree`. It changes with any edit to its contents.
- **The offline build** used SBCL 2.6.9 without libraries, in bwrap with only `lo`, an empty
  home and cache, and an environment of HOME, XDG_CACHE_HOME and LD_LIBRARY_PATH. Every
  system it loaded, SBCL's own modules aside, came from the release.
- **Licences:** each pin's licence was compared with the text in the archive. The LLGPL
  exception of cxml and closure-common is the preamble of their COPYING.
- **Runs:** package-test 23 tests; gate green (35994 and 489 checks, 21 packaging tests run
  and 2 skipped, lint 0 warnings, ruff and pyright clean); integration green (20.5 s of 25 s);
  lint on an empty XDG_CACHE_HOME 0 warnings. From the unpacked archive, in the
  development shell: both unit suites, the quick packaging tests and integration are green.
- **Mutations, each failing a test:** no checksum on a stored file; patching before the
  check; the file's own mtime; its own mode; hard links kept; `--libraries` falling back to
  a fetch. An inherited ASDF registry is not detectable: the sandbox has nothing to inherit.

### Autonomy log, PHASE-03 continued

- PHASE-03: a missing library is shown by an empty directory mounted over it, not a
  deletion (tier: decide).
- PHASE-03: `just release-archive` is the command's recipe (tier: decide).
- PHASE-03: archive.py is 283 lines, over the sheet's own aim of 250; functions were kept
  small instead of joined (tier: decide).

### PHASE-07, 2026-12-29: complete

Change wzvpvssy. All criteria met.

What later phases build on:

- **`lock-session`** calls `(orrery.session:request-lock)`, from any thread. src/model/lock.lisp
  has the pure step, src/session/lock.lisp what acts on it. `*lock-wait*` (2) is the seconds each
  locker has; a test may shorten it.
- **The state is one value,** `(wm-lock-attempt wm)`: NIL, or an immutable attempt made anew for
  each phase. A timer or a failure carries the attempt it was made for, and one that is not EQ to
  the current attempt does nothing. session_locked ends the attempt as the event arrives.
- **`(orrery.wm:call-at wm deadline function)`**: FUNCTION is called on the WM thread in the first
  manage sequence at or after DEADLINE. When the wake service ends or has ended, that is the next
  sequence, so its end counts as the deadline.
- **`launch-found`, `watch-program`, `post-if-failed`** (src/session/session.lisp) launch a program
  found on PATH and post an item if it fails. report-to-user uses them too.
- **For PHASE-09 and PHASE-10:** locking needs noctalia or swaylock on orrery's own PATH.
  swaylock runs with no arguments, so with the user's configuration of it, and it needs its PAM
  service file to unlock.

Evidence:

- **EN-1:** the merged tree at pppqlusn, before any change: gate green (36298 and 489 checks, lint
  0 warnings), integration green (242 tests, 2064 checks, 20.9 s of 25 s). PHASE-06/VH-1 stays open.
- **Final runs, on wzvpvssy:** gate green (36377 and 489 checks, lint 0 warnings); integration green
  (243 tests, 2070 checks, 21.0 s); perturb green; lint on an empty XDG_CACHE_HOME 0 warnings.
- **VA-1, the real lockers:** nixpkgs' river 0.5.2, headless in a private runtime directory with no
  D-Bus address; swaylock 1.8.6; a stand-in noctalia that exits 0 and does nothing. `lock-session`
  launched noctalia at once and swaylock at 2.006 s; session_locked came at 2.034 s, 28 ms after
  swaylock's launch. A press while locked did nothing. A second swaylock exited 2, "Failed to lock
  session -- is another lockscreen running?", and the session stayed locked. Three seconds later there
  was no attempt and no message. Not shown: an unlock with a password, and the real noctalia.
- **VA-1, the keys:** src/commands/keymaps.lisp binds lock-session in both places: in
  shell-mode (l, Super+l, Super+Alt+l) and at root (Super+Ctrl+Shift+l).
- **Mutations, each failing a test:** no staleness check; the lock not ending the attempt; a client's
  exit 0 taken as failure; a repeat press starting again; river's word not read again; the closed
  wakes passed over; the timer rolled back with a failed unit; swaylock launched twice; the timer
  never waking.
- **Tests after code:** the table and CALL-AT's tests were red first. The applier's and the river
  test's first ran after the code, so the mutations stand in for a red run there.
- **Concurrency review (Opus):** no blocker. Its one finding, that no test held the timer across a
  rollback, is repaired.

Known limits, from the review:

- River reports a lock only when a manage sequence starts. A lock that lands during the very sequence
  in which a deadline is acted on brings a needless swaylock, which river refuses, or a "Lock
  unconfirmed" that is not true. The window is that one sequence.
- With the wake service dead and river alive, both lockers start almost together and "Lock
  unconfirmed" shows before either could confirm.
- Orrery stopped or restarted within the four seconds loses the attempt and its warning. A locker
  already started carries on.

For reconcile: no spec has the lock's behaviour. DEC-453's users of the wake service now include
CALL-AT.

### Autonomy log, PHASE-07

- PHASE-07: a deadline is a general primitive, CALL-AT, and not a step of the lock's own in MANAGE,
  so that the lock stays out of the WM layer (tier: decide).
- PHASE-07: a noctalia client that has not ended at its deadline is killed, as for a notification, so
  that it does not ask for a lock later (tier: decide).
- PHASE-07: a swaylock that cannot be launched at all is reported at the second deadline, like one
  that starts and fails (tier: decide).
- PHASE-07: lock messages go to stderr as well as on screen (tier: decide).

### PHASE-05, 2026-12-29: complete

Change mrsrwprx. All criteria met. The program is packaging/orrery_session.py; packaging/README.md,
"The session supervisor", has its command line, environment, files, limits and exit status.

What later phases build on:

- **Command:** `orrery-session [--manager PROGRAM]`; PROGRAM defaults to `orrery-wm` beside the
  launcher, by the launcher's own path, and gets no arguments. River re-executes the launcher by its
  absolute path with `--supervise SOCKET`, so the installed file needs its executable bit.
  `main(timings=...)` is the only way to change a timing.
- **For PHASE-09:** the hook is $XDG_CONFIG_HOME/orrery/ready. It must be executable and have a `#!`
  line; its output goes to the log. River's output goes to the log too, not to the terminal.
- **For PHASE-10:** the file's first line is `#!/usr/bin/env python3`. On Nix a wrapped script's
  sys.argv[0] is the unwrapped file, so `orrery-wm` must be beside that one, or --manager given.
  `river`, `dbus-update-activation-environment` and `systemctl` are found on PATH. A wrapper's saved
  pairs pass through to the manager and are restored for the hook.
- **For PHASE-11:** the log has `next start in N s` for each delay, `started ROLE (pid N)`,
  `orrery failed too often; ending the session`, and `ending river: REASON`.
- **For PHASE-12:** which of the two D-Bus brokers runs matters to the clear (below). Look at both D-Bus
  activation and `systemctl --user show-environment` after logout.

Evidence:

- **Final runs, on mrsrwprx:** gate green (36376 and 489 checks, 57 packaging tests, lint 0 warnings);
  integration green (243 tests, 2070 checks, 20.8 s of 25 s); lint on an empty XDG_CACHE_HOME 0
  warnings. No Lisp changed, so perturb was not run. The supervisor's 34 tests passed ten times in a
  row (24 s each) and once with 64 busy loops on 32 processors (50 s).
- **VA-1:** the supervisor with scripts/session as its manager on a headless river 0.6.0-dev, in
  private directories with no bus and stand-ins for the two publishing programs. `orrery quit`: the
  foot window came back with the same identifier and pid after 1.1 s, the first hook had ended and one
  ran. TERM then ended all with status 0; the launcher's runtime directory was gone.
  The shipped timings are compared with the design's in a test; ruff and pyright are clean.
- **Mutations, each failing a test:** in the stop, the deadlines, the marker reading, the channel, the
  history, the hook's order, the publishing and clearing, the pairs, and the end after an error.
- **Tests after code:** the first set was red only for want of the module, so the mutations stand in
  for most of its red runs.
- **Concurrency review (Opus):** no blocker. Repaired: an error in the outer mode left River running.
  Three gaps in the tests are closed.

Known limits:

- The outer mode does not wait for the supervisor. With a child that ignores TERM the clear comes some
  seconds after the return to the greeter, and could empty the values of a login made at once with the
  same display name.
- That dbus-broker passes activation variables on to the user manager, the reason for the clear's order,
  is from memory and was not checked here.
- A publishing program killed after its 2 s and stuck in the kernel would hold the supervisor.
- The log grows without limit: IMP-269.

### Autonomy log, PHASE-05

- PHASE-05: when the user manager names another display, D-Bus activation is left alone too, though
  EX-11 names only the user manager: its values are then that session's (tier: decide).
- PHASE-05: River's and the hook's output go to the session log (tier: decide).
- PHASE-05: publishing and clearing block, 2 s at most a program, while no child of the supervisor
  is alive (tier: decide).
- PHASE-05: a lost supervisor alone does not make the exit status 1, since at a normal logout River
  ends it first (tier: decide).
- PHASE-05: the supervisor's tests, 24 s, are in the gate's quick set (tier: decide).
- PHASE-05: IMP-269 filed (tier: defer).

### PHASE-04, 2026-12-29: complete

Change vzxvqsru: packaging/{build-image, build-image.lisp, image.lisp, check-image}, the probes
and ORRERY_TEST_SLY in flake.nix. src/ is unchanged. All criteria met.

What later phases build on:

- **Build:** from an unpacked release, `packaging/build-image OUTPUT SOURCE-DIRECTORY`, with
  `SBCL` naming the SBCL (default `sbcl`). About 12 s. SOURCE-DIRECTORY is where the release
  root will be installed (`/usr/share/orrery/src/` gives `.../src/src/session/main.lisp`).
  It uses a private, empty fasl cache: all files of an archive have one mtime, so ASDF
  would take fasls of an earlier build for current ones.
- **Start:** `orrery-wm` with no argument runs the session. `--version` makes every start
  step but the session, prints `orrery VERSION` and exits 0. Any other argument prints a
  usage line and exits 2, so a wrapper may pass only SBCL's runtime options, best closed by
  `--end-runtime-options`.
- **Failures:** a missing library gives one line, `orrery: cannot load NAME: ...`, and status
  1 in about 20 ms; an unreachable display gives a backtrace and status 1. A start that River
  refuses, because the last window manager is still leaving, exits 0 without
  startup-complete.
- **Check:** `packaging/check-image EXECUTABLE` starts it with `--version`. The build runs it;
  PHASE-10 can run it again after the packaging hooks. A stripped or truncated image fails.
- **Probes on an installed executable:** `python3 -B -m unittest discover -s t/packaging -p
  test_image.py` with ORRERY_IMAGE, ORRERY_IMAGE_SOURCES (default /usr/share/orrery/src/),
  ORRERY_CLI and ORRERY_TEST_SLY; packaging/README.md lists the tools they need, bwrap and
  strip among them. In docker they need seccomp=unconfined.
- **For PHASE-10:** the generated bindings name files under
  vendor/cl-wayland-client/generated/, which no archive holds, so M-. on one opens nothing
  unless the package installs them. ASDF's record of the bundled systems still names the
  build directory: nothing reads it, but makepkg may warn of $srcdir in the file.

What the save holds, and how each is made again:

| State | At the start |
|---|---|
| 48 native Wayland interfaces, addresses of the builder's memory | rebuild-interfaces; the old addresses are unreachable (heap search) |
| the three C libraries | closed before the save, and the build fails if one is open; loaded again by name |
| the one callback | in the image's own static space; valid as it is |
| project paths, ASDF's cache and registries | use-default-project-paths; UIOP's restore hook |
| the release's own registry, kept by ASDF as a parameter | forgotten before the save, or a user's (asdf:initialize-source-registry) would get it back |
| random state, GC threshold | set at each start |
| threads, locks, streams, descriptors, clocks, signals, locale, float traps | SBCL makes them again; compared below |

- **The comparison:** every bound variable of all packages, printed in the image and in a
  fresh SBCL with the same release loaded, under C and en_US.UTF-8. What differed is
  build counters, addresses made at each start, and *compile-time-types*, which holds only
  loaded types. A walk of the heap found no other foreign address, thread or descriptor.
- **The research's endless loop** did not recur: with the libraries closed, an uncaught error
  at start exits 1 at once.

Measurements (VA-1; nixpkgs' SBCL 2.6.9, headless River, one build):

| | 64 MiB | 157286400 bytes, as the checkout |
|---|---|---|
| resident memory when ready | 129 MB | 125 MB |
| after 2000 tree queries (286 MB allocated) | 162 MB | 255 MB |
| collections, time in them | 3, 3 ms | 2, 4 ms |

- One start to its version line takes 20 to 29 ms, sandbox included.
- **Recommendation:** keep 3072, 2 and 64 MiB. The lower threshold saves about 90 MB under
  load and its collections cost about 1 ms each. No variance.
- **Size:** 357 to 490 MB from build to build with nixpkgs' SBCL, about 50 MB of it live and
  the rest zeros that compiling leaves in the heap (gzip gives 22 MB); 62 MB on Arch in the
  research. Compiling in one process and saving from a second gives 245 MB. Not done: it
  costs disk space only.

Evidence:

- **Runs:** package-test 36 tests in 27 s; gate green (36 packaging tests, 14 skipped, lint 0
  warnings); integration green (241 tests, 20.4 s of 25 s); lint on an empty XDG_CACHE_HOME
  0 warnings.
- **Mutations, each failing a test:** no library handler; no source naming on load, or on
  compile-file; check-image ignoring the status, or the answer; no removal of an old OUTPUT;
  no private cache, or one left behind; no restore hook; no forgotten registry; no immutable
  registration; no project paths; no random seed; no GC setting; no runtime sizes; no
  sb-cltl2; no rebuild-interfaces; a first start that is killed. The last passed the two main
  session probes until the review: a session now fails if a start ends before it is ready.
- **Review (Opus):** six findings. Fixed: the hidden first crash, and a stray argument starting
  a second session. Documented: ASDF's build paths. Not fixed: the size; a user's compiled
  system that may outlive an upgrade; SBCL's own endless loop when started in a deleted
  directory, which a bare SBCL has too.
- **Not run:** Arch, and an installed image (PHASE-10 and PHASE-11). The control stack size is
  the runtime's setting, not measured in a thread.

### Autonomy log, PHASE-04

- PHASE-04: the executable takes `--version` and refuses other arguments; the design names
  no command line (tier: decide).
- PHASE-04: SLY's sources join the development shell as ORRERY_TEST_SLY, for the slynk probe
  only (tier: decide).
- PHASE-04: a private fasl cache for each build, for the reason above (tier: decide).
- PHASE-04: the size of the nixpkgs image is left as it is (tier: decide).

### The merge of PHASE-04 with PHASE-05 to PHASE-07, 2026-12-29

Change qompolyp, unchanged: `just gate`, `just integration` (243 tests, 2071 checks, 20.8 s of 25 s),
`just package-test` (70 tests, the image probes among them) and `just perturb` are all green. The
saved image needed no repair for the wake service, the lock or the message.

### PHASE-08, 2026-12-29: complete

Changes zrvryupq (the wheel warning, the restart key, stock River) and ozynquuq with its follow-up
(the suites). All criteria met. packaging/README.md, "The suites", has the commands.

Totals (VA-1), on the final code:

| River | Run | Tests | Checks | Failed | Skipped | Time |
|---|---|---|---|---|---|---|
| fork, 0.6.0-dev | source | 247 | 2102 | 0 | 0 | 21.3 s of 25 s |
| nixpkgs' 0.5.2, unpatched | source | 247 | 2055 | 0 | 5 | 19.7 s |
| fork, 0.6.0-dev | external, the real image | 26 | 376 | 0 | 0 | 3.7 s |
| nixpkgs' 0.5.2, unpatched | external, the real image | 26 | 376 | 0 | 0 | 3.5 s |

The five skips on 0.5.2, each named in the report with the global it lacks:

| Global | Tests |
|---|---|
| river_axis_bindings_v1 | a-wheel-step-runs-the-command-of-its-direction |
| river_activation_manager_v1 | activation-places-a-held-window-in-the-spawns-context, a-held-window-is-not-released-when-its-wake-asks-for-nothing, spawned-foot-is-claimed-by-pid-and-a-stranger-is-released-by-its-wake |
| river_workspace_manager_v1 | bar-shows-contexts-and-its-activate-switches |

What later phases build on:

- **Recipes:** `just integration [stock]`; `just external EXECUTABLE [IMAGE [stock]]`. IMAGE is what a
  wrapper starts, as Nix's will be; without it a wrapper is refused. The external run has the 26 tests
  that launch orrery, one of them with a real foot window (a-launched-session-maps-a-real-terminal).
- **For PHASE-11, without just,** from the root of the unpacked archive, tried here on the stock River
  with nixpkgs' plain SBCL and an empty cache and home (247 tests, 5 skipped; external 26):

      export CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//:$PWD/lib//:"
      export WAYLAND_PROTOCOL_DIRS=/usr/share/wayland-protocols:/usr/share/wlr-protocols
      export XDG_DATA_HOME=/var/empty SHELL="$(command -v sh)" ORRERY_RUN=/path/to/script
      sbcl --noinform --non-interactive --eval '(require :asdf)' \
        --eval '(asdf:test-system "orrery/integration")'

      export ORRERY_EXECUTABLE=/usr/lib/orrery/orrery-wm    # the installed path
      sbcl --noinform --non-interactive --eval '(require :asdf)' \
        --eval '(asdf:test-system "orrery/external")'

  - ORRERY_RUN is a script that sets PATH and then runs `exec "$@"`; only the source run needs it.
  - Needed: `sbcl` on PATH, river, foot, wtype, jq, socat, coreutils, the wayland-protocols and
    wlr-protocols XML, a font, and FiveAM with its own libraries (asdf-flv, trivial-backtrace and
    alexandria, which is in lib/). FiveAM's place goes in CL_SOURCE_REGISTRY if ASDF's own
    configuration does not name it. The Arch paths above are from memory, not checked.
  - XDG_CACHE_HOME must be fresh for each archive, as for the image's build.
  - The external run needs all of that too, since it loads the tests; the executable does not.
- **For PHASE-09 to document:** on a river without river_axis_bindings_v1 every session with the
  shipped keymap prints one warning on stderr that names 12 wheel bindings. EX-1 asks for it.
- **For PHASE-10:** on Nix pass the wrapped image as IMAGE.

EX-6, the control:

- Every launch goes through SESSION-COMMAND, which refuses a test that is not in the :external suite. In
  an external run the session's init file first writes the target of its own /proc/self/exe and then
  loads the fixture's. A launch that never reports is a failure.
- Against the real image: scripts/session in its place, and a wrapper that starts scripts/session, fail
  all 26 tests, 29 launches in all, each with "a launched session runs .../bin/sbcl, not the image ...".
  A wrapper that starts the image passes all 26.

Evidence:

- **Final runs:** gate green (36405 and 489 checks, 0 warnings); integration green on both rivers;
  external green on both; perturb green; package-test 70 tests; lint on an empty XDG_CACHE_HOME 0
  warnings. src/ did not change after the image was built.
- **EX-2:** src/commands/keymaps.lisp binds Super+Ctrl+Shift+F12 to quit, which nothing else used, and
  docs/keys.md says so. No test names it.
- **Mutations, each failing a test:** a warning at every install, one for each seat, one although the
  global is there, none at all; keys dropped with the wheels; a probe that always says no; skips not
  recorded; failures counted as skips; lost tests hidden; an identity check that accepts all, that
  compares an unresolved path, or that never hears from a launch; a relative executable accepted; a
  launching test not declared external.
- **Two faults found on the way.** MESSAGE-TEXT, of PHASE-06 and PHASE-07, was defined in both
  t/lock.lisp and t/chrome-applier.lisp, so the tests of the drawn message read the requested text
  instead. Renamed, and they pass on what is drawn. The cold-cache tests did not look in a release's
  lib/, so they failed from an archive without system libraries.
- Three older pairs remain, FOCUSED-AFTER (CHR-053), RECT-FORM and LINK-TO: IMP-043 would make lint
  find them.
- The unit suite takes 15 to 17 s and was as far over its 5 s budget at the baseline: CHR-027.

### Autonomy log, PHASE-08

- PHASE-08: a launched process reads its own /proc/self/exe, instead of the test reading /proc/PID/exe,
  since some sessions end before a test could look (tier: decide).
- PHASE-08: a wheel first bound later on a connection, by a mode or a changed keymap, is named then,
  alone (tier: decide).
- PHASE-08: a run of no tests, and a test without a single check, fail (tier: decide).
- PHASE-08: a skip is decided by a connection of the test's own, not by what orrery bound (tier: decide).

### PHASE-09, 2026-12-29: complete

The starter files (packaging/examples/init.lisp and ready), the README's Install section, and
docs/session.md, keys.md, projects.md, control-socket.md and contrib/noctalia/README.md for an
installed orrery. All criteria met.

**What the documents promise, for PHASE-10 to meet or correct:**

| Promise | Where |
|---|---|
| `python packaging/archive.py packaging/orrery-0.1.0.tar`, then `makepkg -si` in packaging/: the PKGBUILD takes the archive of that name beside it | README, Arch Linux |
| flake output `packages.<system>.orrery`, with `providedSessions`; `orrery` on PATH from `environment.systemPackages` | README, NixOS |
| `environment.pathsToLink = [ "/share/orrery" ]` gives /run/current-system/sw/share/orrery, so everything shared is under share/orrery | README, NixOS |
| a session named Orrery at the login screen; `orrery-session` on PATH; `orrery-wm` | README, First login; session.md |
| /usr/share/orrery/examples/init.lisp and /usr/share/orrery/examples/ready | README |
| /usr/share/orrery/src/, with src/commands/keymaps.lisp below it; its generated protocol code absent | keys.md, session.md |
| /usr/share/orrery/noctalia, a noctalia path source holding picker/ and keys/ | contrib/noctalia/README.md |
| both packages bring river, foot, jq and socat, `orrery` and `orrery-project-files`; not `orrery-project-for`, nor orrery.el | README, projects.md, control-socket.md |
| the Nix package runs the river fork, and its orrery, orrery-project-files, preview and follow carry their tools (fd, jq, mktemp, grim, ImageMagick, socat) | README, projects.md, contrib |
| on Arch grim, imagemagick, fd, wl-clipboard, both portals and the lockers are the user's to install | README, projects.md, contrib |
| the packages install the libraries' licences | README, Licence |

The design gives the examples and src paths; share/orrery/noctalia is from raw/defaults.md section 6.

**Tried:** an archive of the working tree and its image, under packaging/orrery_session.py on nixpkgs'
river 0.5.2, headless, with a private runtime directory, an empty home, no bus and stand-ins for
the two publishing programs. Seen: start-slynk from init.lisp with :asd (listening on 127.0.0.1);
the wheel warning at each start, 12 bindings; a hook without `#!` and one without its executable
bit, both `cannot start hook`; the hook's output in the log, and ORRERY_SOCKET in it; the example
hook without noctalia (status 127, harmless); five `orrery quit` in a row with the foot window kept;
the missing-tool message and "Screen still unlocked. Start Noctalia or install swaylock."; the copied
starter file; `orrery exit-session`, status 0 and the variables cleared. Both `install` commands ran
on the archive's files. River's code confirms the layer surface closed without a window manager.

**Not tried:** makepkg; the NixOS module; the greeter; the three noctalia plugin commands on an installed
path; a real noctalia as the hook; /etc/environment and sessionVariables; the portals; swaylock's PAM
line (nixpkgs' own modules set the same); orrery.el against an installed session; sly-connect from Emacs.

Evidence:

- **VT-1:** fails with one form uncommented in the file, and with a misspelt package in a commented form.
- **VA-1:** read against raw/defaults.md section 7: each point is answered, or outside EX-3 to EX-6 (the
  default font in configuration.md; GLIVER-VS-ARGEN.md, which PHASE-10 should not install).
- **A second reader** (Sonnet, as a new Arch user, then NixOS and Emacs) made 26 points. 22 were acted
  on. Left: three on the README's introduction and Status, the author's own prose, and one against
  "strongly recommend", which is DEC-508's wording.
- **Runs:** gate green (0 warnings); package-test 70 tests; integration green (247 tests, 21.3 s of 25 s);
  lint on an empty XDG_CACHE_HOME 0 warnings. No file of src/ changed, so perturb was not run.
- `just readme-index` had been stale before this phase; its update (SPEC-007 to 010, RFC-009 to 013,
  ADR-006) is in the commit, and running it again changes nothing.

### Autonomy log, PHASE-09

- PHASE-09: the README's "Requirements", "Try it" and "Use it for real" became Install, a checkout trial and
  a link to session.md, so that each fact has one home (tier: decide).
- PHASE-09: keyboard layout, monitors and portals are documented though no criterion asks: a new user
  is stuck without the first (tier: decide).
- PHASE-09: the README links https://github.com/davidlee/orrery.el, from that repository's remote. The
  user says that it is public, 2026-12-29 (tier: decide).

### PHASE-10, 2026-12-29: complete, with one change denied

Changes llzyusxq (installer and comparison), zwkykxpm (Nix package), wysstrrw (Arch package and
containers), kppuqmss (a fix in src/wm/paint.lisp). evidence.md has the digests, versions, probes, namcap
and the check against SPEC-009, DEC-119 and DEC-383. All criteria met.

**Denied by the permission check, not done another way:** in t/packaging/support.py, to have
`installation()` run packaging/install in place of build-image and a copied CLI, keeping one build for the
whole run; and in t/packaging/test_image.py, to have test_definitions_name_the_installed_source check that
every file named is installed. The cost: the built-here probes test an image that the installer did not place, a
run builds twice, and the second check was made once, by hand (evidence.md). VT-2 makes its own
installation in test_packages.py. The user may allow the change.

**A fault that only Arch showed:** SBCL runs with float traps on, and fontconfig 2.19 overflows as it matches
a font, which ended the drawing of the on-screen message. CALL-WITH-CONTEXT now masks the traps.

What later phases build on:

- **Kept** in .doctrine/state/slice/057/packages/: the archive, the Arch package, their digests and all logs.
  Docker images orrery-sl057-build and orrery-sl057-clean. The Nix package is a store path without a root:
  `nix build .#orrery` makes it again.
- **Use `.#orrery`, not `path:$PWD#orrery`,** after a `jj st`: the second takes ignored files too, and gives
  another store path for the same archive.
- **Containers:** packaging/arch/containers `build` and `probe`; `inside` is what they run. PHASE-11's suites
  get a Dockerfile stage on `build` (FiveAM, wtype, wayland-protocols, wlr-protocols, a font). They need
  /dev/shm exec. ORRERY_TEST_SLY must be set, as the development shell does.
- **/proc:** docker masks part of it, so bwrap cannot mount a new one, whatever the user. With
  ORRERY_SANDBOX_PROC=bind the tests' sandbox binds the container's. docker was not loosened beyond
  seccomp=unconfined.
- **On Arch orrery-wm is /usr/bin/orrery-wm,** not in /usr/lib as PHASE-08's example has it. On Nix
  ORRERY_EXECUTABLE is bin/orrery-wm and the image bin/.orrery-wm-wrapped.
- **The launcher under Nix:** argv[0] is bin/.orrery-session-wrapped, beside the wrapped orrery-wm, so no
  --manager is needed. A headless login test shows it.
- **Both builds print 48 "redefining ... in DEFMETHOD" notices** while they load the bindings' default
  methods and then orrery's. scripts/lint.lisp leaves such notices out. For PHASE-11/EX-5.
- README now says `makepkg -sic`: pkg/ and src/ left in packaging/ would go into an archive made with --tree.

Not tried: README's three Arch commands as written, in a checkout (makepkg installs with sudo): the same
PKGBUILD and archive were built in the container. The NixOS module. aarch64.

### Autonomy log, PHASE-10

- PHASE-10: EX-1's "no staging or build directory in an installed file" is taken as VT-2 has it, text files
  and definition sources. orrery-wm still holds both names, which nothing reads (tier: decide).
- PHASE-10: dependencies are installed as the docker images are built, and the build runs with
  `--network none`, in place of a disconnect (tier: decide).
- PHASE-10: the generated bindings stay out of the packages, as docs/session.md says; the design does
  not name them (tier: decide).
- PHASE-10: the test sandbox may bind /proc, by a stated variable only (tier: decide).
- PHASE-10: float traps are masked in CALL-WITH-CONTEXT, in src/, since EX-7 failed without it (tier: decide).
- PHASE-10: the size probe reads the stack size as 32 bits, its width in SBCL 2.6.11 (tier: decide).
- PHASE-10: the PKGBUILD has no Maintainer line: a name and address are the user's to give (tier: defer).

### User rulings before the final packages, 2026-12-29

Asked by the seat after PHASE-10, answered by number ("1. yes", "2. dav@davlee.com", "3. yes",
"4. its ok for now"):

- **The change denied in PHASE-10 is allowed:** `installation()` in t/packaging/support.py runs
  packaging/install, and t/packaging/test_image.py checks that every source file the image names is installed.
- **The PKGBUILD's maintainer** is the address dav@davlee.com alone. No name was given.
- **orrery.el's repository is public,** so the links to it stay.
- **PHASE-06/VH-1:** accepted for now, as PHASE-06 has it.

### PHASE-11, 2026-12-30: complete

Changes lmmysmqz (tests, one installation), tynyywro, xvkovuxt and tsmxkpvm (suites without just, containers), and
run-evidence beside this file. evidence.md has every result. All criteria met.

What PHASE-12 builds on:

- **The package under test:** .doctrine/state/slice/057/evidence/arch-build/orrery-0.1.0-1-x86_64.pkg.tar.zst,
  SHA-256 c56e4cdf5bfe62c2ab6c3ecefa08fa2bed737d31be8d7b67aa4cc90cdcabf1d5. In a clean guest:
  `pacman -Syu`, then `pacman -U PACKAGE`, which takes its dependencies from Arch's repositories.
- **scripts/setup-arch-guest is in the archive** (scripts/ is), so adding it changes the digest, though not one
  installed file. EX-6 then asks for a rebuild: run-evidence does it all in 15 minutes.
- **init.lisp can run before `orrery: managing` is written.** An init that crashes at once is then logged as "before
  managing". It is a failure either way.
- Not run headless: a bus, a user manager, a screen, a portal, a greeter.

Known limit: some definitions made as a fasl loads (in cffi, bordeaux-threads, closure-common, the client's core and
src/foreign/{cairo,statx}) name the .fasl, not the .lisp, so M-. on those would probably find no file. Inferred
from the names in the image, not tried. The source test accepts these when the .lisp is installed.

Mutations, each failing its test: a changed delay, a delay served late, a clean quit counted as a failure, a
readiness limit that covers init, and one source file left out of the installer.

Worker: one Sonnet (tests transcribed from criteria), good at the first attempt.

### Autonomy log, PHASE-11

- PHASE-11: the evidence script is in the slice's folder, outside the archive (tier: decide).
- PHASE-11: scripts/release-suite ships in the archive, in place of README's list of exports, since both the container and the host run them (tier: decide).
- PHASE-11: the external cases also ran with the Nix package on stock River (tier: decide).
- PHASE-11: the 48 redefinition notices stay: POL-001 excludes them and the baseline has the same (tier: decide).

### PHASE-12, 2026-12-30: complete, VH-1 accepted

Changes nxzlymmx (scripts/setup-arch-guest, documents), vluqxprt (status 2) and wmnonyvz (a test). evidence.md, "A
login on a clean Arch machine", has each observation; pictures are in evidence/. EX-2 to EX-6 were all observed.
Two faults were met and repaired: a failed session left a black screen under SDDM, and the documents did not say that
sharing the screen needs a menu program.

- **EN-2:** quickemu ran the guest without a window; the screen and keys went through QEMU's QMP socket.
- **Closing runs (EX-8), on wmnonyvz,** the last change to any file in the archive: gate 36414 and 489 checks and
  91 packaging tests; integration 247 tests, 2102 checks, 22.0 s of 25 s; perturb pass; lint on an empty cache 0
  warnings; package-test 91 tests, 14 skipped. All 15 steps of run-evidence passed.
- **Red first:** the tests of status 2 failed 16 times before the change. The small-pipe failure was reproduced
  before its repair.
- **Known limit:** a supervisor that is killed outright clears no published variable; the user manager's own end,
  10 s after the last logout, does. With lingering they stay until the next login overwrites them.

#### To repeat the login (VH-1)

The guest is in ~/.local/share/orrery-sl057-guest (4.9 GB). It is off, and shares nothing of this machine.

1. Run `~/.local/share/orrery-sl057-guest/start`. A window opens with the login screen in about 20 seconds. The guest is as
   scripts/setup-arch-guest left it: nobody has logged in.
2. Your own orrery takes Super first. With the guest's window focused, press Super+Shift+Escape in it: your
   passthrough mode then sends it every key. The same chord leaves the mode, and reaches your orrery, not the guest's.
   (This is from docs/keys.md; it was not tried with this window.)
3. Choose the account ORRERY with the right arrow, check that Session says Orrery, type the password `orrery`, Enter.
   The screen is black and empty.
4. Super+Return twice: two terminals, side by side, the new one with the bright border. Super+Left moves the focus.
   Super+Alt+space: a line at the top says that noctalia is missing. Super+q closes a window.
5. Type something, then Super+Ctrl+Shift+F12: the windows blink and come back, text and all.
6. `sudo` is for the account `arch`, password `arch`: `su - arch`, then `sudo pacman -Syu noctalia`. Then README's "Copy the
   examples", and Super+Ctrl+Shift+F12: the bar appears, once, however often you restart.
7. `orrery exit-session` in a terminal: the login screen returns.

`start again` keeps what you did; a plain `start` begins afresh. `start used` is the guest of the observations, with
noctalia, Emacs with SLY, Firefox (/tmp is empty after a restart: copy files/share.html in again) and, in the
Session list, "Orrery, faults" for the account DISPOSABLE, password `orrery`: it fails three times in 66 seconds and returns to
the login screen. To shut down, use the button at the top right of the login screen. SSH from this machine only:
`./on arch COMMAND` in that directory, with a key made for the guest. When it has served, delete the directory.

**VH-1, 2026-12-30: accepted.** The user logged in to the kept guest: "i logged into arch and it seems to work ok". Shown
the criterion and the steps above, the user answered "yep pass". Which of the steps they repeated was not said.

#### For reconcile (EX-8)

| Text | What the slice changed |
|---|---|
| PRD-003 OQ-5 | distribution: an Arch and a Nix package of one archive |
| ADR-001, DEC-001 | the protocol XML is in the repository, and bindings are generated from it |
| SPEC-001, DEC-426 | the start is shared by the checkout's script and the saved executable; orrery-session supervises an installed one |
| SPEC-009, DEC-119, DEC-383 | no mismatch (PHASE-10). SPEC-009's Packaging can name share/orrery/noctalia |
| SPEC-010, DEC-453 | orrery's own message, and its use of the wake service; since PHASE-07 also CALL-AT |
| no spec | the lock's behaviour (PHASE-07); the session supervisor and the packages, unless SPEC-001 takes them |
| commitment-ledger.toml | its variances |
| DEC-512 | says nothing of the exit status: 2, never 1, is a fact of SDDM's worth adding |

### Autonomy log, PHASE-12

- PHASE-12: SDDM is the guest's display manager, for being common and graphical (tier: decide).
- PHASE-12: a failed session ends with status 2, not 1. No design text or criterion states the status (tier: decide).
- PHASE-12: docs/session.md documents the portal's menu, with noctalia's as the example (tier: decide).
- PHASE-12: the disposable faults ran from a session entry and an account of their own, with orrery-wm itself started on dead displays; the installed files were not changed (tier: decide).
- PHASE-12: SLY was copied from this host's Emacs, since MELPA is not among the ruled downloads (tier: decide).
- PHASE-12: no worker was used: the phase's work was observation, and its code a few lines (tier: decide).
- PHASE-12: ISS-089 and IMP-270 filed (tier: defer).
