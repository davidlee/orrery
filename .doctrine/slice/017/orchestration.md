# SL-017 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the
run. It is a starting point, not a contract. Authority stays in `design.md`
(locked, run revision 114), `plan.toml` (12 phases, execution order 01..12)
and `commitment-ledger.toml` (458 rows; four plan-stage realisation
variances: C-418 runtime-file-path in its own file, C-340 failed-restore
report split WM/saver, C-348 reader's handler from the lstat, C-243 reader
takes a set-aside function). Precedent: SL-016's run
(`.doctrine/slice/016/orchestration.md`, its notes § Implementation run and
§ Autonomy log). This sketch reuses its standing facts and states what
differs.

```
seat (super-orchestrator; human may be away)                         repo root, default line
  ├── preflight  SL-016 settled · quotient re-probe · baseline · other writers · slice started
  ├── C1  PHASE-01, 02  codec: text, then rebuild + snapshot-equal      S tests, pi code, pi review, controls
  ├── C2  PHASE-03      mailbox drain wired into manage                 S tests, pi code, O review, controls
  ├── C3  PHASE-04      identifier + publish point in manage's cleanup  S tests, pi code, O review, controls
  ├── C4  PHASE-05, 06  paths + statx identity; handoff, write, saver   S tests, pi code, pi review, controls
  ├── C5  PHASE-07      applying a restore (build / install / settle)   S tests, pi code, O review, controls
  ├── C6  PHASE-08, 09  the hold; reading the file, degraded starts     S tests, pi code, pi review, controls
  ├── C7  PHASE-10      composition: start, release, main, README       S tests (headless), pi code, pi review
  ├── C8  PHASE-11      a real restart under headless river             S tests, sub-orch runs host
  └── C9  PHASE-12      kill test, timing witness, slice VA, closure    S tests, pi code, S slice VA
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial, execution order above.** PHASE-05 is the plan's one
parallel candidate, but every phase edits `orrery.asd` and
`src/packages.lisp`, and a serial run costs little here. Do not parallelise.

## Where this runs

The repo root, on the default line. No jj workspace, no worktree. The seat
never merges, rebases or promotes unless the user says so. The user pushes.

## Preflight (seat, human present)

0. **SL-016 settled (blocks).** The codec's cell shape is SL-016's floating
   list and window `floating-box`. At sketch time SL-016 is at `reconcile`
   in another session, its code on this line. Check `doctrine show SL-016`
   (reconcile or later) and that `jj st` shows no uncommitted change under
   `src/` or `t/`. If SL-016's session still has source edits in flight,
   wait or ask the user; a premise change after C1 starts is an interrupt.
1. **Premise sweep (Sonnet, read-only).** Re-grep every symbol design
   § Code impact names against the tree (the plan's own sweep found only
   moved line numbers, and `identified-window` setting the orrery id, not a
   river identifier: PHASE-04/EX-1 owns that). Also: no name SL-017 creates
   exists in `src/` or `t/` (test helpers shadow exported names: the test
   package `:use`s every layer); `recurse-forever` is still only in
   `t/skipping.lisp`. Adapt within the envelope; commit before C1.
2. **Plan ready (blocks).** `doctrine slice phases 17` up to date; slice is
   `ready`; flip to `started` before C1.
3. **quotient forms.** Re-probe `read` and `write` as SL-016 did (its notes
   § Implementation run is the template): `just test` in the write form
   equals the host count; `just lint` exits 0 in the jail. **New for
   SL-017:** probe in the write form that a test can (a) bind and connect a
   Unix socket in a temp dir, (b) `mkfifo`, `mkstemp`, `link`, `rename`,
   (c) call `statx(2)` (`stat -L --format=%W` or a one-line SBCL alien call;
   a seccomp filter could refuse it), (d) exhaust and recover the control
   stack in SBCL (`t/skipping.lisp` already does). A gap here moves that
   phase's tests to host-only; record which.
4. **Baseline** on the host, in a fresh `nix develop` (memory: inherited
   direnv env can be stale; `flake.nix` has a foreign uncommitted edit):
   `just test`, `lint` (twice, ISS-008), `integration`,
   `style-independence`, `perturb`. Record counts in notes
   § Implementation run.
5. **Env and permissions**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset at sketch time (spawns run
   in the background; Sonnet/Opus available). Log the permission mode.
6. **Other writers**: `jj st`. At sketch time: `flake.nix`, observation
   records, decision records DEC-205..207 and backlog IMP-016 (other
   sessions: SL-016 reconcile, SL-018/SL-019 scoping). Never touch or
   commit them. SL-018 (cut and graft) and SL-019 (centred master-stack)
   will touch `src/wm/` and `src/model/` if they reach implementation
   during the run: a write to a file the current phase owns is an
   interrupt.
7. Write notes § Implementation run; commit it (doctrine paths only)
   before C1.

## Standing facts for every charter

- **jj, not git.** `jj commit <paths> -m …` with explicit paths only. Never
  `git stash` or `git checkout`. Code and `.doctrine/` in separate commits.
  `phases/` is gitignored state.
- **Host gate** after every phase, from the repo root, in a fresh
  `nix develop -c just <recipe>`: `test`, `lint` (0 warnings, layer check;
  POL-001), `perturb` (POL-002), and `integration` for 03, 04, 07, 08, 10,
  11, 12 (plan.md). `style-independence` at 07 and 12 (adoption changes
  placement). Known noise: ISS-008 (cold-cache lint: run twice), the
  `#:TEST-EXIT-RULE` warning after `just test`'s summary, occasional
  "Headless river did not start" (rerun once; a second failure is real).
