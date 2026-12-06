# SL-012 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the run.
It is a starting point, not a contract. Authority stays in `design.md`
(locked, run rev 60), `plan.toml` (9 phases) and `commitment-ledger.toml`
(204 commitments; 26 variances by audit, one of them plan-stage: C-99 `*cursor-theme*` in
`src/wm/cell.lisp`). Precedent: SL-011's run (`.doctrine/slice/011/orchestration.md`,
its notes § Implementation run and § Autonomy log), which this sketch reuses.

```
seat (super-orchestrator; human may be away)
  ├── preflight  wait for SL-011 to halt · flake: wlr-protocols (PHASE-01/EN-2) · quotient re-probe · baseline
  ├── C1  PHASE-01            virtual pointer, held keyboard, pointer-position, F-5 demonstrate   S tests, pi code, seat-run clean shell
  ├── C2  PHASE-02, PHASE-03  buttons in keymaps; click focus + take-focus (ISS-007)              S tests, pi code, pi review
  ├── C3  PHASE-04, PHASE-05  plan inputs, currency, hit test; pure drag + resize edits           S tests, pi code, pi review
  ├── C4  PHASE-06            drag session over manage, drag-resize                               S tests, pi code, O review
  ├── C5  PHASE-09            real resize gesture, release batch, F-6 three mutations             S tests, pi code
  ├── C6  PHASE-07            tree-swap-items, drop, tile premise, outlines, swap-last          S tests, pi code, O review (swap only)
  └── C7  PHASE-08            cursor theme, default bindings, style-independence (VH-1 pending)   pi code, S notes
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial, array order 01 02 03 04 05 06 09 07 08.** The plan allows
PHASE-04/05 beside PHASE-02/03. This sketch does not use that: there is one
working copy and one fasl cache (`~/.cache/common-lisp`), the phases share
`src/packages.lisp`, `orrery.asd` and `t/layers.lisp`, and two gates running
at once would each see the other's half-finished edits. The saving is about
one charter's wall time, and the human is away.

**Charter sizing.** C1 alone: a new protocol, two fixtures, and the F-5
demonstration, which must run on the host. C2 pairs two medium phases that
share the bindings test file; if C2's context is high after PHASE-02, it
hands back and the seat charters PHASE-03 alone. C3 pairs two pure L1 phases.
C4, C5 and C6 each get one heavy phase. C7 is small. If C6 ends with context
to spare, the seat may give PHASE-08 to C6 as well (6 charters).

## Standing facts for every charter

- **jj, not git.** Commit with `jj commit <paths> -m …`, by explicit path
  only. Never use `git stash`, `git checkout`, or a commit without paths.
  Code and `.doctrine/` go in separate commits. `phases/` links into the
  gitignored state tree: nothing there to commit.
- **Other writers.** Other sessions share this working copy. They commit
  `.doctrine/` files mid-run, for example SL-013 design work (SL-013,
  fullscreen and maximised, is in design). Note `jj st` at preflight and
  never touch or commit what it lists. Before a phase first edits a file
  that holds someone else's uncommitted edits: if the human is present, ask;
  if not, run the gate in a host copy with that file taken from the parent
  commit (SL-009's `gatecopy.sh` precedent). Another writer in a source file
  the phase owns is an interrupt. `record-delta` needs `--commit <sha>
  --force` when the default range sweeps in a foreign commit.
- **SL-011 has landed first** (preflight item 1). Commands are now
  `defcommand` forms in the session's command table (SL-011 PHASE-03/04).
  `drag-resize`, `drag-swap` (PHASE-06/07) and `swap-last` (PHASE-07) are
  `defcommand`s of no arguments, like `swap-next`. The control socket can
  therefore call `drag-resize` and `drag-swap`. `*press*` is NIL there, so
  the start guard does nothing, as design § The drag session → Start says
  (guard 1). Whether that call should return a typed refusal (SL-011's
  `refuse`) instead of doing nothing silently is a realisation choice. Make
  it a variance row and put it in the Autonomy log for audit. Do not change
  the guard.
- **Host gate.** Run after every phase, from the repo root, as
  `direnv exec . just <recipe>`: `test`, `lint` (0 warnings, layer check;
  POL-001), `integration`, `style-independence` (POL-002; it is required only
  at slice end, but run it every phase, because it alone loads the
  integration system together with the unit tests). Re-baseline at
  preflight; SL-011's final gate is the starting point.
- **Known noise.** ISS-008: lint can fail on a cold fasl cache, so run it
  twice before diagnosing. The jail shares the fasl cache with the host, so
  do not run a host gate and a jail compile at the same time.
- **pi's jail.** pi runs `just test` and `just lint`. It cannot run
  `just integration` or `just style-independence` (headless river hangs in
  the jail), and it has no `jj` and no `nix`. Every headless test in this
  slice (`t/pointer-headless.lisp`, `t/drag-headless.lisp`, the headless
  parts of `t/bindings.lisp`) works the same way: pi writes the test and the
  code, and the sub-orchestrator runs the test on the host. pi's `/tmp` is
  private, so give it files inside the repo. `CL_SOURCE_REGISTRY` must be set
  inside `direnv exec` (`direnv exec . env CL_SOURCE_REGISTRY=… sbcl`),
  because `.envrc` overrides it (SL-011 friction).
- **Headless tests must not depend on timing.** A test synchronises on an
  observed event (the observer, probes, semaphores), never on a `sleep`. If a
  headless test fails intermittently, diagnose it as a bug. Rerunning until
  it passes is not a fix, and the bound is raised only through a test
  binding.
- **Cite file and function, never a line number**, in sheets, briefs and
  notes.
- **Load order and new files** are set by the criteria.
  `t/fixtures/pointer.lisp` loads in `orrery/integration` after `headless`,
  and `t/pointer-headless.lisp` also loads there (PHASE-01/EX-7).
  `t/drag-headless.lisp` goes in `orrery/integration`. `t/drag.lisp` and
  `t/drag-session.lisp` go in `orrery/tests`. `t/fixtures/drags.lisp` follows
  STD-003. `src/model/drag.lisp` uses no WM or session symbol (PHASE-05/EX-6),
  and `src/wm/drag.lisp` lives in the WM layer.
- **Exports.** Each new name is exported from its layer package, and
  `t/layers.lisp` follows (PHASE-02/EX-9, PHASE-04/EX-7).
- **Reuse, don't add.** `plan-tiles` derives from `plan-windows`,
  `plan-placement` and `placement-visible-p` (plan § Notes).
  `rect-outline` is `selection-outline`'s body, lifted out (PHASE-07/EX-4).
  `post-press` is the one helper both pressed adapters share
  (PHASE-02/EX-6). `designator-with-modifiers` replaces both places that
  rebuild a key with extra modifiers (PHASE-02/EX-3). The observer gains
  methods; nothing duplicates it.
- **User values.** No test reads a shipped default without binding it
  (STD-001): `*root-keymap*`, `*cursor-theme*`, `*minimum-share*`, the swap
  outline constants, `*style*`. Each headless test binds what it presses.
  Tests state behaviour, not shape (STD-002). Use one helper per idea in
  `t/fixtures/` (STD-003). Write less code. Indent with two spaces.
- **Ledger.** At each `/phase-plan`, run the staleness check
  (lib:reference/commitment-ledger.md § Refresh), then copy the phase's
  governing rows' quotes into the sheet. Sonnet does the ledger bookkeeping;
  the sub-orchestrator decides what counts as a variance. Each realisation
  choice made in a phase becomes a variance row with `phase = "PHASE-NN"`.
- **Reviews.** RV-051 (design), RV-052 and RV-053 (plan) are concluded. Do
  not reopen them; new problems go to the Autonomy log or the backlog.
  RV-051 F-5 is transcribed onto PHASE-01/EX-2 and F-6 onto PHASE-09/EX-2,
  and the raiser has verified both transcriptions.
- **Negative controls.** These phases must show a test red, then green:
  PHASE-03/EX-6 (only the pointer binding's destroy request omitted),
  PHASE-09/EX-2 (three mutations), and every red-first unit test. Run each
  mutation in a scratch copy whose system the harness actually loads (SL-011
  C1 lesson: the first batch ran green against the real code). `touch` the
  sources after `rsync`. Record the failing count in the phase notes. A test
  that can pass only by weakening a control is an interrupt.

## Per phase

Tier key: **pi** is the `implement` or `judgement` profile via quotient;
**S** is Sonnet (`capsule-worker` with a model override); **O** is Opus.
Each Claude spawn logs its reason.

| phase | phase-plan | tests | code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|---|
| 01 test env | S drafts the sheet and ledger quotes | S: `t/fixtures/pointer.lisp` self-test for `with-held-modifiers` (start probe, body inside the hold, failure when the body outlives it); `t/pointer-headless.lisp` F-5 motion + press | pi: asd protocol entry, the fixture (`pointer-move-to`, `pointer-press`, `pointer-release`, `drag` with a one-flush final batch), observer `:after` on `window_interaction`, seat `pointer-position` + adapter | **host only**: the F-5 clean-shell run (XDG fallback roots empty), then the headless run, both recorded with the observed values (VA-1); host gate | sub-orch reads the fixture: the final waypoint, release and frame go out in **one write** (EX-3) | The vendored cl-wayland-client may mis-marshal a new message (3aee1b6 precedent) → test the generated requests first with one motion. If the bug is in the vendored code: one O diagnosis, then an interrupt if the fix would leave `vendor/`. `wtype` hold timing → probes and semaphores, never sleeps. `pointer_position` arrives only in a manage sequence, so the test causes one first (EX-2) |
| 02 buttons | S drafts | S: `t/keys.lisp` (parse, print, `equalp` key ≠ button, Mouse9), `t/reconcile.lisp` mixed diff, `t/keymap.lisp` cancel button, `t/seat.lisp` `*press*` (bound, NIL outside a press, restored after an error); headless lifecycle + mode-local button in `t/bindings.lisp` | pi: `src/model/keys.lisp` designator, `designator-with-modifiers`; `make-binding-object` / `destroy-binding-object` (the only type dispatch), `run-target` binds `*press*`, `post-press` | host gate incl. integration; `verify-vt` | pi `judgement`: no type dispatch outside creation and destruction; Shift normalisation applies to keysyms only | A second binding table or a twin reconcile appears → DEC-003/006/012, review rejects it. The mode-local test's probes are root bindings: enter and leave the mode inside the hold (EX-8) |
| 03 click focus | sub-orch drafts | S: every EX-2 caller (send / silent), click in the current cell, in another cell, during a pending switch; headless click; EX-6 witness red with only the destroy request omitted | pi: `take-focus`, `click-focus`, caller edits, the `window_interaction` adapter | host gate; VA-1 red then green, recorded | sub-orch reads the caller list against design § Click focus → Target behaviour | `take-focus` changes existing focus behaviour → existing focus tests must stay green unchanged. If one needs editing, that is drift: log it. The switcher commit calls `forget-sent-focus` (DEC-129) |
| 04 plan/hit | S drafts | S: `t/fixtures/plans.lisp` known rects (gaps, hidden entry); `plan-current-p` fails per input; hit edges half-open; overlap tie-break by the plan's own history; render records `rendered-cell` | pi: plan `area`/`history`, container-entry `content`, `plan-current-p`, `hit-tile`, `plan-tiles` (derived), `rendered-cell` | host gate; `verify-vt` | pi `judgement`: `plan-tiles` reuses the existing functions; there is no coordinate translation | New plan slots ripple into every plan constructor and fixture → `evaluate` sets them. Find every `make-plan` site before editing. SL-013 (design) may also touch `plan.lisp` later: not this run's concern |
| 05 pure drag | S drafts | S: `t/fixtures/drags.lisp`; `t/drag.lisp` covering every EX-5 case (grid cells, nearest edge for the centre, fallback, lone window, the liveness table, focus-history end for swap and resize, reserve N px → N px, path independence, past minimum and back, coupled reserve at zero delta) | pi: `src/model/drag.lisp` | host gate; `verify-vt`; layer check (no WM symbol) | pi `judgement`: `resize-tree` rebuilds from `drag-plan`'s tree using the total delta; `tree-move-edge` is unchanged (DEC-028) | Fraction sign per edge and the owner's CONTENT extent (not the rect) → tests pin both. Coupled reserve: assert exactness at zero delta only (F-15 tolerated) |
| 06 session | **S** drafts; the riskiest phase | S: `t/drag-session.lisp` over `manage` with `t/fixtures/requests.lisp`, every EX-6 row (unlock sequence, lock mid-drag, `:ending` lifecycle, one drag in the WM, seat removal sends no `op_end`, `op_start_pointer` never after that seat's `op_end` in one sequence) | pi: seat `drag` slot, WM `locked-p`, `src/wm/drag.lisp`, manage steps (clear `:ending` before the drain; `settle-drags` right after `arrange`), adapters, `defcommand drag-resize`; **O** if pi fails twice | host gate; `verify-vt` | **O review** (reason: request ordering inside a manage sequence and the `:ending` state machine are where river protocol errors and stuck grabs come from; RV-051's main findings sat here) | A start that sends `op_start_pointer` after that seat's `op_end` → protocol error; EX-6 asserts against it. `river_window_v1.closed` must keep updating state before the drain (EX-1) |
| 09 gestures | S drafts | S: `t/drag-headless.lisp` resize gesture (divider at x2 not x1; delta first seen in the `op_release` sequence; slot NIL next sequence; a second drag measured from its own start); observer records `manage_start`, `op_delta`, `op_release` | pi: observer extensions, any fixture repair | **host only**: the gesture plus the three F-6 mutations, each red then restored green, recorded (VA-1); host gate | sub-orch reads each mutation diff: it must be the named incorrect candidate, not a nearby one | The release-batch test can pass by luck if the flush splits → it relies on PHASE-01's one-write `drag`. Check that the fixture still does one write. A flaky test is a bug (see Standing facts) |
| 07 swap | S drafts | S: `t/tree.lisp` `tree-swap-items` (siblings, across containers, a container item, the design's two weight examples, every no-op case by `eq`: identical, absent, `:root`, the tree itself, ancestor; double swap restores by value); `t/chrome.lisp` outlines (5 px and 1 px tiles, width 0, secondary seat); `t/drag-session.lisp` drop, tile premise, closed target, rule redefined mid-drag; `t/commands.lisp` `swap-last`; headless A/B/C swap | pi: `tree-swap-items` (three replants), `rect-outline`, `swap-outlines`, `desired-chrome` argument, the drop and tile premise, `drag-swap`, `swap-last` | host gate; `verify-vt` | **O review of `tree-swap-items` and the drop only** (reason: three replants over lineages that share containers; DEC-124 changed in review because two could not work) | The `selection-outline` refactor changes the selection's drawing → existing chrome tests stay green unchanged. Design said primary-seat-only swap outlines; EX-5 says whichever seat holds the drag: **EX-5 rules** (drafting choice revised in review) |
| 08 cursor, defaults | sub-orch drafts | pi: `t/seat.lisp` sent once per seat; `t/session.lisp` env only when set | pi: `*cursor-theme*` in `src/wm/cell.lisp` (C-99), `sent-cursor-theme`, `reconcile-cursor-themes` (with the version < 2 warning), spawn env, three root bindings, perturbation row | host gate incl. `style-independence` (EX-6); VA-2: S checks that notes list every EX-7 reconcile item | sub-orch | Super+Shift+Tab must not clash with the switcher mode's own binding (EX-3). **VH-1 is the human's**: record it as pending, as SL-010 and SL-011 did |

## Charter notes for the seat

- **Slice status.** SL-012 is `ready`. Move it to `started` before C1.
- **PHASE-01/EN-2 is the seat's, at preflight, with the human present.** In
  `flake.nix`, `WAYLAND_PROTOCOL_DIRS` gains `${pkgs.wlr-protocols}/share/wlr-protocols`
  as its **last** entry, and `dev-tools` gains `pkgs.wlr-protocols`. Reload
  direnv and confirm the virtual-pointer XML is found on the path. Re-probe
  the quotient write form, which must see the new closure. Commit the flake
  by path. Do all of this before C1, so no charter changes the environment.
  `wlr-protocols` is protocol XML used only at build time, not a runtime
  dependency (design § Code impact, flake.nix row).
- **Phase sheets.** Each phase runs `/phase-plan` just before it, then
  `/execute`: flip `in_progress`, TDD red/green/**refactor**, green, then
  `completed`. A sub-orchestrator reads the test itself, not just a keyword
  hit, and reads a Sonnet-written fixture before trusting its red.
- **VT gate.** Run `doctrine slice verify-vt 12` at the end of each phase.
  UNATTRIBUTABLE or FAIL for a later phase's file is expected. A keyword
  reached one helper away stays a keyword variance for audit; never add a
  keyword in a comment.
- **Record delta.** Run `doctrine slice record-delta 12` after `completed`.
- **Consult points** fire only when they occur: a phase that cannot end green
  after two attempts; a fix needed in `vendor/` beyond a local patch; a named
  function whose shape changed (that returns to `/design`); a test that can
  pass only by weakening a negative control; the PHASE-01 assumption failing
  (river sends `pointer_position` before the pressed binding's manage
  sequence; design § Assumption). Every phase depends on the one before, so
  a parked phase ends the run: push a notification and write the morning
  report.
- **Deferred to reconcile**, not to the run: design § Governing rules →
  changes for reconcile: DEC-011 (binding count from the code), DEC-017
  amendment, PRD-001 §6, and the review refinements to DEC-120, DEC-122,
  DEC-124, DEC-127 and DEC-133. PHASE-08/EX-7 lists them in notes.
- **Halt before audit.** After the last charter, write the morning report.
  The next steps are the human's PHASE-08 VH-1 (live: click focus,
  Super+right-drag resize, Super+left-drag swap with outlines, Super+Shift+Tab
  keep or move), then `/audit SL-012`.

## Open, for the seat to settle at preflight

1. **SL-011 must have halted first.** At sketch time (2026-12-06) SL-011's
   run is live in this working copy (PHASE-04 done; PHASE-05, 09, 06, 07, 08
   remain). It edits `src/commands/commands.lisp`, `src/packages.lisp`,
   `orrery.asd`, `t/layers.lisp` and `flake.nix` (PHASE-07, `orrery-cli`).
   All of those are SL-012's files too, and both runs' gates start headless
   river and share the fasl cache. Do not start C1 until SL-011's seat has
   written its morning report (user, 2026-12-06: wait; no separate jj
   workspace).
2. Re-probe the quotient forms after the flake change. The write form must
   run `just test` and `just lint` green and must find wlr-protocols.
   `just integration` and `just style-independence` are host-only. Check
   whether `wtype` and `foot` exist in the jail (only the host needs them).
   Record the baseline counts.
3. `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`: both unset at sketch time (spawns
   run in the background; depth is fine). Check the permission mode and log
   it.
4. Run `jj st` at preflight and note what other sessions hold dirty (at
   sketch time: `.doctrine/` backlog, memory, observation and review files,
   `AGENTS.md`, `t/control.lisp`, `t/fixtures/command-table.lisp`; the last
   two are presumably SL-011's in-flight work).
5. Charters: **7, as sketched (user, 2026-12-06)**; the seat may fold
   PHASE-08 into C6 if context allows. Opus reviews PHASE-06 and PHASE-07's
   swap edit and drop only (user, 2026-12-06).

## Run progress

(the seat appends one entry per charter)

- **C1 · PHASE-01 · completed** (2026-12-06). Code ed376c41, doctrine 5f2645f2. Gate 4392 / 0 / 798 / pass; verify-vt VT-1..5 PASS. Controls red: unit (undefined SEAT-POINTER-POSITION), F-5 adapter no-op (2 of 5), observer no-op (2 of 5); run in the loaded image, each red for its own reason (seat accepts; for audit). F-5 clean shell (empty XDG roots, fresh fasl cache): virtual-pointer client generated from the pinned wlr-protocols; pointer-headless 19/19. Observed: move (123 . 321) + click → one window_interaction, pointer-position (123 . 321); (700 . 50) → (700 . 50); river's initial (100 . 100). `drag` flushes last move + release + frame in one write (EX-3, read by C1). Vendored marshalling risk retired. Spawns: Sonnet ×2 (sheet + ledger; contract tests). pi ≈ $0.09. Other writers rewrote 6be44b7 → e478071 and c0b6141 → f206c4a mid-run; record-delta used range `e478071^..ed376c41` (sweeps three doctrine-only commits; for audit). Carry to PHASE-02: hold body must finish within `*hold-milliseconds*` (3000); multi-waypoint gestures bind it longer; evdev button constants may merge into `*buttons*`.
- **C2 · PHASE-02, PHASE-03 · completed** (2026-12-06). PHASE-02 code 6e8a4700, doctrine f05f6041; gate 4465 / 0 / 818 / pass; VT-1..8 PASS; red first 18 unit + 2 integration. pi judgement review: 10 findings, F3 rejected (EX-1 is the contract). PHASE-03 code 632b9672, doctrine c0fb5cdf; gate 4498 / 0 / 829 / pass; VT-1..5 PASS; EX-6 control (scratch copy, loaded path confirmed; only the destroy request removed): `mode-local-button` 3 of 14 red; the table-side check alone does not catch it. No existing focus test edited. Spawns: Sonnet ×4 (PHASE-02 sheet + 36 quotes; PHASE-02 tests; PHASE-03 tests + witness; ledger: 5 variance rows + 25 quotes). pi ≈ $0.17. Sonnet's `named-windows` fixture clobbered `t/arrangement.lisp`'s helper under style-independence only (renamed `windows-by-name`). `just perturb`: the `rules` row failed (click tests read shipped `*rules*`; fixed); `keymap-root` fails on ISS-016 (PHASE-01's `held-modifiers-surround-the-body` reads the shipped root keymap; found at SL-011 close). Seat ruling: ISS-016 is this slice's own STD-001 breach, in scope; C3 fixes it first. For audit: variance rows (C-86 ×2, C-95, C-87, C-166); EX-3's "two places" is stale (one rebuild site). Carry: ISS-007 fixed in code, backlog status unchanged; `*press*` exported from `orrery.wm`; clicking headless tests bind `*rules*`; run full `just perturb` per phase.
- **C3 · ISS-016, PHASE-04, PHASE-05 · completed** (2026-12-06). ISS-016 code 5a96bc77, doctrine e91d5ff5 (test binds its own root keymap via `with-test-switcher`; keymap-root row red → green; ISS-016 and ISS-007 resolved). PHASE-04 code c668dad4, doctrine 5ea5605a; gate 4549 / 0 / 830 / perturb 14/14; VT-1..3 PASS. PHASE-05 code 8d83f3c6, doctrine 46a32bab; gate 4642 / 0 / 830 / perturb 14/14; layer check clean; VT-1..2 PASS, VT-3 keyword variance (reached via `drag-live-under`, one helper away; for audit). Red first: PHASE-04 suite failed to compile (unknown `:HISTORY`); PHASE-05 27 of 4579. Spawns: Sonnet ×4 (two sheets + ledger quotes; two contract-test sets; ledger variance rows ×7). One Sonnet test point miscomputed (moved to (450, 300)). pi ≈ $0.10; pi code had no defects. Review refactors: `rect-holds-point-p` → geometry, `drag-live-p` reuses `plan-current-p`, `plan-container-entry`, `opposite-side`. For audit: variance rows (C-51, C-52, C-55, C-88, C-132); this sketch's "273 rows" is stale. Carry to PHASE-06: literal plans (`plan-from-literal`, `is-plan`) lack area/history/content, so never `plan-current-p` — extend or evaluate; check the seat has a `pointer-position` before `hit-tile`; `drag` is already a fixture function name; `drag-updated` copies slots by hand.
- **C4 · PHASE-06 · completed, one escalation** (2026-12-06). Code 370221c1, doctrine 487aac8f; gate 4715 / 0 / 830 / perturb 14/14; VT-1, 2, 4 PASS. Red first 22 of 4670. Controls (in-image, each red for its own reason): start ignores `:ending` 3; `:ending` cleared after drain 7; no `settle-drags` 6; always-write step 1; `drag-step` without liveness 1; removal keeps slot 1. Opus review (user ruling): no code blocker; confirmed from river source op_delta precedes binding presses, locked manageFinish keeps held op_end, stop ends running ops; F2–F6, F9 fixed; F7, F8 accepted; **F1 escalated as RSK-012**: a release before the press's manage sequence finishes gets no `op_release`, leaving a stuck grab until liveness breaks. Fix candidate contradicts DEC-010 → the human's decision. Spawns: Sonnet ×1 (sheet + 61 quotes + 22 tests), Opus ×1 (review, user ruling). pi ≈ $0.09. For audit: variance rows C-17 (socket call no-op; refuse instead?), C-65, C-150, C-158; in-image controls. Carry to PHASE-07: `:swap` needs its own `start-drag` ecase branch (no edges; hit window is the condition); `drag-finish` gains liveness + drop before `end-drag`; `tree-equal-p` in src/model/tree.lisp.
- **C5 · PHASE-09 · completed** (2026-12-06/07). Code bb7ab50c, doctrine a9a3b79e; gate 4715 / 0 / 848 / perturb 14/14; gesture 18/18. `drag` still one flush (now via `release-drag-at`). F-6 mutations, each in a scratch copy with the loaded path confirmed and the diff read as the named candidate: previous-delta 8 of 19 red; second drag from first origin 2 of 19 (off by −130); body outlives hold 1 of 19. VT-1 keyword variance (`pointer-position` not named in the test; for audit). Spawns: Sonnet ×1 (sheet + quotes + test; passed first run). pi ≈ $0.01. User ruling (2026-12-06): decide RSK-012 after measurement. **RSK-012 measured** (host, 3 runs, scratch test not committed): press + release + frame in one client flush → `op_release` arrives (with `op_delta 0 0`); slot NIL; the next drag works. One flush does not reproduce the stuck grab; the WM-slow window (manage_finish after river handles the release) was not forced. Decision back to the human before C6. Carry to PHASE-07: generalise `resize-gesture` over button + awaited delta for EX-8; observer does not record the seat.
- **C6 · PHASE-07 · completed** (2026-12-07). Code c6ebf11b, doctrine 4c9d52d5; gate 4806 / 0 / 864 / perturb 14/14; VT-1..6, 8 PASS; VT-7 keyword variance (drop tests assert the swapped tree literally). No existing chrome test edited. Red first 31 of 4751; EX-8 headless only compiled before code (no red run; for audit). Sonnet's six mutations ran against a throwaway reference implementation (for audit); C6's own control on the real code (drop without `drag-live-in-p`) 2 red. Opus review (user ruling, `tree-swap-items` + drop): no blocker; S1 (`same-tiles-p` untested) and S2 (drop not tied to full liveness) fixed with tests; N1 applied; N2 (one walk instead of three replants) declined since DEC-124 names the replants. Spawns: Sonnet ×1 (sheet + 45 quotes + 31 tests; `drag-gesture` generalised), Opus ×1 (review). pi ≈ $0.17. For audit: variance rows C-98 (`drag-swap` socket no-op; refuse instead?), C-175, C-178, C-29, C-70. Carry to PHASE-08: root bindings Super+MouseLeft → `drag-swap` and Super+Shift+Tab → `swap-last` not yet added; drag commands exported from orrery.commands only.
- **C7 · PHASE-08 · completed; VH-1 pending** (2026-12-07). Code d9b013df, doctrine ac0e35ff; gate 4826 / 0 / 864 / style pass / perturb 15/15 (new `cursor-theme` row). Red first 14 of 4821. `reconcile-cursor-themes` placed in src/wm/bindings.lisp beside `reconcile-xkb-seats` (wm.lisp placement drew 2 style warnings; variance). Spawns: Sonnet ×1 (VA-2 PASS, 52 root bindings counted independently; variance rows C-77, C-78, C-79, C-93). pi ≈ $0.16. EX-7 reconcile list in notes § PHASE-08 run → For reconcile. Slice-wide verify-vt: all PASS except four keyword variances (PHASE-05 VT-3, PHASE-09 VT-1, PHASE-07 VT-7, PHASE-08 VT-2).

**Run halted before audit** (2026-12-07). All nine phases completed; none parked. One escalation (RSK-012), ruled by the user: accepted for this slice. Next: the human's PHASE-08 VH-1 (steps in notes § PHASE-08 run), then `/audit SL-012`.
