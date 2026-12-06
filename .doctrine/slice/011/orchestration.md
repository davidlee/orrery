# SL-011 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run rev 56), `plan.toml` (9 phases) and `commitment-ledger.toml`
(303 rows, 299 governing; plan-stage variances recorded). Precedent: SL-010's
run (`.doctrine/slice/010/orchestration.md`; its notes § Implementation run
and § Autonomy log). This sketch reuses what worked there.

```
seat (super-orchestrator; human may be away)
  ├── preflight  flake: jzon, socat, jq (PHASE-01/EN-2) · quotient re-probe · baseline
  ├── C1  PHASE-01            L1 model: refusal, table, parsers, request/reply   Sonnet tests, pi code
  ├── C2  PHASE-02, PHASE-03  call-in-wm unwind; command table + lock            Sonnet tests, pi code, pi review
  ├── C3  PHASE-04, PHASE-05  lookups, ~55 conversions, refuse; queries          Sonnet tests, pi code (lanes)
  ├── C4  PHASE-09            answer: line → reply, error names, provider        Sonnet tests, pi code
  ├── C5  PHASE-06            socket server lifecycle, deadlines, main           Sonnet tests, pi code, Opus review
  └── C6  PHASE-07, PHASE-08  bin/orrery + orrery-cli; README (VH pending)       Sonnet tests, pi script
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial, array order 01 02 03 04 05 09 06 07 08.** PHASE-02 has no
phase dependency but shares `src/packages.lisp` with PHASE-03 (RV-049 F-2),
so it runs first inside C2. Nothing else may run in parallel: each phase
reads the one before.

**Charter sizing.** C1 alone: PHASE-01 is the whole pure core (about ten
functions, a JSON library, the largest test file). C2 pairs a small session
fix with the table machinery. C3 pairs the large mechanical conversion with
the thin queries; if C3's context is high after PHASE-04 it hands back and
the seat charters PHASE-05 alone. C4 and C5 are each one heavy phase. C6
pairs the client with PHASE-08's documentation; PHASE-08's VH is the human's.

## Standing facts for every charter

- **jj, not git.** Commit with `jj commit <paths> -m …`, by explicit path
  only. Never `git stash`, never `git checkout`, never a pathless commit.
  Code and `.doctrine/` go in separate commits. The `phases` folder is a
  link into the gitignored state tree: nothing to commit there.
- **Other writers.** Other sessions share this working copy and commit
  `.doctrine/` files (IMP-005 and review work) mid-run. Before a phase first
  edits a file that carries the user's uncommitted edits, ask (PHASE-04/EN-2:
  `commands.lisp`, `context.lisp`); never commit them. If the human is away,
  gate in a host copy with that file taken from the parent (SL-009's
  `gatecopy.sh` precedent). Another writer in a file the phase owns is an
  interrupt. `record-delta` needs `--commit <sha> --force` when the default
  range sweeps in a foreign commit (every SL-010 phase did).
- **Host gate.** After every phase: `just test`, `just lint` (0 warnings,
  layer check; POL-001), `just integration`, `just style-independence`
  (POL-002 perturbation run; required at slice end, run every phase: it alone
  loads the integration system with the unit tests and caught a helper-name
  collision in SL-010). From PHASE-07 on, `just lint` also builds
  `orrery-cli`. Re-baseline at preflight: SL-010's last gate was 3985 / 0 /
  514 / pass, and other sessions have committed since.
- **Known noise.** `just test` prints one run-time warning (undefined
  `TEST-EXIT-RULE`); lint does not count it. ISS-008: lint can fail on a
  cold fasl cache; run it twice before diagnosing.
- **pi's jail.** pi runs `just test` and `just lint`, not `just integration`
  or `just style-independence` (headless river hangs in the jail), and has no
  `jj` and no `nix`. Socket tests (PHASE-09, 06, 07) are integration tests:
  pi writes them and the code, the sub-orchestrator runs them on the host.
  `nix build .#orrery-cli` is host-only (C6). pi's `/tmp` is private: hand it
  files inside the repo.