- **pi's jail**: `just test` and `just lint`; no jj, nix, direnv; private
  `/tmp`; hand files over inside the repo. Never run a host gate and a jail
  compile at once (shared `~/.cache/common-lisp`). Integration, perturb,
  style-independence are host-only.
- **Layering (ADR-003).** Codec, handoff, drain, `snapshot-equal`, tree
  rebuilding: pure, `src/model/`. `src/wm/restore.lisp` gathers and
  installs on the WM thread. Files, threads, environment: `src/session/`.
  `statx`: `src/foreign/`. Nothing in `src/commands/` changes
  (PHASE-12/VA-1). A file or thread touched from `src/model/` or
  `src/wm/` is a review rejection.
- **Load order is part of the plan** (RV-077 F-4, F-16, F-20): session
  files `runtime-files` → `control` → `restart-state` → `saver` → `main`;
  `src/wm/restore.lisp` after `wm.lisp` with an ftype declaim in `wm.lisp`
  (the `src/wm/cell.lisp` precedent). Every new test file is registered in
  the phase that creates it; every name a test calls is exported in the
  phase that adds it (each gate exit says so). An unregistered test file
  proves nothing: the sub-orchestrator checks `orrery.asd` before trusting
  a green.
- **The WM thread never waits and never warns.** No I/O, encoding or lock
  beyond the handoff's slot write on the manage path. Reports from
  `publish-state`, the drain's request and the restore go through
  `report-guarded` (format on `*error-output*`, type name only), never
  `warn`. Nothing in manage's cleanup recurses over data.
- **User values (STD-001/002/003).** No test reads a shipped default
  without binding it (`*rules*`, `*new-window-policy*`, `*root-keymap*`).
  Tests state behaviour, never the file's text: compare decoded saved
  states and WM recordings. One helper per idea in `t/fixtures/`:
  `saved-state` builder and literal snapshot builder (01), WM snapshot
  builder (04), `make-test-wm` restore keys (04), `with-state-path` /
  `with-saver` (06), seeded `string-minter` (07), `with-restored-orrery` in
  `t/fixtures/restart.lisp` (integration, 10). Later phases extend them.
- **No new global.** Delay, path and session are arguments (POL-002's
  perturb run gains no row). A `defvar` for any of them is a review
  rejection.
- **Timing tests** (06, 12): wait on a condition with a deadline, never a
  bare sleep; short delays (tens of ms) in unit tests. Run the saver suite
  three times at the phase end; a flake is a defect, not noise.
- **Stack-exhaustion tests** (03, 04, 07, 08, 09) catch any escaping
  `serious-condition` themselves (a `storage-condition` is not an `error`,
  and fiveam would not catch it), and run the exhaustion twice in one image
  where the plan says so.
- **Cite file and function, never a line number**, in sheets, briefs and
  notes.
