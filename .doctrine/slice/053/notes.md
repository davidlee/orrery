# SL-053 notes

## Design review, 2026-12-24

RV-302 is concluded with all fourteen findings verified. Orrery.93 reviewed the current materialised sections. The reload/exports seam, picker resolution, startup reporting, migration compatibility and specification ownership were examined across the initial pass and repairs. The final focused check verified REV-057's shared-state clarification without changing design.md. No further design pass is needed for this version. The design has not been implemented, so the plan must retain the independent library, concurrent reload and staged publication witnesses, application argv/cwd tests, and paired deployment check. REV-057 requires separate user approval and application before the implementation phase that depends on its handoff.

## Plan, 2026-12-24

The user approved REV-057; it is applied to ADR-002 (70a728ab). The flake's SBCL has bordeaux-threads (6a715fff). The plan has eleven phases. The plan reviews RV-303 (commitments) and RV-304 (sequencing) are concluded with all ten findings verified. Two things an implementer must know first: how names may land while the personal config is unmigrated (plan.md, Keeping main promotable), and the choices made where the design was open (plan.md, Choices the design leaves open).

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-24. Read this before starting a phase.

- **Where.** jj workspace `sl-053` at `/home/david/dev/orrery/.worktrees/sl-053`, based on 84884111. All edits, builds and doctrine commands for this slice run there. The default workspace (`/home/david/dev/orrery`) belongs to other sessions (SL-054, SL-055): never write to it. Phase sheets and phase status live in this workspace's own `.doctrine/state/`.
- **Workers (user ruling).** Anthropic subagents, not pi. No quotient runs; no form probe was made.
- **Version control is jj**, never git for writes. Commit by path: `jj commit <paths> -m …`. Do not move `main` or `stable`, promote, push or rebase; landing is the user's. `doctrine` and `.doctrine` commits are separate from code commits.
- **Host gate.** From the workspace root: `nix develop -c just gate` (about 40 s), `nix develop -c just integration` (about 20 s, budget 25 s), `nix develop -c just perturb`, `nix develop -c just check-config`. The inherited shell is stale and its `CL_SOURCE_REGISTRY` names the default checkout, so a bare `sbcl` tests the wrong source; go through `just`, which sets it.
- **Baseline at 84884111.** gate, integration (220 tests, 1637 checks) and check-config pass. perturb was not run.
- **New doctrine ids (user ruling, 2026-12-24).** Backlog items and other new records are created in the default checkout, `/home/david/dev/orrery`, so that ids do not collide when the slices merge. Only the seat does this: leave the item's text in the Autonomy log, and the seat mints it there and adds the id here. This is the one permitted write to that tree.
- **SL-054 is merged in (2a7975c0, 2026-12-24).** It landed on main as b2a39978 by user ruling, before its audit. This line merges main instead of rebasing, so that the commit ids in `boundaries.toml` stay valid; only the seat merges, between charters. gate, integration (227 tests, 1918 checks, 17.7 s), check-config and perturb pass on the merge. Its audit may still send small fixes to main. In `src/commands/commands.lisp` the focus commands now bind their seat through `focusing-seat`; `with-pad-departures` is `with-overlay-departures`; a seat with no focus history gets a keyboard window whenever one is open.
- **River lock, shared with SL-054.** Every run that starts a river (integration, perturb, check-config, a single headless test) goes through one lock: `flock -w 540 /run/user/1000/orrery-river.lock nix develop -c just integration`. Exit 1 with no output means the lock was busy: run it again. Give the command a 10-minute timeout; run perturb in the background if waiting and running may exceed that. Never nest the lock. `just gate` needs no lock. Repeated flakiness runs release the lock between runs.
- **Never** reload or restart the live session, or run a nested session on the user's desktop.
- **Personal config is in git (user ruling, 2026-12-24).** `~/.config/orrery` is tracked by the repository at `$HOME` (a sparse checkout), so PHASE-10 needs no separate backup: this waives the backup in PHASE-10/EN-2, and git history is the rollback copy. Before the first edit, check that every file to be changed is tracked and clean, and record the commit to roll back to. Commit there with git, by explicit path only (`git commit <paths>`); never `git add .`, never push.
- **PHASE-10 has the config to itself (user, 2026-12-24).** Roll back to a8029759 in the `$HOME` repository; everything but `projects.local.lisp` was tracked and clean there. It includes the IDE-042 desktop work, which the migration must preserve on both branches: `desktop.lisp`, `bin/desktop-picker`, `bin/firefox-tabs`, `bin/orrery-dired.el`, the `desktop.lisp` load in `init.lisp`, and the bindings Super+e b and Super+Ctrl+Return. `git status` hides untracked files there; use `git ls-files --others .` in the config directory.
- **Exception: `projects.local.lisp`** (the private declarations) is not tracked, so git cannot restore it. PHASE-10 only copies from it and never edits, moves or deletes it. Do not commit it, or its copy at the new path, to any repository without the user's word.
- **PHASE-11 is outside this run**: it needs the user's promotion and restart.

### PHASE-01, done 2026-12-24 (0eba5061)

- **Evidence (VA-1).** Entry baseline as above (EN-1). `nix develop -c just gate` green: 31150 unit checks, 269 in `orrery/projects-tests`, 0 lint warnings. A probe of 29 mutants of the library, one per rejection and rule, left no survivor.
- **Wiring.** `orrery/projects` depends on `com.inuoe.jzon` and `bordeaux-threads`; `orrery` depends on it. `just test` runs `orrery/projects-tests` in a second process; `scripts/lint.lisp` counts both systems.
- **Names added to the design's API:** `native-pathname (text &key directory)`, which every probe and file operation uses; `declaration-error` with readers `-record`, `-field`, `-problem`, `-other-record`.
- **Library internals:** `build-snapshot (thunk generation)` is the one builder, `publish-snapshot (snapshot registry)` the one way to install.
- **Trap.** `doctrine slice phase --status completed` and `record-delta` write `boundaries.toml` in the default checkout unless this workspace has its own under `.doctrine/state/slice/053/`. It now has one. Completing PHASE-01 left one row in the default checkout's copy; this workspace's row is the right one.
- The unit suite reports about 10.8 s against its 5 s budget. That predates the slice: the baseline gate at 84884111 reported 10.7 s.