- **Cite file and function, never a line**, in sheets, briefs and notes.
- **Load order.** New files and their asd places are criteria:
  `src/model/control.lisp` (PHASE-01/EX-7), `src/session/command-table.lisp`
  after `session` (PHASE-03/EX-4), `src/commands/queries.lisp` after
  `commands` (PHASE-05/EX-1), `src/session/control.lisp` after
  `command-table` and before `main`, `t/control-headless.lisp` in
  `orrery/integration` after `headless` (both PHASE-09/EX-5).
  `define-parameter-type` registers at compile time (`eval-when`) or the
  types in `commands.lisp` fail to compile (RV-049 F-1).
- **Exports.** Each new name is exported from its layer package. The facade
  gains exactly `defcommand`, `defquery`, `refuse` (PHASE-03/EX-5),
  `start-control-socket`, `stop-control-socket` (PHASE-06/EX-5);
  `t/layers.lisp`'s facade list follows.
- **User values.** No test reads a shipped default (STD-001): no test reads
  `*command-table*` as shipped, `*read-deadline*`, `*write-deadline*`, the
  line limit or `ORRERY_TIMEOUT`'s default without binding it. Tests state
  behaviour, not shape (STD-002). One helper per idea in `t/fixtures/`
  (STD-003; `with-control-socket` is one). Pure tests for decisions; e2e
  only for what nothing else covers. Write less code. Two-space indentation.
- **Socket test paths.** Each socket test uses its own path in a fresh
  directory of mode 0700 (start checks the parent), short enough for the
  107-byte limit. Reuse `fresh-temporary-directory` (t/fixtures/directories.lisp)
  and set the mode.
- **Ledger.** At each `/phase-plan`: run the staleness check
  (lib:reference/commitment-ledger.md § Refresh), then copy the phase's
  governing rows' quotes into the sheet. Ledger bookkeeping goes to Sonnet;
  the sub-orchestrator decides what a variance is. Each realisation choice
  made in a phase is a variance row with `phase = "PHASE-NN"`.
- **Reviews.** RV-047 (design), RV-048 and RV-049 (plan) are concluded,
  RV-050 waived. Do not reopen them; new problems go to the Autonomy log or
  backlog. RV-047 F-1 (probe) and F-2..F-6 (control) are transcribed onto
  exits; the raiser's verification of each transcription is the seat's
  (Open, item 3), not a charter's.
- **Negative controls.** Every routed finding's exit names an incorrect
  candidate. Show it red: run the candidate (in a scratch copy for src
  mutations, sources `touch`ed after `rsync`, SL-010 friction) and record
  the failing test count in notes. A test that can only pass by weakening
  a control is an interrupt.

## Per phase

Tier key: **pi** is `implement` or `judgement` via quotient; **S** is
Sonnet (`capsule-worker` with a model override); **O** is Opus. Each Claude
spawn logs its reason.