- **Ledger.** At each `/phase-plan`, run the staleness check
  (lib:reference/commitment-ledger.md § Refresh) and copy the phase's
  governing quotes into the sheet. Sonnet does the bookkeeping; the
  sub-orchestrator decides what counts as a variance. Each realisation
  choice becomes a variance row with `phase = "PHASE-NN"`.
- **VT gate**: `doctrine slice verify-vt 17` at each phase end. FAIL or
  UNATTRIBUTABLE for a later phase is expected. Never add a keyword in a
  comment.
- **record-delta**: `doctrine slice record-delta 17` after `completed`; if
  the default range sweeps in a foreign commit, `--commit <sha> --force`.
- **Reviews.** RV-074 (design), RV-076 and RV-077 (plan) are concluded; do
  not reopen. New problems go to the Autonomy log or the backlog. **No
  Codex** this run (budget): reviews are pi `judgement` or Opus as below.
- **Out of scope**: ISS-021 (a stop stranded by an unwind). A fix for it
  found tempting mid-run is a backlog note, not work.

## Per phase

Tier key: **pi** is quotient `implement` / `judgement`; **S** is Sonnet
(`capsule-worker` with a model override); **O** is Opus. Each Claude spawn
logs its reason.

| phase | tests | code | review | main risk → mitigation and negative controls |
|---|---|---|---|---|
| 01 codec text | S: t/restart-state.lisp, every malformed shape (one per decode check), `#S`/`#1=`/`#.` refused and nothing run, depth bound ±1, out-of-domain params, `:gone`, F-15 traits | pi: types, domain predicates, restricted readtable, encode, header, decode, `saved-state-ids`, `attribute-record-p`, `new-window-policy` | pi `judgement`: encoder and decoder call the same predicates; no `control.lisp` sharing | **A reader that evaluates.** Controls: readtable without the `#` refusal → `#S` test red; encoder reading a rule's transparency → F-15 test red; decoder accepting a duplicate id → its test red |
| 02 rebuild, equality | S: round trip of every tree shape and context field; F-14 `:gone` rebuild equals `tree-remove-windows`; `snapshot-equal` cases | pi: `tree-from-saved`, `floating-from-saved`, `snapshot-equal` | pi `judgement` | Controls: encoder omitting the closed leaf → F-14 test red; `snapshot-equal` comparing focus with `eq` → unchanged-focus test red |
| 03 drain | S: t/mailbox.lisp pure drain; t/restore.lisp (new) six manage-level tests incl. stack exhaustion unwinding manage; move `recurse-forever` to fixtures first | pi: `drain`, shared containment, `send-manage-dirty`, `leave-for-stop`, manage wiring, `call-guarded`/`report-guarded` | **O review** (reason: unwind semantics across `skip-event`, the bound on requests, and `main`'s one-shot release all rest on this) | Controls: keep `take-all` → "an item after one that unwinds still runs" red; request in a `:stopped` sequence → its test red; request with nothing queued → its test red. VA: grep every `post` (notes § Open (b)) |
| 04 publish | S: § The publish point's tests, the deep-report and outer-warning-handler cases, F-10 failure points, identifier via `deliver-window-event` | pi: identifier slot + handler, WM slots, `make-test-wm` keys, `cell-holds-window-p`, cell→context lookup, `state-snapshot`, `publish-state`, subscribers | **O review** (reason: code that runs in a cleanup after stack exhaustion, with the guard page unarmed; one recursion there kills the image) | Controls: publish after the ordinary steps (not in the cleanup) → failing-sequence and `:leaving` tests red; `warn` in `report-guarded` → outer-handler test red; printing the condition → deep-report test kills or red. VA-1: probe a `throw` from a subscriber (notes § Open (a)); worse than losing the publish → consult |
| 05 paths, identity | S: state path matrix; F-2 with real listeners behind a stable link; non-socket cases | pi: `runtime-files.lisp`, `default-state-path`, `statx` alien binding, `session-identity` | pi `judgement`: struct offsets against `<linux/stat.h>` / glibc `struct statx` | **A wrong struct offset** reads garbage that still compares equal. Mitigation: the test also checks the inode against `sb-posix:stat`'s. Control: `AT_SYMLINK_NOFOLLOW` → F-2 test red. pi fails twice on the alien layout → Sonnet |
| 06 handoff, saver | S: t/handoff.lisp; t/saver.lisp saver loop, set-aside, retry, F-5 replacement, undecodable text | pi: handoff, `write-restart-state`, `report-restart-state`, saver loop | pi `judgement`: the loop against § The saver's state machine | **Flaky timing.** Condition waits with deadlines; suite run three times. Controls: truncate-and-rewrite writer → F-5 test red; saver ignoring delay → burst test red; no decode check before write → undecodable-text test red |
| 07 restore | S: § Restore's no-hold tests, F-12, F-13, F-14 restore half, F-10 restore half, quiet-flag cases, seeded minter | pi in two tasks: (a) `build-restore` + `settle-restore` + context/cell constructors; (b) `install-restore`, `greet-window`, quiet adoption, `place-in-context :focus` | **O review** (reason: the build/install split, the `:applying` rule and when publishing reopens are the slice's correctness core) | Controls: unconditional normalise → F-13 test red; install inside the handler → "install that does not return" test red; slot cleared before `on-restore-failed` → F-12 test red; quiet flag cleared before adoption → gap-window focus test red |
| 08 hold | S: § Restore's hold tests, incl. release behind an unwinding item and a held command replaced | pi: `held-p` gating, `release-restore` | pi `judgement` | Control: release ignoring `wm-stopping` → stop test red |
| 09 reading | S: t/saver.lisp degraded starts, F-1 deep nesting (catches escapes itself), F-11 with `WAYLAND_SOCKET` present twice, FIFO, failed-restore set-aside with a fixture WM | pi: `restart-store`, `read-restart-state` | pi `judgement`: order of checks against § Degraded starts' flowchart | Tests set environment variables: a fixture binds and restores them (`sb-posix:setenv`/`unsetenv`), or `restart-store` takes them as arguments with a thin env wrapper (preferred: pure). Controls: `handler-case` for `error` only → F-1 test red; store enabled with `WAYLAND_SOCKET` empty → F-11 test red |
| 10 compose | S: t/restart-headless.lisp (new, integration) session checks; `release-restore-hold` contract | pi: `start` keys + minter seed, `release-restore-hold`, `start-restored`, `main`, exports, facade list, README | pi `judgement` + S read of README against design | Integration is host-only: Sonnet writes, the sub-orchestrator runs. `main` itself is proved in 12 (kill test runs it as shipped) |
| 11 restart | S: three scenarios in t/restart-headless.lisp | sub-orch: fixes only | sub-orch read | **Premise risk:** river announcing every window with its identifier before the first `manage_start` (research Q4). If the restart scenario shows windows without identifiers at restore → one Opus diagnosis; a false premise is an interrupt. The second-river test checks DEC-198's assumption; a failure there is an interrupt too |
| 12 kill, closure | S: kill test (launch helper gains `XDG_RUNTIME_DIR`, config home writes the pid), timing witness via `start-restored` | pi: launch-helper change | S: PHASE-12/VA-1 over the slice diff (`jj diff -r <first>::@`) | Timing witness over its bound → consult (REQ-023 share). VH-1 (the by-hand restart) is the user's: leave it open, list it in the morning report |