### PHASE-02, done 2026-12-24 (4866e25d)

- **Evidence (VA-1).** `nix develop -c just gate` green: 423 checks in `orrery/projects-tests`, 0 lint warnings. `nix develop -c just integration` green: 220 tests, 1637 checks, 16.3 s. Mutation probes of the lock, base check, replacement order, spent candidate, staged cleanup and escaping were all caught, except the gap below.
- **Host interface (PHASE-03).**
  - `(prepare-project-reload &key registry file json-path toml-path)` gives a candidate; `commit-project-reload` and `reload-projects` return the published snapshot, `export-projects` the snapshot it wrote; `discard-project-reload` returns nothing.
  - Conditions, all `error`: `missing-declarations-error` (`-path`), `superseded-error` (`-base`, `-current`), `replacement-error` (`-destination`, `-replaced`, `-cause`), `declaration-error`. Coincident or unusable output paths and a spent candidate are plain errors. Errors from the declaration file and from staging pass through unchanged, so the host adds the file's path to its status.
  - A failed or superseded commit spends the candidate: a retry prepares again. Discard never waits for a commit and does nothing to a spent candidate, so it is safe in any unwind.
- **For PHASE-03 to consider.** A thread killed between prepare's return and commit's start leaves a hidden `.projects-XXXXXXXX` file. An output path equal to the declaration file is not refused and would overwrite it. SBCL prints to stderr when a declaration file fails to load.
- **For PHASE-04.** Use `orrery.projects:native-pathname` for probes; pass literal strings to argv and the child's directory.
- **Paths.** Relative file and output paths are taken from the home directory, like every path in the library.
- **Test support** is in `projects/t/fixtures.lisp`: `with-site`, `declare-projects`, `reload-site`, `changes-nothing`, `signalled`. FiveAM's `signals` hides an outer `handler-bind`; put it inside.
- **Evidence gap.** No test shows that an export checks the generation captured before staging rather than after, or that no lock is held during staging: both would need a hook between staging and the mutex. The code shows both.

### Seat rulings for PHASE-03, 2026-12-24

- An output path that is the declaration file is refused, by the library's existing check for coincident output paths. It would overwrite the user's only copy of their declarations. PHASE-03's first commit, with a test.
- A leftover `.projects-XXXXXXXX` file after a killed thread is accepted unless the design says otherwise: it is hidden, small and harmless. No sweeping mechanism.

### PHASE-03, done 2026-12-24 (0eda80fa, a56e52b4, 49f258b6)

- **Evidence (VA-1).** `nix develop -c just gate` green: 31515 unit checks, 439 in `orrery/projects-tests`, 0 lint warnings. `integration` green: 226 tests, 1907 checks, 17.5 s. `check-config` clean against the unmigrated config; it prints the expected redefinition of `reload-project-registry`, whose old version wins there until PHASE-10. The project-host suite passed 60 of 60 runs in five parallel processes under load. 11 mutants of the host (tickets, limit, busy, gate, retirement, discard, status, debugger hook) were all caught. `~/.cache/orrery/projects.json` is unchanged (0f1148f0). `perturb` passed before the last fixture changes; PHASE-09 runs it again.
- **Export rule (EX-9).** The facade gained only `reload-project-registry` and `project-registry-status`. The three settings and the functions below are exported from `orrery.session` alone.
- **Shape.** One `project-host` per WM (slot `wm-project-host`, machinery). The ticket is the load object, compared with `eq`. Lock order: host gate, host lock, registry commit mutex. The WM thread never takes the gate. `tear-down` retires the host; `stop` and `main`'s cleanup then pass the gate.
- **Review.** A read-only Opus review found no defect in the concurrency. It found that the unit suite could run the user's own `noctalia` when a test's directory went before the launch; fixed by launching the path that was looked up. Those earlier runs named a display on which no noctalia listens, so no notification should have shown (inferred from its source).
- **For PHASE-04.** `launch-client (wm argv &optional token)` in `src/session/session.lisp` launches literal argv as a client of the session, and `launch-shell` is built on it: extend it with the directory rather than adding a launcher. It goes through `env`, so a program whose name contains `=` would be read as an assignment. `program-on-path (name)` in `src/session/projects.lisp` answers a program's absolute path; launch that path.
- **For PHASE-05.**
  - `(report-to-user message &key (popup t) (wm *wm*))`: one line to stderr and a notification; never waits or signals. For `inspect-project` and the empty-list messages.
  - `(project-status wm)`, WM thread only: plist `:state :path :generation :active :message`.
  - The successful reply to a command is `{"ok":null}`: a reload's reply means scheduled.
- **Test support.** `with-project-site` (`t/fixtures/projects.lisp`) gives an in-image host its own declarations, exports, registry and recording noctalia; `with-headless-river` includes it, and a WM started any other way needs it. `with-barriers`, `pass-barrier`, `await-barrier`, `open-barrier` are in `t/fixtures/waiting.lisp`. Launched sessions: `with-fixture-session` with `:prepare`, `session-declarations-file`, `session-export-file`, `session-noctalia-calls` in `t/headless.lisp`.
- **Traps.** All test files share one package: a helper that reuses a name replaces the other silently. A stand-in program first on PATH falls through to the real one once its directory is deleted.
- **Merging with SL-054.** Helpers more than one file uses moved (STD-003): out of `t/session-script.lisp` into `t/headless.lisp`; out of `t/ticker.lisp`, `t/seat.lisp` and `t/headless.lisp` into `t/fixtures/`. `src/commands/commands.lisp` is untouched.
- The unit suite now takes about 12.5 s against its 5 s budget; it took 10.8 s before this phase.

### PHASE-04, done 2026-12-24 (0e52e955)