| phase | phase-plan | tests | code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|---|
| 01 model | S drafts sheet + ledger quotes | S: `t/control.lisp`, EX-8's list over a test-built table; the field-type and line-encoding cases byte-exact | pi: `src/model/control.lisp` | host gate; `verify-vt`; VA-1 (layer check, no mutation of the table argument) | pi `judgement`: perform-call's order (collect, resolve, apply only without refusal); `table-add-entry` signals before returning | jzon's mapping of NIL / empty arrays / `null` → EX-6 pins NIL as null for `:string` and `[]` for lists; strictness of `parse-request` (trailing content, unknown keys) needs jzon's strict reader, read its API first |
| 02 call-in-wm | sub-orch drafts (small) | S: the F-2 control as an integration test beside the existing `call-in-wm` tests (`t/shutdown.lisp`), shown red on the current body | pi: `unwind-protect` cleanup, `call-unwound` | host gate incl. integration; VA-1 red run recorded | sub-orch reads the diff | a cleanup that also fires on the normal path and double-settles → test both a normal return and the escape |
| 03 table | S drafts | S: F-4 arm (b) overlap and clash tests (overlap needs a hook to hold the first definition between check and publish: design it into the lock, not a sleep); expansion tests; cold compile in `t/cold-cache.lisp` | pi: `src/session/command-table.lisp`, facade exports | host gate incl. integration (cold compile); `verify-vt`; VA-1 red without the lock | pi `judgement`: expansion order (declaim at top level, then lock: check, defun, publish); compile-time type registration | a flaky overlap test → a deterministic hold point, never timing. Cold-compile warning → the top-level `declaim` (design § Generations) |
| 04 convert | S drafts; inventory of every defun in `commands.lisp` with stays/converts per design § What converts | S: F-8 `exit-session` cases beside the existing test in `t/commands.lisp`; F-7 refused-with-state-unchanged per refusing command; lookup tests | pi in lanes: (1) types, lookups, `refuse` sites, `exit-session-supported-p`; (2) the ~55 conversions, mechanical | host gate; `verify-vt`; VA-1 greps (no keymap/bindings change; `warn` only at the two orphaning notes) | pi `judgement` over the conversion diff: only first lines change, no body edited | user edits in `commands.lisp`/`context.lisp` (EN-2: ask). A conversion that changes a body → the review above. The existing exit-session warning test's words must survive |
| 05 queries | sub-orch drafts (small) | S: queries through `perform-call` over a test WM | pi: `src/commands/queries.lisp` (`attachable-windows` does not exist: filter `wm-windows` by `attachable-p`) | host gate; `verify-vt` | sub-orch | `focused` must read the primary seat's focus in the current cell |
| 09 answer | S drafts | S: `t/control-headless.lisp` answer tests: F-4 arm (a) with an injected table; failed; no-answer with the WM held; nothing posted for pre-call failures | pi: `answer`, `current-command-table`, asd entries | host gate incl. integration; VA-1 red with a constant table | pi `judgement`: one provider call per request; every condition mapped once | holding the WM thread past the start timeout in a test → reuse PHASE-02's hold technique |
| 06 server | **S** drafts; the riskiest phase: ASM-003 and the sb-posix/alien calls (deadlines, `fstat` dev/ino, directory owner/mode) settled first by a spike | S: F-1 probe tests (regular file, unlistened, bound-not-listening via `sb-bsd-sockets` bind without listen, live listener, two concurrent starts, replacement while listener open, before stop and before rollback, inode recorded); F-5 controls (back-pressure shown first, pending/started stop); serving-loop tests; ASM-003 | pi: `src/session/control.lisp` lifecycle + loop, `main` wiring, perturbation rows; **O** if pi fails twice | host gate incl. integration and style-independence; VA-1 ASM-003 settled (`doctrine knowledge settle`); VA-2 controls red; VA-4 code read of close-after-unlink | **O review** (reason: the socket's ownership and stop/rollback order are the slice's trust boundary and RV-047's blocker) | ASM-003 false (accept does not wake) → **interrupt**: the design depends on it. Stop order regressions → VA-4 read plus F-1 replacement tests. Flaky deadline tests → raise the bound in the test binding, never remove the deadline |
| 07 client | S drafts | S: client tests in `t/control-headless.lisp` driving `bin/orrery` (lines, `--json`, `-`, exits, F-3 cases incl. a filled listen queue and the ORRERY_TIMEOUT rejects, closed-without-reply); F-6 packaged run with PATH lacking jq/socat via `ORRERY_CLI` | pi: `bin/orrery` (under 50 lines); sub-orch: `flake.nix` `orrery-cli`, `justfile` (host: nix) | host gate incl. `nix build`, shellcheck via lint | sub-orch counts lines and greps for command names | 50-line budget exceeded → `/consult` (DEC-119: a feature needing more replaces it). `just integration` must set `ORRERY_CLI`; unset fails, never skips |
| 08 live | sub-orch drafts | none beyond VT-1 | pi: README section | host gate | sub-orch | river init and the profile install are outside the repo: the human's, with VH-1. Record PHASE-08 VH-1 pending, as SL-010 did |

## Charter notes for the seat

- **Slice status.** SL-011 is `ready`. Move it to `started` before C1.
- **PHASE-01/EN-2 is the seat's, at preflight, with the human present.**
  Edit `flake.nix`: `com_dot_inuoe_dot_jzon` (nixpkgs attribute, checked) in `sbcl.withPackages`; `socat` and `jq`
  in the dev tools. Reload direnv, confirm `(asdf:load-system
  "com.inuoe.jzon")` loads, re-probe the quotient write form (it must see the
  new SBCL), commit the flake by path. Done before C1, so no charter changes
  the environment. `jzon` is DEC-118's accepted dependency, not a new one.
- **Phase sheets.** Each phase runs `/phase-plan` just before it, then
  `/execute`: flip `in_progress` → TDD red/green/**refactor** → green →
  `completed`. A sub-orchestrator reads the test, not a keyword hit, and
  reads a Sonnet-written fixture before trusting its red.
- **VT gate.** `doctrine slice verify-vt 11` at each phase's end.
  UNATTRIBUTABLE or FAIL for a later phase's file is expected. A keyword
  reached one helper away stays a keyword variance for audit; never add a
  keyword to a comment.
- **Record delta.** `doctrine slice record-delta 11` after `completed`.
- **Consult points** fire only when they occur: a phase that cannot end
  green after two attempts; ASM-003 false; a named function whose shape
  changed (returns to `/design`); the client over 50 lines; a test that can
  pass only by weakening a negative control. Every phase depends on the one
  before, so a parked phase ends the run: push a notification and write the
  morning report.
- **Deferred to reconcile**, not to the run: design § Governance changes for
  reconcile (REQ-020, REQ-027 AC3, REQ-028, SPEC-001, PRD-001, PRD-002,
  DEC-090, DEC-103, IMP-056, IMP-060).
- **Halt before audit.** After C6, write the morning report. The next steps
  are the human's PHASE-08 VH-1 (river init line, `orrery-cli` in the
  profile, the two picker pipelines, latency), then `/audit SL-011` (which
  also takes the raiser's RV-047 verification).

## Open, for the seat to settle at preflight

1. Re-probe the quotient forms after the flake change: write form runs
   `just test` and `just lint` green with jzon loadable; `just integration`
   and `just style-independence` host-only. Record the baseline counts.
2. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`: both unset at planning (spawns run
   in the background; depth ok). Permission mode: check and log.
3. **RV-047 transcription verification: left to `/audit` (user, 2026-12-06).**
   The RV-048 commitments reviewer checked the six transcriptions (criterion
   sketches intact; F-4 split across PHASE-03/EX-3 and PHASE-09/EX-2). The
   raiser's formal verify on RV-047 happens at audit; the run does not touch it.
4. `jj st` at preflight: note what other sessions hold dirty.
5. Charters: **6, as sketched (user, 2026-12-06).** Opus reviews PHASE-06 only.

## Run progress

(seat appends one entry per charter)

- **C1 · PHASE-01 · completed** (2026-12-06). Code 98c88348, doctrine 24cb36b5. Gate 4168 / 0 warnings / 517 / pass. Controls A–H red (1–2 checks each). Spawns: Sonnet ×2 (sheet + ledger; contract tests). pi ≈ $0.10. Lesson: the negative-control harness must load the scratch copy's system, not the repo's (first batch ran green against the real code; friction recorded). Runtime API names fixed in `.doctrine/state/slice/011/phase-01-api.md` (gitignored); the code is now their source. Open for audit: EX-9 wording (t/layers.lisp) drifts; bad-arguments text is `expected window`, not the design's "e.g." `expected @id`.
- **C2 · PHASE-02, PHASE-03 · completed** (2026-12-06). PHASE-02 code ff68d3aa, doctrine e098b9a2; gate 4170 / 0 / 522 / pass; F-2 control red (2). PHASE-03 code 30b978a4, doctrine 457ca26f; gate 4241 / 0 / 524 / pass; 8 controls red (1–5 each). Spawns: Sonnet ×2 (F-2 test; PHASE-03 sheet + ledger + tests). pi ≈ $0.14. Two Sonnet tests too weak at first (controls stayed green); strengthened. Friction (2nd time): CL_SOURCE_REGISTRY set before `direnv exec` is overridden by .envrc; set it inside (`direnv exec . env CL_SOURCE_REGISTRY=… sbcl`). For audit: `commands` doc field (C-131); tests copy the shipped `commands` entry and `string` type into a test-built table (narrow STD-001 reading; no assertion on the shipped table).
- **C3 · PHASE-04, PHASE-05 · completed** (2026-12-06). PHASE-04 code 98f5befe, doctrine 59feef84; gate 4308 / 0 / 524 / pass; controls A–G red; 68 commands converted (variance C-11), exit-session text helper (C-33). PHASE-05 code 2458b36e, doctrine d8cf504a; gate 4335 / 0 / 524 / pass; controls H–M red. Spawns: Sonnet ×2 (PHASE-04 sheet + inventory + tests; PHASE-05 tests). pi ≈ $0.25. Friction: pi found jj in /nix/store and ran a read-only probe; briefs now forbid jj/git. Seat ruling: PHASE-05/EX-2 (shipped queries through perform-call) outranks the orchestration note against extending C2's shipped-entry pattern; accepted, routed to audit as one STD-001 variance (`shipped-entry` helper, C2 + C3). For audit: shipped `context`/`window` types not unit-tested (PHASE-09 covers e2e); `cycle-rule` bound to a key but stays a defun per PHASE-04/EX-1, so not socket-reachable.
- **C4 · PHASE-09 · completed** (2026-12-06). Code 2b8defed, doctrine 8de7eddc; gate 4335 / 0 / 560 / pass; controls A–E red (1–7 each; loaded path printed). Spawns: Sonnet ×1 (sheet + ledger + tests; sound first time). pi ≈ $0.05; one pi bug (request-error into validate-request) fixed by the charter. Review F1 fixed: outcome-reply moved to `:no-error`, so reply-building faults reach PHASE-06's `internal`. Carry to PHASE-06: the serving loop maps non-error serious conditions and reply-building faults to `internal`; `with-held-wm` (local to t/control-headless.lisp) serves the pending-stop tests.
- **C5 · PHASE-06 · completed** (2026-12-06). Code 0b8e01f0, doctrine edc4ccb1; gate 4388 / 0 / 687 / pass (perturbation 14 rows incl. read-deadline, write-deadline, line-limit). ASM-003 validated and settled: `socket-shutdown :io` wakes a blocked `socket-accept` (EINVAL); close alone does not. Deadlines via `sb-sys:with-deadline` on a non-blocking socket; identity via `lstat` dev/ino. Controls A–J red (1–19 each); F and G needed stronger tests first. Opus review (user ruling): 0 blockers, 5 should + 5 nits fixed, 2 deferred. Spawns: Sonnet ×1 (sheet + ledger + tests; ran a read-only `git diff --stat` against the brief, friction), Opus ×1 (review). pi ≈ $0.18. For audit: stop's join fixed at 2 s while deadlines are configurable (silent client + deadlines ≥ 2 s → false "in flight"); bind-to-lstat window unnamed in the design; step 5 shuts the connection down rather than closing it (variance).
- **C6 · PHASE-07, PHASE-08 · completed** (2026-12-06). PHASE-07 code 47904fb5, doctrine 4909e893; bin/orrery 39 lines, no command names; gate 4388 / 0 (lint builds orrery-cli, shellcheck passes) / 779 / pass (perturbation 14 rows with ORRERY_CLI); controls A–F red, F-6 unset ORRERY_CLI fails not skips. PHASE-08 README 65f26f8d, doctrine 7c9b1f11; VH-1 and EN-1 (`just promote`, restart) pending, the human's. Spawns: Sonnet ×1 (sheet + ledger + client tests; sound). pi ≈ $0.04. Friction: pi implemented while Sonnet's red-first run was live (confounded red; control E replaced it). nix needed `git add bin/orrery` (flake reads tracked files only). For audit: err line on stderr is `NAME: message` with the reply's err name (e.g. `refused: …`); `scripts/perturb-defaults.lisp` run directly needs ORRERY_CLI set by hand (the just recipes set it).

**Run halted before audit** (2026-12-06). All nine phases completed; no phase parked; no escalations. Next: the human's PHASE-08 EN-1/VH-1, then `/audit SL-011` (with the raiser's RV-047 verification).