## Charter notes for the seat

- **Phase sheets.** `/phase-plan` just before each phase, then `/execute`:
  flip `in_progress`, TDD red/green/**refactor**, green, then `completed`.
  The sub-orchestrator reads each Sonnet test before trusting its red.
- **Negative controls** (table) run in the loaded image or a scratch copy
  whose loaded path is proven, each going red for its own reason; restore
  byte-identical; record the failing count in phase notes. A test that can
  pass only by weakening a control is an interrupt.
- **Consult points**, firing only when they occur: a stack-exhaustion test
  that kills the image (the design's constant-stack premise, 03/04); a
  `throw` from a subscriber doing more than skipping the publish (04);
  `statx` refused in the jail or returning inconsistent values (05); a
  timing test that cannot be made deterministic (06); river not announcing
  identifiers before the first sequence, or a second river reusing the
  socket identity (11); the timing witness over its bound (12); any phase
  failing twice.
- **Parking** (plan graph): 01, 02, 03 or 04 parked → halt (everything
  after needs them), except that 05 may still run. 05 parked → 06 and 09
  cannot run; 07 and 08 can, then halt. 06 parked → 07, 08 run; then halt.
  07 parked → halt (08, 09 need it). 08 or 09 parked → halt (10 needs
  both). 10 parked → halt. 11 parked → halt (12's EN-1). 12 parked → hand
  to audit with 12 open.
- **Deferred, not run work.** Reconcile writes the records in design
  § Code impact and governance, "Records to change at reconcile" (ADR-002,
  REQ-027 and SPEC-001's shared objects; SPEC-001 manage sequence, startup,
  shutdown; DEC-173, DEC-085/090, DEC-193..204 refinements incl. DEC-195
  and DEC-200; PRD-001 § 6; IMP-008; REQ-039 status) and the plan
  variances (C-418, C-340, C-348, C-243).
- **Halt before audit.** Next step after C9: `/audit SL-017`.

## Open, for the seat to settle at preflight

1. SL-016 settled on the line (item 0).
2. Charters: nine, as sketched. The seat may merge C8 and C9 if C8's
   hand-back reports low context, or split C5 if 07's first pi task
   overruns.
3. Opus reviews for 03, 04 and 07 (proposed; confirm with the user),
   plus one Opus diagnosis at an 11 premise failure. Everything else: pi
   `judgement` or the sub-orchestrator's read. No Codex.
4. A phase failing after two attempts: park, push, halt per Parking.

## Run progress

- 2026-12-07 preflight done (notes § Implementation run). Open 1: SL-016 done, no src/t edits. Open 2: nine charters, latitude kept; close each at ~200-250k context. Open 3: confirmed by the user (Opus 03, 04, 07, an 11 diagnosis; no Codex). Baseline 6806 / 0 unit, 967 / 0 integration; jail equals host; all SL-017 syscall probes pass in the write form. C1 first task: rename t/properties.lisp's `snapshot` test struct. Slice started.
- C1 (PHASE-01, 02) completed: rename 25e27d5f; PHASE-01 code 4d56f05d / doctrine 442013c3 (7134 / 0); PHASE-02 code 0d5649e9 / doctrine e4d7fc4e (7259 / 0). Mid-phase, another agent's `doctrine worktree gc` moved the working copy to another line; the user restored it, C1 resumed and reran its controls. Carry to C5 (PHASE-07): D15 (p02-spec.md) — the model cannot read `*rules*`, so `resolve-rule` called with `(nil nil)` must answer the default rule (first of `*rules*`). Sonnet tests needed one fix each phase (invalid minted ids; a vacuous "unequal" helper): sub-orchestrators keep reading Sonnet tests before trusting red.
- C2 (PHASE-03) completed: code 1c0bd6ae / doctrine 25972fb7 (7332 / 0, integration 967 / 0 at 72.5 s). Opus review (7 findings; F-1 major fixed: a bookkeeping-fault test that passed against a wrong drain). Seat ruling on C2's flag: t/control-headless.lisp `requests-failing-before-the-call-post-nothing` now compares the queue before and after instead of expecting it empty — confirmed (inspected the diff): a post by a failing request still lengthens the queue and fails; only the empty-queue premise, broken by the one-at-a-time drain, is gone. Carry to C3: `manage-recorded` may move to t/fixtures/requests.lisp once a second file needs it (RV F-6).
- C3 (PHASE-04) completed: code 22fb89d1 / doctrine 34f978b7 (7487 / 0, integration 967 / 0). Opus review 8 findings (F-1 fixed: recursive `cell-holds-p` replaced by iterative `cell-holds-window-p` at 7 callers in src/wm/context.lisp and seat.lisp — outside the phase's files, same behaviour, gates green: seat accepts, flagged for audit). Seat rulings on C3's flags: (1) VA-1 edge — a subscriber `throw` while a step's error is unwinding replaces that error, so skip-event never reports it; WM state consistent. Judged within the run (a lost report, comparable to the lost publish; no later phase depends on it); escalated to the morning report as the user's call: accept as a documented limit, or a subscriber contract forbidding nonlocal exits / a guard (design change). (2) test-helper changes keep their controls: accepted.
- C4 (PHASE-05, 06) completed: PHASE-05 code 7532cf2e / doctrine 53d5c497 (7529 / 0); PHASE-06 code 460a830d / doctrine 111b0943 (7623 / 0, saver suite ×3 no flake). statx offsets checked against linux-headers-7.3 and glibc-2.44; tmpfs reused an inode within a second, so only nanoseconds told sockets apart (DEC-198's premise observed). Test helpers moved to fixtures (`directory-of` → t/fixtures/directories.lisp after a silent redefinition turned perturb red with `just test` green; `wait-for`/`is-eventually` → t/fixtures/waiting.lisp): accepted. Watch: unit suite at 4.8 s of its 5 s budget (saver tests ~3.5 s) — C6 adds saver tests; keep delays short. Memory recorded: SBCL `condition-wait :timeout` returns without the mutex. Carry to C6 (PHASE-09): reader's size check uses `restart-state-fits-p` (D50); the set-aside mark is consumed only at the write's step 4.
- C5 (PHASE-07) completed: code 388d250f / doctrine 492573a4 (7816 / 0; integration 967 / 0; style-independence pass). Opus review 8 findings, none blocker/major; F-5 deferred to reconcile: SBCL `interactive-interrupt` and `timeout` are `serious-condition`s, so an interrupt during the build is a failed restore and sets a good file aside, where design § Applying a restore's prose says it leaves `:applying` (the code follows the design's listing; nothing interrupts the WM thread today). Existing code changed, same behaviour: `report-guarded` over `say-guarded`; `place-in-context`/`window-arrived` gain `&key (focus t)`; `adopt-new-windows` skips closed windows. EX-4's `add-context :id :ordinal` replaced by existing `make-context` (decided). Unit suite 4.9 s of 5 s (soft budget, reported not failed) → CHR-027. Jail note: pi can run jj by absolute /nix/store path — every brief must say "never run jj". Carries to C6: `manage` skips adoption while held (PHASE-08); quiet flag cleared after the adoption loop; restore test helpers local in t/restore.lisp (`restoring-wm`, `with-restore`, `settled`, `saved-state-named`) — promote if another file needs them.
- C6 (PHASE-08, 09) completed: PHASE-08 code e28129f5 / doctrine 9198b23c (7888 / 0, integration 967 / 0); PHASE-09 code e5acaa96 / doctrine 4ef8e4b4 (8078 / 0; unit suite 5.4 s, over its soft 5 s budget → CHR-027). Deferred to reconcile with PHASE-07 F-5 (same tension): the reader's `serious-condition` handler also takes `interactive-interrupt`, so an interrupt mid-read sets a good file aside (design's cases table names any serious condition). Existing code changed, same behaviour: `path-directory-problem` extracted from `start-control-socket`; `clean-line-text` exported; `file-state-form` catches any serious condition. `restart-store` takes the three variables as keywords defaulting to `uiop:getenv` (`start-control-socket` precedent). Carries to C7: `release-restore-hold` posts `(lambda () (release-restore wm))`; `start-restored` passes `(lambda () (saver-set-aside saver))` as the reader's set-aside function; `main` calls `(restart-store)` bare; its env defaults are exercised only through `main` (10/11). User ruling (2026-12-07): pause for the user at each charter cut-over before chartering the next.
- SL-018 seat note (2026-12-07, relayed by the user): SL-018 PHASE-01 landed on the line (d3ba3e30; gate 8114 / 0). `remove-window` (src/model/tree.lisp) is now `remove-item`; `tree-insert`'s parameter is `item`; new orrery.model exports `recent-first`, `arrived-selection`. SL-018 works in git worktrees `.worktrees/sl-018`, `.worktrees/sl-018-b` (bookmarks `sl-018`, `sl-018-b` at 00eff0a1; change vumkwlku shows divergent, expected): never delete, move, gc or `doctrine worktree gc` them; no jj rebase from this run. RV-084 (SL-018's) sits uncommitted in @: leave it. SL-018 lands only between SL-017 phases. Merge points with SL-017's remaining phases: `src/packages.lisp`, `README.md` (PHASE-10 vs SL-018 PHASE-03).
- C7 (PHASE-10) completed: code d44f4422 / doctrine b3a14871 (8114 / 0, unit 5.4 s; integration 989 / 0 at 73.0 s; perturb pass). VA-1 pass (one new `post`, `release-restore-hold`, on the main thread). ISS-022 (deferred by C7): integration tests that run `main` under headless river (t/session-script.lisp) write `orrery-wayland-N.state` into the real `/run/user/1000` — 18 files seen (wayland-1..3, 6..20; the live session is wayland-4, untouched). Seat ruling: fix as C8's first task — every session-script launch gets a temporary `XDG_RUNTIME_DIR` (the argument PHASE-12/EX-1 plans for the kill test); the 18 existing files are left for the user to delete. Audit note: minter seeding has no non-vacuous session-level test (random generator); the proof is PHASE-07's seeded-minter test plus a code read. Carries to C8: `with-restored-orrery` leaves the hold on (a test releases it); `file-context-names`, `put-text` in t/fixtures/saver.lisp; reuse the pattern of `start-restored-gives-the-wm-what-it-read`.
- C8 (ISS-022 fix, PHASE-11) completed: ISS-022 fix 5d0ee058 (session-script rivers run in a private 0700 runtime directory; proof: no /run/user/1000/orrery-* mtime changed or file added across integration and perturb; ISS-022 resolved); PHASE-11 code 63656eda / doctrine deecb9ac (8114 / 0, unit 5.5 s; integration 1014 / 0 at 76.0 s, over its soft budget → CHR-027). Both premises held, no Opus diagnosis: identifiers announced before the first sequence (restored arrangement equals the recorded one); DEC-198 — two rivers in one private tmpfs dir both took `wayland-1`, identities differ (inode and ctime ns), the file is refused under the second. Perturb's first run: 8 rows "Headless river did not start" from a concurrent foreign integration run exhausting the 32 socket names (ISS-017); rerun green. Foreign uncommitted edit in src/commands/commands.lisp (keymap: promote/demote → Super+z / Super+Shift+z) — not SL-017's; C8's gates ran with it in the tree. Carries to C9: kill test uses `launch-session` as is (runtime dir `(runtime-directory-in *session-directory*)`; state path `<dir>/orrery-<display>.state`); connect through the socket's absolute path as `with-headless-river :xdg-runtime-dir` does. PHASE-12/VA-1 (nothing in src/commands/ changes) must diff committed SL-017 changes only, not @'s foreign commands.lisp edit.
- C9 (PHASE-12) done except VH-1: code fed5c9e1 (tests and fixtures only) / doctrine c765a6c1 (notes, RSK-013). PHASE-12 left `in_progress`: the CLI cannot mark one criterion pending, and `completed` would claim EX-4; flip it once the user reports VH-1 (restart by hand in the daily session). Kill test passes (state decoded 1.00 s after the rename; controls: saver writing only at stop → 3 red, saver ignoring its delay → 3 red). Timing witness via `start-restored` with the production 1 s saver: p95 1.4 ms (N=30) against 50 ms. Slice VA-1 (Sonnet) pass: SL-017's 13 code commits diffed by sha, foreign d3ba3e30, f3e3b0e1, 9a3fb2a0, fcba315e, 969d79d6 excluded (`.doctrine/state/slice/017/p12-sl017-commits.txt`); nothing under src/commands/. verify-vt: all 26 VT PASS, PHASE-01..12. Found under the gate: river frees a killed WM's binding only when it handles the hang-up, so an immediate restart can be refused (`unavailable`); test retries for up to 5 s; production risk → RSK-013 (deferred). C9's last edit (`river-session` moved back to t/restart-headless.lisp) followed its full gate; the seat reran the full host gate after it (below).
- Seat's final host gate (fresh `nix develop`, after C9's last edit, tree at c765a6c1 plus foreign uncommitted `scripts/promote`/`flake.nix`): `just test` 8114 / 0 (unit 5.4 s, over its soft 5 s); `just lint` 0 warnings; `just integration` 1024 / 0 (77.7 s, over its soft 75 s); `just style-independence` pass; `just perturb` exit 0, 19 rows pass. Run halted before audit; next: `/audit SL-017` (PHASE-12 open on VH-1).
- 2026-12-08: VH-1 met by the user (a kill in the daily session, layout intact; accepted by the user as meeting the stop-worded criterion). PHASE-12 completed. All twelve phases completed; next `/audit SL-017`.