- **Evidence (VA-1).** `nix develop -c just gate` green: 31742 unit checks, 439 in `orrery/projects-tests`, 0 lint warnings. `integration` green: 226 tests, 1908 checks, 17.6 s. Ten mutants of the checks, the directory conversion and the `=` guard were all caught; the river test was not mutated.
- **Interface (PHASE-05, PHASE-06, PHASE-08).** `(spawn COMMAND &key directory attributes match app-id lifetime)`.
  - A list or vector of strings is launched word for word; a string is a shell command, unchecked. `:directory` alone makes no claim; any other keyword does, whatever its value, so a wrapper such as `open-terminal` must pass on only the claim options its caller gave.
  - `:directory` is NIL or an absolute path as a string; a pathname, a relative path and `~` are refused. `current-working-directory` must answer a string.
  - Refusals are plain errors, `orrery: spawn's INPUT ...`: `directory must be ...`, `command must be ...`, `program "x" was not found`, `program "x" is not executable`. The checks run before the test for a running WM.
  - Launch with `spawn`, not `launch-client`: the latter checks nothing.
- **Finding a program without launching it (PHASE-06, PHASE-08).** `src/session/programs.lisp`, internal to `orrery.session`: `program-on-path (name &optional directory)` answers the path; `program-problem (name directory)` answers why it cannot run, or NIL, for a pathname or a name.
- **How it launches.** Through `env`, as before. A program whose name contains `=` goes through `nice -n 0 --`, because `env` would read it as an assignment; its argv and pid are unchanged.
- **Test support.** `write-recorder` and `recorded-words` in `t/fixtures/stand-ins.lisp`: a stand-in that records its directory, display, token and arguments. `with-launch-site` in `t/spawn.lisp`.

### PHASE-07, done 2026-12-24 (2d3f6783)

- **Evidence (VA-1).** `nix develop -c just gate` green, with shellcheck over the script in `just lint`: 31938 unit checks, 439 in `orrery/projects-tests`, 0 lint warnings. `nix build .#orrery-project-files` succeeds, and the script it runs is byte for byte the one in `bin/`. The built program, with an empty PATH, listed a root in both modes and exited 1 with a message and nothing on stdout for a missing root. After both phases: `integration` green (226 tests, 1908 checks, 17.5 s) and `check-config` clean against the unmigrated config. About 25 mutants of the script were caught.
- **Interface (PHASE-08).** `orrery-project-files ROOT [hidden] [PAGES]`; ROOT must be absolute. Exit 1 with `orrery-project-files: MESSAGE` on stderr for a failure, 2 for wrong arguments, and nothing on stdout in either case. The order of the options fits the picker, which appends the flags and then the page directory.
- **The hidden toggle.** Each successful set of checks writes or removes `${XDG_STATE_HOME:-~/.local/state}/orrery/project-files-hidden`, the prototype's file. The request's `on` for the `ctrl+h` flag is to be read from it. A test that runs the script must set `XDG_STATE_HOME`, or it changes the user's setting.
- **For PHASE-09's docs.** The package puts its own fd first on PATH; `ORRERY_FD` still wins. Outside Nix the script needs fd or fdfind, jq, and `mktemp`. fd passes over subdirectories it cannot read and reports success, so only an unreadable root is an error, as in the prototype.
- **Flake builds.** A new file is in a flake build only once jj has recorded it in git's index or a commit; building after `jj commit` is enough.
- The unit suite takes about 14 s against its 5 s budget; this phase added about 1.2 s.

### PHASE-05, done 2026-12-24 (1c693d31, ea248d51)

- **Evidence (VA-1).** `nix develop -c just gate` green: 32935 unit checks, 439 in `orrery/projects-tests`, 0 lint warnings. `integration` green: 228 tests, 1954 checks, 18.1 s of 25. `check-config` clean against the unmigrated config, which redefines ten of the commands and queries. About 55 mutants of the commands, queries and requests were tried; the only survivor is equivalent (naming a new context before writing its attribute). `perturb` was not run; PHASE-09 runs it.
- **Export rule (EX-8).** The facade gained the eleven commands and queries only: `available-projects`, `project-association`, `project-contexts`, `inspect-project`, `associate-project`, `associate-project-to`, `clear-project`, `setup-project-context`, `create-project-context`, `visit-project`, `visit-project-context`. The readers and `open-picker` share names with functions of the prototype and stay internal to `orrery.commands` until PHASE-10. `directory-text-p` and `program-on-path` are exported from `orrery.session`, and `json-object` from `orrery.model`: neither reaches the facade.
- **Readers (PHASE-06, PHASE-08), in `src/commands/projects.lisp`, callable from any thread:** `current-project-id`, `current-project` (a record of `orrery.projects`, inactive too), `current-project-root` (declared, there or not), `current-working-directory` (an absolute string that `spawn`'s `:directory` takes, or NIL). All answer NIL with no WM running.
- **Request helper (PHASE-08).** `(open-picker KIND PROMPT SOURCE ACTION &key actions flags paged)`, on the WM thread. SOURCE, ACTION and ACTIONS are lists of words; FLAGS is a list of `json-object`s with `key`, `arg`, `label` and `on`. The first word of each argv is made absolute from the session's PATH, and noctalia's too; a missing one is refused by name before the mode is left or anything is launched.
  - It looks bare names up on PATH only: a program given as a path is refused as "not on PATH". PHASE-08's source prefix may be a path, so `resolved-argvs` must then accept one that can be run (`program-problem` in `src/session/programs.lisp`).
  - It opens `pick` for rows and `pick-preview` for contexts.
- **Refusals.** `(require-active-project ID)` answers the project or refuses; `(registry-trouble)` says why the published projects may not be the declared ones, NIL when the newest load is ready.
- **For PHASE-09's docs.** A name typed in the picker with a leading `@` is read as an identity, so `visit-project` cannot make such a context; `create-project-context` can. A context that is not in the sequence (a pad, the pins) cannot take a project through these commands.
- **For PHASE-11.** `visit-project` without an ID opens a second panel from the first one's action. The picker closes the first at once and the second opens only after a round trip through the CLI and the WM, so the order should hold (from the source; not tried on a real noctalia).
- **Test support.** `with-declared-projects` (`t/fixtures/projects.lisp`); `context-state` in `t/fixtures/wm.lisp` now covers recency, overlays and attributes, so `is-refused-unchanged` sees all that a context command can change. `make-test-wm` has no WM thread: set `(wm-thread wm)` before a reader that uses `call-in-wm`.
- The unit suite took 13.7 s in the last gate against its 5 s budget, no more than before the phase (about 14 s).

### PHASE-06, done 2026-12-24 (51189f7f)

- **Evidence (VA-1).** `nix develop -c just gate` green: 33042 unit checks, 440 in `orrery/projects-tests`, 0 lint warnings. `integration` green: 229 tests, 1957 checks, 18.1 s of 25. `check-config` clean against the unmigrated config, which now also redefines `open-project-files` and `edit-projects`. `perturb` passes with rows for the three settings. The worker reports about a dozen mutants of the refusals, the claim options and the fallbacks, all caught.
- **Terminal options (EN-2), from the installed programs' own help.** All three confirmed: foot 1.28.0 (`--app-id=`, `--working-directory=`, then the command); ghostty 1.4.0 (`--class=`, which is its Wayland app ID, `--working-directory=`, `-e` last); kitty 0.51.1 (`--app-id ID`, `--directory DIR`, then the command). Only foot was launched, in the headless river; the windows of ghostty and kitty were not looked at.
- **Interface (PHASE-08), in `src/commands/applications.lisp`, internal to `orrery.commands`:**
  - `(launch-editor &key directory file)` for `edit`; `(launch-file-manager DIRECTORY)` for `browse-parent`; `(open-terminal :directory DIRECTORY)` for `terminal-parent`. `(containing-directory FILE)` answers `/` for a file under `/`; FILE must be absolute and normalised.
  - `(open-terminal &key directory command attributes match app-id lifetime)`: COMMAND is an argv, never a string, and its program is checked before the terminal starts. Any claim option makes a claim, with the adapter's app ID unless the caller gives one.
  - `orrery.projects:usable-path` (new export): a path made absolute and normalised, or an error. For the containment checks.
  - A bad role value, adapter return or EDITOR is an error, not a refusal, as SPAWN's are.
- **For PHASE-09.** `keymaps` in `orrery.asd` already depends on `applications`. `docs/keys.md` still says that `spawn-terminal` runs foot. Document that EDITOR takes no expansion and no shell operators.
- **For PHASE-10.** The facade re-exports every external symbol of `orrery.commands` by itself, so a held-back name must not be exported from that package either. Held back here: `*file-manager*`, `*editor*`, `*terminal*`, `foot-terminal`, `ghostty-terminal`, `kitty-terminal`, `open-terminal`. The settings accept a function or its name, so `#'ghostty-terminal` works as in the design.
- **Test support.** `with-stand-ins` in `t/applications.lisp`: recording programs as the whole PATH, and a HOME, with the three settings saved. PHASE-08 would move it to `t/fixtures/` if it uses it (STD-003). A test that presses a key bound to `spawn-terminal` must set `*terminal*`.
- The unit suite took 13.6 s before the phase and 13.8 s to 14.6 s after, against its 5 s budget.

### PHASE-08, blocked 2026-12-24 (first part: 2fb8e130)

- **State.** Only `orrery.projects:path-below (root path)`, VT-4 and `XDG_STATE_HOME` in `session-environment` are done. No command, query, setting or file action exists yet. EX-1 to EX-5 and VT-1 to VT-3 are open.
- **Why blocked.** Auto mode's permission check denied the worker two commands, as "Destructive or Unwanted Actions": a script moving shared test helpers from `t/applications.lisp` and `t/projects.lisp` to `t/fixtures/`, and one command that created `t/file-actions.lisp`, added it to `orrery.asd` and ran it. Neither was tried another way. Both need the user's word.
- **Evidence for the part done.** `nix develop -c just gate` green: 33041 unit checks, 450 in `orrery/projects-tests`, 0 lint warnings; unit suite 14.8 s (14.7 s before). `integration` green: 229 tests, 1957 checks, 18.0 s of 25. `check-config` clean against the unmigrated config (the worker's run). `perturb` not run.
- **To resume.** The phase sheet `.doctrine/state/slice/053/phases/phase-08.md` holds the settled shape and test list. Found since:
  - `resolved-argvs` needs `program-problem`, which `orrery.session` must then export; that does not reach the facade.
  - `with-picker-world` depends on `with-project-world`, `project-world`, `world-declarations`, `root-text`, `set-attributes` and `unnamed-context`, and `json-data` on `item-keys`: the move to `t/fixtures/` takes those too.
  - `stand-in-ran` waits on the process its thunk answers; `act-on-file` answers none, so a test through it waits for the child (`await-children`) and then reads the record.
  - The default action list needs a test that `perturb` does not break: read the default from a function that the setting is initialised from, for instance.
- **Recorded range.** It must start at 2fb8e130's parent.

### PHASE-08, done 2026-12-24 (2fb8e130, 95b729d2, 90b2baa5, e383933d)

- **Evidence (VA-1).** `nix develop -c just gate` green: 33208 unit checks, 450 in `orrery/projects-tests`, 0 lint warnings. `integration` green: 230 tests, 1972 checks, 18.3 s of 25. `check-config` clean against the unmigrated config, which now also redefines `find-project-file`, `file-actions` and `act-on-file`. `perturb` passes with rows for the two settings. After these runs only a test's docstring changed; the gate was run again. Each refusal was removed in turn, by the worker and again by the reviewer, and a test failed each time.
- **The helper move** changed no code text, and the same tests ran before and after. The unit total can differ by one between runs: `the-ticker-ends-with-a-wm-thread-that-fails` checks each ticker still alive at that moment.
- **Export rule.** The facade gained the three commands and queries only. `orrery.session` now also exports `program-problem`, off the facade.
- **Review.** A read-only Opus review of the containment found no way past it. It found that a regular file with its execute bit set passed as a usable root, and as `spawn`'s `:directory`: a fault from PHASE-04, fixed in 90b2baa5 with tests in both suites. It also found a check on the missing `wl-copy` that could not fail, now fixed.
- **For PHASE-09.** Bind `find-project-file`. Update the file picker example in contrib/noctalia/README.md, which still treats `my-project-root`, `file-actions` and `act-on-file` as the reader's to write. Document `*file-actions*`, `*project-file-source*` (a bare name goes by PATH; a program with a slash must be absolute) and that extensions are lower-case.
- **For PHASE-10.**
  - Held back in `orrery.commands`, to be exported there: `*file-actions*`, `*project-file-source*`; also `default-file-actions`, if a config is to extend the stock list. The prototype defines a `*file-actions*` of its own.
  - An entry is `(ID TITLE FUNCTION [EXTENSIONS])`, FUNCTION called with FILE and ROOT, which acts itself; its value is ignored. Its functions `edit-file`, `open-file`, `browse-parent`, `terminal-parent`, `copy-absolute`, `copy-relative` are internal.
  - The source may be an absolute path, so the migrated config can name its own.
- **Test support.** `with-stand-ins`, `launches`, `stand-in-ran` and `stand-in-report` are in `t/fixtures/stand-ins.lisp`; `with-project-world`, `with-picker-world` and `opened-picker` in `t/fixtures/projects.lisp`.
- The unit suite took 14.3 s before the phase's second part and 14.5 s after, against its 5 s budget.

### PHASE-09, done 2026-12-24 (13237f92, 055589e4)

- **Evidence (VA-1).** `nix develop -c just gate` green: 33216 unit checks, 450 in `orrery/projects-tests`, 0 lint warnings. `integration` green: 231 tests, 1987 checks, 18.5 s of 25. `perturb` passes with a row for `project-mode` (`keymap-project-mode`); the roles, the action list, the file source and the three host paths already had theirs. `check-config` clean against the unmigrated config. The last three ran on 13237f92, before the documents, which change no code.
- **Key table.** The mode compared with design sec-06, key by key: `e` open-project-editor, `t` spawn-terminal, `f` find-project-file, `Shift+f` open-project-files, `p` visit-project, `Shift+p` edit-projects, `r` reload-project-registry, `a` associate-project, `c` clear-project, `i` inspect-project, `s` setup-project-context. All eleven agree, each also with Super held; one-shot, under Super+a. `Super+Return` still runs `spawn-terminal`; there is no `Super+Alt+p`.
- **The unmigrated config still wins (by reading).** `project-mode` is not on the facade, so the config's package has a symbol of its own of that name, and its `defkeymap` leaves the shipped mode alone. Its `bind-keys` on the root keymap then rebinds Super+a to its own mode. `orrery keymap project-mode` goes by printed name and finds the keymap registered last, the config's.
- **The document followed.** A Sonnet agent that had not seen it written followed `docs/projects.md` from an empty directory, with temporary HOME and XDG directories, to a declared project and both exports, by the library alone and with no guess. Every result and field matched, as did its own declarations, the rename advice and the failure messages. The real `~/.cache/orrery` and `~/.config/projects` were not written. Of its fourteen remarks on wording, thirteen were taken up; the decision ids stay, since EX-4 asks for them.
- **Not tried:** the pickers on a real noctalia, and the documented Nix packages installed on a host. The `project-registry-status` sample in control-socket.md is composed from the source.
- **For PHASE-10: the names it must export.** The documents already use all eighteen with the `orrery:` prefix. A script found that every other `orrery:` and `orrery.projects:` name in them is exported today.

  | names | home now | the prototype defines it too |
  |---|---|---|
  | `project-mode` | internal to `orrery.commands` | yes, a mode |
  | `current-project-id`, `current-project`, `current-project-root`, `current-working-directory` | internal to `orrery.commands` | yes, all four, functions |
  | `*file-actions*` | internal to `orrery.commands` | yes, a `defparameter` |
  | `*project-registry-file*` | exported from `orrery.session` | yes, a `defvar` |
  | `*project-json-export-file*`, `*project-toml-export-file*` | exported from `orrery.session` | no; its own is `*project-export-file*` |
  | `*file-manager*`, `*editor*`, `*terminal*`, `foot-terminal`, `ghostty-terminal`, `kitty-terminal`, `open-terminal`, `default-file-actions`, `*project-file-source*` | internal to `orrery.commands` | no |

  - `open-picker` is internal, is not in the documents, and the prototype defines a function of that name. PHASE-10/EX-2 says "request and action settings": read here as `*project-file-source*` and `*file-actions*`. Exporting it would be PHASE-10's choice, and would need a document.
  - Comments that say a name is held back go with the export: at `project-mode` in `src/commands/keymaps.lisp`, at the readers in `src/commands/projects.lisp`, at the settings in `src/packages.lisp`.
- **For PHASE-10: documents that depend on the export.** Check that each name is then external, and run the Lisp examples:
  - `docs/projects.md`: "Loading and reloading", "Projects and contexts", "Applications", "File actions", "The program that lists the files", "What each part needs" (Without Nix, step 2).
  - `docs/configuration.md`: "Applications and projects". `docs/session.md`: "Projects".
  - `docs/keys.md`: "project-mode", and the list of mode names under "Binding keys".
  - `contrib/noctalia/README.md`: "Example", which uses `current-working-directory`, `open-terminal` and `orrery:project-mode`.
- **Test support.** `press-keys` in `t/projects.lisp`; the config home `stock`, whose init file makes a directory of the test's the whole PATH.
- The unit suite took 14.0 s to 14.5 s, against its 5 s budget; no more than before the phase.

### PHASE-10, done 2026-12-24 (d819de8c; config 040d820a in the `$HOME` repository)

- **Evidence (VA-1).** On d819de8c with the installed config: `nix develop -c just gate` green, 0 lint warnings; `integration` green: 232 tests, 2006 checks, 18.8 s of 25; `perturb` passes. `check-config` exits 0 on the stable core (b2a39978, its own script) and on the candidate, both with `--projects` (state `ready`, the expected path, 22 of 22 IDs) and as promotion runs it. The missing-file control exits 1: state `no-file`, the populated scratch export unchanged. The unit suite took 13.9 s against its 5 s budget.
- **Both cores compared.** A probe loaded the real config on each core and wrote down load order, keymaps, commands, roles and projects. On the stable core the keymaps, commands and queries equal those of the untouched config. On the candidate: the shipped `project-mode` plus the `z` row, the three roles and the file actions set, 21 active projects, no shipped function replaced by the config, no skipped event, no warning.
- **Config (EX-1, EX-5).** `init.lisp` and `bindings.lisp` ask `shipped-project-mode-p`: PROJECT-MODE external in ORRERY. The branch was installed and passed the stable core before the facade grew.

  | file | stable core | candidate |
  |---|---|---|
  | `integrations.lisp` (new: pickers, Emacs, zmx, moved out of `projects.lisp`) | yes | yes |
  | `project-settings.lisp` (new: roles, file source, own file actions) | | yes |
  | `projects.lisp`, `project-registry.lisp`, `projects.local.lisp` (prototype) | yes | |
  | `project-mode.lisp` (new: the prototype's keys, moved out of `bindings.lisp`) | yes | |

- **Declarations (EX-4).** Copied to `~/.config/projects/projects.lisp`, untracked, in no repository. All 22 IDs, roots and active flags are the old ones. One explicit name was added, where the default would have changed the name and collided with another; two names are now lower-case. No collision or invalid name otherwise. `projects.local.lisp` is untouched; until PHASE-11 a change to the declarations goes in both files.
- **Case differences (EX-5).** One associated context differs from its project's name only by case. It was not renamed. This prints the command that renames it (read-only itself; either core):

  ```sh
  orrery --json contexts | jq -r --argjson p "$(orrery --json available-projects | jq 'map(.name|=ascii_downcase)')" \
    '.[] | . as $c | $p[] | select(.id == $c.attributes.project and $c.name != null and .name != $c.name and .name == ($c.name|ascii_downcase)) | "orrery rename-context \(.name) @\($c.id)"'
  ```
- **Exports (EX-2).** The eighteen names. `open-picker` stays internal: the personal pickers need `refresh` and a preview command, which it lacks, and no document describes it. The settings and picker examples of `docs/projects.md`, `docs/keys.md` and `contrib/noctalia/README.md` were run in one image; every `orrery:` and `orrery.projects:` name in the documents is external.
- **`check-config --projects DECLARATIONS IDS`.** IDS is a text file with an ID a line. Failures count IDs and do not print them.
- **Live session.** It restarted at 20:05:43 on the stable core with the new config, and loaded clean. No command of this phase was running then that could reach it, so the user or another session did it (inferred). That start rewrote `~/.cache/orrery/projects.json` with the same bytes (0f1148f0).
- **Not verified.** The command lines launched by the config before and after were not compared: the permission check denied the worker that script, and it was not tried another way. Emacs, Ghostty, Strata, `leaf` and the pickers were not launched from the new branch; it was read. PHASE-11/VH-1 covers them.

#### For the user, in order

1. **Before promotion, optional: install the file source.** It is in the flake only once this line is on GitHub's main. In `~/flakes/features/compositor.nix`, beside `orrery-cli`:

   ```nix
   home.packages = with inputs.orrery.packages.${pkgs.stdenv.hostPlatform.system}; [orrery-cli orrery-project-files];
   ```

   Then update the `orrery` input and rebuild. Until then the config names `bin/orrery-project-files` of the checkout the core runs from, the stable one in the session, so promotion need not wait. Once installed, the `*project-file-source*` form in `project-settings.lisp` can go.
2. **Promote** from this workspace or wherever the line has landed: `just promote`. It needs main and stable as ancestors.
3. **Restart orrery** (Super+Ctrl+Shift+r). Do not reload the config instead: the old definitions are in the image. The first start may fail once while the session's tools are rebuilt with `bordeaux-threads`, and then succeed.
4. **PHASE-11 then checks:** `orrery project-registry-status` says `ready` with `~/.config/projects/projects.lisp` and 21 active; every context's `orrery project-association` has a name; Super+a s, p, f, t, e (Dired), r; the file actions, `leaf` among them; Super+e b, Super+Ctrl+Return, Super+a z. Then the prototype's files, the branch and `bin/project-files` are retired.

#### Rollback, core and config together

The config as it stands also runs on the old core, so going back to the core alone is enough while the branch is there. For both:

```sh
cd /home/david/dev/orrery
just promote b2a39978                  # checks the config on the old core, moves main and stable back
git -C ~ revert --no-edit 040d820a     # the config as at a8029759; revert later config commits first
# then restart orrery: Super+Ctrl+Shift+r
```

`projects.local.lisp` is where the old core reads it. `~/.config/projects/projects.lisp` can stay: the old core does not read it. After PHASE-11 has retired the branch, revert its config commits too.

### PHASE-11, done 2026-12-24 (config e0c79d47 in the `$HOME` repository)

- **Entry (EN-1).** The user promoted 5658ef59, the merge of this slice with the default checkout's line, and restarted. gate, integration (232 tests, 18.7 s of 25), perturb and check-config had passed on that commit. `orrery-project-files` is not installed on the host: the config names the script of the checkout the core runs from, as PHASE-10 decided.
- **Status and associations (EX-1).** In the live session `project-registry-status` is `ready` with the expected path, 21 active, generation 2, so a reload has worked there. All three saved associations resolve by their old IDs.
- **Confirmation (VH-1).** The user first reported `Super+a p`: it works, but the UX is bad. Asked whether `s`, `f`, `t`, `e`, `r` and `z` in the project mode and the two desktop pickers work, the user answered "yeap".
- **Retirement (EX-2).** 11 files, 21 lines added, 550 removed. Gone from the active config: the registry, its test and example, the generic commands, the duplicated mode, `bin/project-files`, and the branch by core. The private declarations of the prototype, which git does not track, were moved to `~/.local/share/orrery/retired-prototype-2026-12-24/` (hash compared). check-config is clean, and with the installed declarations finds 22 of 22 IDs.
- **`Super+a p`.** The config now binds it to `pick-project-place`, one list in place of two pickers: a prototype, IMP-239 (config 485f6471). The live session had not yet loaded it when this was written, so the user has not tried it. The shipped `visit-project` is unchanged.
- **Follow-ups (EX-3).** zmux IMP-020 and IDE-041 hold theirs already. The internal names the personal integrations reach are listed on IMP-211 (zmx) and IMP-235 (Emacs).
- **Rollback now** needs the config too: `git -C ~ revert --no-edit e0c79d47`, put `projects.local.lisp` back from the folder above, then `just promote 277bc816` and restart. Not rehearsed. This replaces PHASE-10's rollback.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-24 · close

### Produced
- PHASE-01 to PHASE-11 done; commits under each phase above.
- RV-307: the audit, with two small fixes, the reconciliation brief and its outcome.
- REV-058, REC-012 to REC-016: the specs and requirements reconciled.
- minted: IMP-239, one list to visit a project; ISS-079, the CLI and hyphens; CHR-058, stale event documents.

### Learned
- The traps are under each phase above: the shared test package, `boundaries.toml` in two checkouts, new files in flake builds.
- `doctrine slice verify-vt` matches keywords; it does not show that a criterion is met (RV-307, Synthesis).

### Open
- The user's step: install `orrery-project-files` on the host, then drop `*project-file-source*` from the config (PHASE-10, For the user, step 1).
- The rollback in PHASE-11 has not been rehearsed.

## Autonomy log

- PHASE-01: an option given as NIL counts as absent, except `:active`; the design is silent (decided).
- PHASE-01: a query given an unusable path signals an error rather than answering no match; the design rejects such paths without naming a form (decided).
- PHASE-01: `declaration-error`, its readers and `native-pathname` are exported beyond the design's list, for the host and later phases (decided).
- PHASE-01: seeded this workspace's own delta registry so that phase commands stop writing to the default checkout (decided).
- PHASE-02: `reload-projects` is prepare then commit, with no discard of its own: commit cleans up however it ends, so a further cleanup could not be reached by a test (decided).
- PHASE-02: a candidate is claimed by compare-and-swap, not under the commit mutex, so a discard never waits for a commit (decided).
- PHASE-02: text that UTF-8 cannot hold (a surrogate) is refused in descriptions and paths, so that every declared project can be exported (decided).
- PHASE-02: VT-1's keyword `prepare-project-reload` became `prepare-site`, the fixture through which that file calls it (decided).
- PHASE-02: `src/session/restart-state.lisp` gained a comment naming `projects/staging.lisp`, the second write-then-rename; it is outside the design's targets, so conformance lists it as undeclared (deferred to audit).
- PHASE-03 (seat): an output path equal to the declaration file is refused; leftover staging files after a killed thread are accepted (decided).
- PHASE-03: `{"ok":null}` is the reply that means scheduled, as for every command; the wire has no text for a command's success (decided, orchestrator).
- PHASE-03: closing the commit gate has a deadline, 5 s in `main` and the rest of its timeout in `stop`, then a line on stderr: a commit stuck on a dead filesystem must not keep the process from ending. The design gives no bound (decided, orchestrator; for audit).
- PHASE-03: a session that river ends in a REPL image, with no `stop` waiting, retires its host but nobody waits for a commit already admitted; it still finishes once, on its own thread. `main` always waits (decided, orchestrator; for audit).
- PHASE-03: a declaration file that calls `sb-ext:exit`, exhausts the heap or sets global values is not confined, as the init file is not; the source says so (decided, orchestrator).
- PHASE-03: noctalia is launched by the absolute path found on PATH, so argv's first element is that path (decided, orchestrator).
- PHASE-03: shared test helpers moved to where STD-003 wants them, some before SL-054's notice (decided, orchestrator).
- PHASE-04: `:directory` must be absolute and a string; the design says only "a usable cwd", and a relative one would depend on where the WM was started (decided, orchestrator).
- PHASE-04: a program name containing `=` is launched through `nice -n 0 --`, which execs it literally, rather than by replacing `env` for every launch (decided, orchestrator).
- PHASE-04: the checks run once, on the calling thread, before the claim's unit; placement context and claim inputs are still taken in that unit (decided, orchestrator).
- PHASE-04: with PATH unset, an argv spawn by bare name is refused, though exec would try the system's default path (decided, worker).
- PHASE-04: VT-2's keyword `WAYLAND_DISPLAY` became `wayland-9`, the value the test reads; the variable's name is in the fixture (decided, orchestrator).
- PHASE-07: a relative root is refused and wrong arguments exit 2; the design asks for a captured absolute root and names no form (decided, orchestrator).
- PHASE-07: the package's PATH also carries coreutils, which the script needs to run with an empty PATH (decided, orchestrator).
- PHASE-07: the listing is staged in the page directory when there is one, so that the picker clears it even after killing a slow run; without pages, in a temporary directory that a killed run can leave behind (decided, orchestrator).
- PHASE-07: a file name that is not UTF-8 reaches the picker with replacement characters, so its id names no file and an action on it fails; the prototype does the same, and JSON cannot carry the name (deferred to audit).
- PHASE-05: an unnamed context is served by `project-contexts` as "Unnamed context", in JSON too, as the prototype did, so the picker shows that rather than "context N" (decided, orchestrator).
- PHASE-05: `project-association` gained `active`; an unknown ID is told by its null name. A non-string value is no item there, and `inspect-project` reports it (decided, orchestrator).
- PHASE-05: `associate-project-to` refuses a context outside the sequence, since `project-contexts` would never list it; the design names only a captured sequence context (decided, orchestrator).
- PHASE-05: `associate-project` replaces a value of any form: it is the explicit correction the design asks for when setup refuses one (decided, orchestrator).
- PHASE-05: the readers go to the WM thread by themselves; the commands, like every other, must be called on it (decided, orchestrator).
- PHASE-05: the attribute patch is not checked separately: `set-context-attributes` runs `checked-merge-attributes`, and is the first change of each command, so its refusal changes nothing (decided, worker; accepted).
- PHASE-05: an unknown ID is refused with the registry's state whenever that is not ready, not only while loading (decided, orchestrator).
- PHASE-05: the second step of `visit-project` opens the wide panel with previews, as the ordinary context picker does. The preview and Ctrl+R there still run `orrery` from noctalia's PATH (decided, orchestrator).
- PHASE-05: `json-object` is exported from `orrery.model`, for the requests (decided, worker; accepted).
- PHASE-05: VT-2's keyword `overlay` became `outside the sequence`, the refusal the test matches; its overlay is a pad (decided, orchestrator).
- PHASE-05: `bin/orrery` fails on an argument that starts with a hyphen: ISS-079, in the default checkout (deferred).
- PHASE-05: friction text for the seat: "All test files share one package, so a new helper silently replaces one of the same name in another file; the gate does not catch it. It happened again in this phase and was found by the worker." (deferred).
- PHASE-06: a string is refused as `open-terminal`'s command and as what a role function or adapter returns, because `spawn` would run it as a shell command (decided, orchestrator).
- PHASE-06: an adapter must return a nonempty app ID even for a launch without a claim, so that a faulty adapter shows at its first use (decided, orchestrator).
- PHASE-06: in EDITOR, `$`, `~`, `*`, a backquote and `#` stay as they are; the operators refused are `| & ; < > ( )`; an unquoted newline separates words (decided, orchestrator).
- PHASE-06: `usable-path` is exported from `orrery.projects` and `checked-argv` from `orrery.session`, instead of second copies; neither is on the facade (decided, orchestrator).
- PHASE-06: `edit-projects` makes the directory before the editor is checked, so a bad editor setting can leave an empty directory (decided, orchestrator).
- PHASE-06: `spawn-terminal` moved from the shell commands in `src/commands/commands.lisp` to `src/commands/applications.lisp`; `perturb-defaults.lisp` and `t/bindings.lisp` changed too, for STD-001 (decided, orchestrator).
- PHASE-08: `path-below` is a new export of `orrery.projects`, and `contains-p` is written on it, so that the slash-boundary rule is stated once (decided, orchestrator).
- PHASE-08: `act-on-file` is to refuse a file that is not literally its own normal form, so any `..`, even one that stays inside the root (planned in the phase sheet, orchestrator).
- PHASE-08: the green first part is committed and the phase marked blocked, after the permission check denied two commands (escalated).
- PHASE-08: the user approved both denied steps on 2026-12-24: moving the shared test helpers from `t/applications.lisp` and `t/projects.lisp` into `t/fixtures/`, and creating `t/file-actions.lisp` with its entry in `orrery.asd`. Nothing wider was approved (user ruling).
- PHASE-08: `executable-p` in `src/session/programs.lisp`, a PHASE-04 file, now checks the file's type: a program passed as a usable root, against EX-3 (decided, orchestrator).
- PHASE-08: the action titles are Orrery's own wording of the design's labels, and the refusal without a root reuses `project-report` (decided, worker; accepted).
- PHASE-08: entries of `*file-actions*` are not validated; a bad one is an error when it is chosen (decided, worker; accepted).
- PHASE-08: a relative `XDG_STATE_HOME` can make the hidden toggle and the source disagree, since each takes it from its own working directory. The XDG specification says to ignore a relative value; both ends would change together (deferred to audit).
- PHASE-08: an empty vector as `*project-file-source*` passes `require-argv` and is refused later with a misleading message that names the root as the program (deferred to audit).
- PHASE-08: VT-3 was written after its code, so its red is a mutation: with the current root in place of the captured one it fails (accepted, orchestrator).
- PHASE-09: the documents write the names still held back as PHASE-10 will export them, with no caveat; PHASE-10 owns the check (decided, orchestrator).
- PHASE-09: the unmigrated config's `project-mode` and its Super+a still win; found by reading, not tried in a session (evidence, orchestrator).
- PHASE-09: the stock session's test sets its own terminal, a stand-in, and its own PATH, since STD-001 bars reading the shipped default; that foot is the default is shown by no test (decided, orchestrator).
- PHASE-09: an empty record of notifications does not show that noctalia is absent, since `no-file` sends none; the stand-in terminal is told what the session finds instead (decided, worker; accepted).
- PHASE-09: the two tests of existing behaviour passed at once, so their red is a mutation each: a sticky test mode, and noctalia left on the PATH (accepted, orchestrator).
- PHASE-09: the example keys in `docs/keys.md` and `contrib/noctalia/README.md` moved off Super+a, now the project mode, to Super+n and Super+y (decided, worker; accepted).
- PHASE-09: the file picker example in `contrib/noctalia/README.md` is now a commit picker, since orrery ships the file picker (decided, worker; accepted).
- PHASE-09: `docs/contexts.md` and `docs/architecture.md` changed too, outside the design's targets: a sentence on the `project` attribute, the file map and the library (decided; conformance may list them).
- PHASE-09: `docs/projects.md` is about 500 lines, which covers what EX-4 lists (accepted, orchestrator).
- PHASE-09: that the first start on the new code may fail once is not in the documents: it belongs to the user's own launcher, not to `scripts/session` (decided, worker; accepted).
- PHASE-09: `docs/control-socket.md` lists fullscreen, maximised and tier changes as unreported, though IMP-159 made them events: CHR-058, in the default checkout (deferred).
- PHASE-10: the prototype's Emacs, picker and zmx code moved to `integrations.lisp`, loaded on both cores, rather than being copied into a new branch (decided, orchestrator).
- PHASE-10: `*project-file-source*` names the script of the checkout the core was loaded from, not a literal stable path as EX-6 says: in the session it is the same file, and it cannot lag behind the core (decided, worker; accepted).
- PHASE-10: `open-picker` is not exported (decided, orchestrator).
- PHASE-10: the personal Emacs and zmx code still reaches layer packages and two `orrery.commands::` names, as before; for PHASE-11/EX-3 (deferred).
- PHASE-10: the expected ID set is a file given to `check-config`, since the script cannot know it otherwise; the user's came from the old export (decided, orchestrator).
- PHASE-10: a second positional argument to `check-config` is now a usage error; it was ignored (decided, worker; accepted).
- PHASE-10: `check-config` redirects only the XDG directories, so a config that sets an absolute export path would write there (deferred to audit).
- PHASE-10: a permission check denied a worker's own extra comparison of launched command lines (its cleanup used `rm -rf` on a temporary directory). No criterion asks for it; the step was dropped (escalated in the hand-back).
- PHASE-10: friction text for the seat: "`link-to` is defined in both t/saver.lisp and t/headless.lisp, and one replaces the other (STD-003)" and "check-config reports only WARNING lines, so a config file's undefined-function STYLE-WARNINGs go unseen" (deferred).
- PHASE-11: the seat did this phase itself: it is small, and all of it is in the personal config (decided, seat).
- PHASE-11: the unit suite takes about 14 s against its 5 s budget; it took 10.7 s before the slice (for audit).
