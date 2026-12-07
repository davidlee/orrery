# SL-016 orchestration sketch

The seat (`/super-orchestrator`) owns this file and updates it during the
run. It is a starting point, not a contract. Authority stays in `design.md`
(locked, run revision 64), `plan.toml` (9 phases, execution order
01 02 03 04 09 05 06 07 08) and `commitment-ledger.toml` (356 rows; one
plan-stage variance, C-335: criterion 4's integration test changes the area
by a live `set-style` of the padding, user 2026-12-07). Precedent:
SL-014's run (`.doctrine/slice/014/orchestration.md`, its notes
§ Implementation run and § Autonomy log). This sketch reuses its standing
facts and states what differs.

```
seat (super-orchestrator; human may be away)                       repo root, default line
  ├── preflight  quotient re-probe · baseline · keys free · other writers · slice started
  ├── C1  PHASE-01   pure foundations, no behaviour change             S tests, pi code, pi review, regression
  ├── C2  PHASE-02   floating state + membership readers               S sweep+tests, pi code, pi review, controls
  ├── C3  PHASE-03   rule plan: floating-tile, show-floating, liveness S tests, pi code, O review, controls
  ├── C4  PHASE-04, PHASE-09   zoom across layers; entry-position      S tests, pi code, pi review
  ├── C5  PHASE-05   the toggle + first integration tests              S tests, pi code, O review, controls
  ├── C6  PHASE-06   focus layers, tree-edit guards                    S tests, pi code, pi review, controls
  ├── C7  PHASE-07   raise-operations, hit test, drags                 S tests, pi code, pi review
  └── C8  PHASE-08   the shadow (get_decoration_below) + slice VA      S tests, pi code, O review
        each Cn = a fresh sub-orchestrator (agent type `sub-orchestrator`)
```

**Order: serial, execution order above.** PHASE-06 and PHASE-07 are
independent in the plan's graph, but both edit `src/packages.lisp`, share
the fasl cache and the gate, and 07 rewrites expectations in tests 06 may
touch. Their independence matters only for parking (below).

**Charter sizing.** SL-016 is heavier than SL-014: it adds WM-tier and
headless tests from PHASE-02 on, integration tests in 05, 07 and 08, and a
request orrery has never sent (08). Most phases get a charter of their own.
C4 pairs 04 and 09: both are mid-sized, neither needs the toggle, and both
use `make-test-wm :floating`. If C4's context runs high after 04, it hands
back and the seat charters 09 alone. Eight charters.

## Where this runs

The repo root, on the default line. No jj workspace, no worktree. The seat
never merges, rebases or promotes unless the user says so.

## Preflight (seat, human present)

0. **SL-015 on the line (blocks).** SL-015 is closed in
   `.worktrees/sl-015-attributes` (last commit "doctrine(SL-015): RV-070 F-5
   raised, fixed and verified; pass re-concluded", 42c4adc0 at sketch time),
   but is not an ancestor of `@` (user, 2026-12-07: "it's done actually ...
   but maybe only in its worktree / might need rebasing"). Its source diff
   overlaps SL-016's: `src/wm/wm.lisp` (the window struct PHASE-02 extends),
   `src/commands/queries.lisp` (the contexts query PHASE-02/EX-6 changes),
   `src/commands/commands.lisp`, `src/packages.lisp`, `orrery.asd`,
   `t/commands.lisp`. Ask the user to merge it onto `main` (or to authorise
   the seat to rebase this line onto it, as SL-014's preflight did), then
   check: `jj log -r '::@ & description(glob:"*SL-015*close*")'` hits and
   `src/model/attributes.lisp` exists. Then a **premise sweep** (Sonnet):
   re-grep every symbol in design § Code impact against the merged tree;
   report changed shapes (window struct slots, the contexts query's output,
   new exports or keys near `Super+v`). Adapt the plan within the envelope
   (new EX ids, never renumber; ledger variance rows citing SL-015); commit
   before C1. A premise the envelope cannot adapt → consult the user.
1. **Plan ready (blocks).** `doctrine slice phases SL-016` says up to date;
   `doctrine slice status 16 ready`, then `started` before C1.
2. **quotient forms.** Re-probe `read` and `write` (SL-014 notes
   § Implementation run is the template): `just test` in the write form
   equals the host count; `just lint` exits 127 in the jail (`nix build`
   first line), so workers lint with the Lisp half:
   `CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp`
   (run twice, ISS-008). Integration, style-independence and perturb are
   host-only. **New for SL-016:** probe that `river` and `foot` still run
   in the write form; integration stays host-only regardless.
3. **Baseline** on the host, in a fresh `nix develop` (memory: inherited
   direnv env can be stale; `flake.nix` has an uncommitted foreign edit):
   `nix develop -c just test`, `lint`, `integration`, `style-independence`,
   `perturb`. Record counts in notes § Implementation run. If `nix develop`
   differs from `direnv exec .`, record which the charters use.
4. **Keys free.** `Super+v` and `Super+Shift+v` unbound in the merged
   `*root-keymap*` (free at sketch time, 2026-12-07). Re-check at 05 and 06.
5. **Env and permissions**: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` and
   `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` both unset at sketch time (spawns
   run in the background; Sonnet/Opus spawns available). Log the permission
   mode.
6. **Other writers**: `jj st`. At sketch time: `flake.nix` (foreign,
   uncommitted) and one observation record. Never touch or commit them.
   SL-015 is settled by item 0. SL-017 (persistence) is in design and will
   later read the cell's state; not a writer now. Other worktrees
   (`backlog-wins`, `nanoid`, `render-proto`, `sl-013`) are not this run's;
   never touch them.
7. Write notes § Implementation run; commit it (doctrine paths only) before
   C1.

## Standing facts for every charter

- **jj, not git.** `jj commit <paths> -m …` with explicit paths only. Never
  `git stash` or `git checkout`. Code and `.doctrine/` in separate commits.
  `phases/` is gitignored state.
- **Host gate** after every phase, from the repo root, in the environment
  preflight chose: `just test`, `just lint` (0 warnings, layer check;
  POL-001), `just integration`, `just style-independence`, `just perturb`
  (POL-002; every phase: SL-012 found a STD-001 breach mid-run). Known
  noise: ISS-008 (lint on a cold cache: run twice), the `#:TEST-EXIT-RULE`
  warning after `just test`'s summary, and the occasional "Headless river
  did not start" in perturb (rerun once; a second failure is real).
- **pi's jail**: `just test` and the Lisp half of lint; no jj, nix,
  shellcheck, direnv; private `/tmp`; hand files over inside the repo. Never
  run a host gate and a jail compile at once (shared `~/.cache/common-lisp`).
- **Layering (ADR-003; PHASE-08/EX-6 checks it slice-wide).** Every new
  decision is pure in `src/model/`. `src/wm/` and `src/commands/` read
  state, call the decision and write the result. Nothing in `src/river/`,
  `src/foreign/` or `src/session/` changes. A decision found in `src/wm/` is
  a review rejection.
- **Name clashes.** The test package uses `orrery.wm` and `orrery.model`, so
  a test helper named like an exported model function redefines it.
  `padded-area` (t/properties.lisp) is deleted in 01; `entry-position`
  (t/chrome-headless.lisp) is renamed in 09 **before** the model function is
  exported. Before exporting any new symbol, grep `t/` for a same-named
  helper.
- **User values (STD-001/002/003).** No test reads a shipped default without
  binding it: `*root-keymap*`, `*rules*`, `*style*` (incl. the three new
  float values), `*resize-step*`. Keys are verified by reading (VA), never
  tested. Tests state behaviour. One helper per idea in `t/fixtures/`:
  `make-test-wm :floating`, `floating-form` and `evaluated-plan :floating`
  (02) are the shared float fixtures; later phases extend them, never fork
  them.
- **Write less code.** The design names reuse: `occurrence-zoom` /
  `show-zoom` (floats have the same shape), `item-entries` (01) for every
  placement, `leaf-insets` as the one inset source for `leaf-placement` and
  `leaf-outset`, `edit-marks`, `window-arrived`, `entry-position`. A
  parallel placement path is a review rejection.
- **Cite file and function, never a line number**, in sheets, briefs and
  notes.
- **Ledger.** At each `/phase-plan`, run the staleness check
  (lib:reference/commitment-ledger.md § Refresh) and copy the phase's
  governing quotes into the sheet. Sonnet does the bookkeeping; the
  sub-orchestrator decides what counts as a variance. Each realisation
  choice becomes a variance row with `phase = "PHASE-NN"`.
- **VT gate**: `doctrine slice verify-vt 16` at each phase end. FAIL or
  UNATTRIBUTABLE for a later phase is expected. Never add a keyword in a
  comment; a keyword reached one helper away is a variance for audit.
- **record-delta**: `doctrine slice record-delta 16` after `completed`. If
  the default range sweeps in a foreign commit, `--commit <sha> --force`.
- **Reviews.** RV-071 (design), RV-072 and RV-073 (plan) are concluded; do
  not reopen. RV-071 F-9 (style-with control) is PHASE-01/EX-6. New problems
  go to the Autonomy log or the backlog.
- **Existing tests that change** (design § Verification; PHASE-07/EX-5
  names a class of them) are rewritten, never deleted. Any other existing
  test needing an edit is drift: log it.
- **Inter-phase wrongness is expected** (plan.md, RV-073 F-6): from 03 until
  06/07, `plan-neighbour` and `hit-tile` treat floats as tiles. Do not fix
  early; nothing ships between phases.

## Per phase

Tier key: **pi** is quotient `implement` / `judgement`; **S** is Sonnet
(`capsule-worker` with a model override); **O** is Opus. Each Claude spawn
logs its reason.

| phase | phase-plan | tests | code | verify | review | main risk → mitigation |
|---|---|---|---|---|---|---|
| 01 pure foundations | S: sheet + quotes | S: t/geometry.lisp `scale-rect` / `rect-fraction` / `clamp-offset` (the four edges, capped margin, size never changed); t/plan.lisp `plan-tree` on an empty tree, `plan-current-p` floating comparison (eq child, equalp box); t/style.lisp float values incl. RV-071 F-9's `style-with` control | pi: geometry helpers, `padded-area` moved to model, plan slots, `plan-current-p` signature + every caller, `item-entries` out of `evaluate`, style values, `default-style`, perturb style | host gate incl. perturb (perturbed style sets the new values); verify-vt; VA-1 grep | pi `judgement`: `evaluate` is `item-entries` on the root, no second placement path | **The refactor must not move a pixel.** Before pi touches `evaluate`, Sonnet captures every existing plan fixture's entries as a regression table; it stays green unchanged. `plan-current-p`'s new arity breaks callers in `src/wm/` and drag code at once → grep callers, keep green. Control: `style-with` slot list without the three values → VT-3 goes red |
| 02 state + membership | S: sheet + quotes | S first: **reader sweep**, every caller of `tree-windows` / `cell-holds-p` / membership readers classified "means membership" vs "means the tree" against design § Membership's reader table; then tests: t/tree.lisp pure edits and the one-occurrence invariant, t/cell.lisp writers, t/context.lisp WM tier via `make-test-wm :floating` | pi: pure tree functions, cell `floating` slot + writers + header comment, window `floating-box`, `floating-input`, `cell-windows`, readers switched, `edit-marks` in `client-requests`, fixtures | host gate; verify-vt; VA-1 (fixtures extend existing ones) | pi `judgement`: only `edit-floating` and its listed users write the slot; `floating-box` is the only code naming the window slot | **A missed reader** makes a float invisible to focus or reap (blank context, orphan count). The sweep is the mitigation; the sub-orchestrator reads its table before code. Controls: `cell-windows` returns tree windows only → the "only window floats, context not blank" test goes red; `cell-remove-windows` rebuilds the tree unconditionally → the EQ test goes red; add-floating without a box → invariant 3 test goes red |
| 03 rule plan | S: sheet + quotes | S: § The plan's tests **verbatim**, incl. the worked example `(489 301 942 508)`, maximised equivalence and its negative-padding exception, the four-edge clamp after insets, stacking order (stable, never-focused first), `unsendable-float`; t/cell.lisp fallbacks; t/drag-session.lisp liveness (box change, mark-clearing request veto, flag-only request passes) | pi: `leaf-insets`, `floating-tile`, `show-floating`, `unsendable-float`, `evaluate-cell` merge, drag liveness callers | host gate; verify-vt | **O review** (reason: the slice's correctness core: clamp order, the stored box never rewritten, and the drag-liveness veto that shares a manage sequence) | Arithmetic: the worked example was computed by hand; if it disagrees after a correct implementation, one Opus diagnosis (code or design?). Design wrong → **interrupt**: park 03 (everything after depends on it), push, halt. Controls: clamp before rounding / before insets → worked example red; `show-floating` sorted unstably → never-focused-order test red; drag liveness ignores floating input → box-change test red |
| 04 zoom | S: sheet + quotes | S: t/zoom.lisp pure (active occurrence across layers, maximised float in an empty-tree plan, fullscreen float hides the rest, focused float over a maximised tile, no-room exits) and headless (toggle-fullscreen informs client; client request clears marks in both layers across contexts) | pi: `active-occurrence`, `show-zoom` / `zoom-placement` changes, `toggle-zoom` via `edit-marks` | host gate; verify-vt | pi `judgement` | SL-013's zoom tests must stay green unchanged; any edit is drift. The five-step test waits for 05 (EX-8); do not stub it |
| 09 entry position | S: sheet + quotes | S: t/focus-history.lisp `recent-tile`; t/context.lisp entry-position (anchor, hint on anchor, lapse, float focused with no tile ever focused → last, adoption), context moves carrying layer and marks, attach of a window floating elsewhere | pi: **rename the t/chrome-headless.lisp helper first**, then `recent-tile`, `entry-position`, `window-arrived`, `move-to-context` per the table | host gate; verify-vt | pi `judgement`: one arrival tail, one position rule | The helper clash silently redefines the model function if the export lands first → rename is task 1, verified by `rg` before the export. Destination signalling must leave the window in the source → its test runs red first |
| 05 toggle | S: sheet + quotes; re-check `Super+v` free | S: t/plan.lisp `lifted-box` round trip (right/bottom edges, nil cases), `leaf-outset` odd/even gaps; t/commands.lisp toggle behaviours with real window structs; t/zoom.lisp five-step path and unsendable-float recovery; integration t/context-headless.lisp (criterion 1; criterion 4 via live `set-style` padding; left-edge overhang), t/zoom-headless.lisp (fullscreen and back) | pi: `lifted-box`, `leaf-outset` over `leaf-insets`, `toggle-floating`, `toggle-floating-in-context`, `Super+v`, README | full host gate incl. integration; verify-vt; VA-1 by **S** (key ↔ README ↔ design) | **O review** (reason: the toggle joins state, plan, zoom and entry-position; the five-step path and selection clearing are where earlier phases' contracts meet) | Integration tests are host-only: Sonnet writes them, the sub-orchestrator runs them. A padding change must re-place the float without rewriting its box: assert the stored fractions are unchanged as well as the rect. Controls: toggle without clearing the hint → hint test red; `leaf-outset` with its own inset arithmetic → odd-gap test red |
| 06 focus layers | S: sheet + quotes; re-check `Super+Shift+v` free | S: t/neighbour.lisp layer rule; t/commands.lisp headless focus tests, **one test per guarded helper** (five), swap-last with a float as either window, switcher preview cases, closing the focused float, adoption during a preview, focus-other-layer while the plan is empty | pi: `plan-layer`, `plan-neighbour`, `focus-in-layer-order`, `focus-other-layer`, `float-focused-p` in the five helpers, `Super+Shift+v`, README | host gate incl. perturb; verify-vt; VA-1 by **S** | pi `judgement`: the guard lives in the five helpers, not in each command | A tree-edit command that bypasses the five helpers escapes the guard → Sonnet lists every tree-edit command and its helper; each command not covered is a finding. Controls: drop the guard from one helper → its test red; `focus-other-layer` reads the plan → the unsendable-float test red |
| 07 stacking + pointer | S: sheet + quotes | S: t/chrome.lisp `raise-operations` (tile focused, float focused, hidden, outlines, no-float regression); t/drag.lisp hit test; t/drag-session.lisp; t/chrome-applier.lisp WM tier; integration t/pointer-headless.lisp click over a float | pi: `raise-operations`, `raise-chrome` replacing `raise-screen-chrome`, render sends the list, `hit-tile` floats first, `start-drag` / `drag-target` | full host gate incl. integration; verify-vt | pi `judgement` + sub-orch read of every moved expectation | **EX-5 moves existing expectations.** Each moved assertion is listed in phase notes with before/after, so audit can see none was weakened. The no-float regression row must equal today's order exactly. Overlapping-tile tie-break (focused, then earlier) must survive: its existing test stays unchanged |
| 08 shadow + slice VA | S: sheet + quotes | S: t/chrome.lisp strips; t/chrome-applier.lisp WM tier (create below, empty input region, destroy on tile and close, recorder records `get_decoration_below`); integration t/chrome-headless.lisp (request recorded, non-null buffer committed, no protocol error) and t/pointer-headless.lisp (shadow-only pixel focuses tile beneath) | pi: `shadow-key`, `shadow-strip-rects`, `shadow-strips`, `desired-chrome`, `:window-below` role in src/wm/chrome.lisp, `window-chrome-p` | full host gate in a **fresh** `nix develop` (EX-5); verify-vt all phases; VA-1 slice diff by **S** | **O review** (reason: first use of `get_decoration_below`; a wrong request order — input region after first commit — is a protocol error that kills the session) | Shadow is the design's named cut. If 08 fails after two attempts: park, push, halt — the slice can go to audit with 08 open as a user decision. VA-1 (ADR-003 layering across the slice diff) is read by Sonnet against `jj diff -r <first>::@`, not just 08 |

## Charter notes for the seat

- **Phase sheets.** `/phase-plan` just before each phase, then `/execute`:
  flip `in_progress`, TDD red/green/**refactor**, green, then `completed`.
  The sub-orchestrator reads each Sonnet test before trusting its red.
- **Negative controls** (rows above) run in the loaded image or a scratch
  copy whose loaded path is proven (`asdf:system-source-directory`), each
  going red for its own reason. Record the failing count in phase notes. A
  test that can pass only by weakening a control is an interrupt.
- **Consult points**, firing only when they occur: the worked example or a
  clamp row disagreeing after a correct implementation (03); a membership
  reader the design's table does not classify (02); an existing SL-013 zoom
  test needing an edit (04); a key already bound (05, 06); a protocol error
  from the shadow (08); any phase failing twice.
- **Parking.** Everything depends on 01–03. 04 parked → 09 still runs
  (serial only), 05 does not. 09 parked → 05 does not run; 07's EX-1..EX-6
  could (07 EN-1), but a split phase is more confusion than it saves: halt.
  06 parked → 07 runs. 07 parked → halt (08 needs it). 08 parked → halt;
  hand to audit with 08 open.
- **Deferred, not run work.** Reconcile amends ADR-004 § 4 and § 7, ADR-005,
  CPT-001, REQ-038, SPEC-002, DEC-025 and the DEC wording in design § Code
  impact; DEC-180..187's refined forms; C-335's variance. Slice B
  (interaction: pointer move/resize, dialogs float) is IMP-091; IMP-092/093/094
  stay in the backlog.
- **Halt before audit.** Next step after C8: `/audit SL-016`. No VH
  criterion; a live try of `Super+v` is the human's option, not a gate.

## Open, for the seat to settle at preflight

1. SL-015 merged onto the line, and the premise sweep's plan adaptations
   committed (item 0).
2. Charters: eight, as sketched (sketch accepted by the user, 2026-12-07:
   "agreed").
   The seat may split C4 if 04's hand-back reports high context.
3. Opus reviews 03, 05 and 08 (user, 2026-12-07), plus one Opus diagnosis if
   03's worked example disagrees. Everything else: pi `judgement` or the
   sub-orchestrator's read.
4. PHASE-08 failing after two attempts: park and halt (user, 2026-12-07);
   the morning report asks whether to cut the shadow to a follow-up or
   retry.

## Run progress

(the seat appends one entry per charter)
- **Preflight item 0, merge half (sketching session, 2026-12-07; user: "you
  can merge / rebase SL-015").** Merge commit a0fc85d5 = `main` (4e34682e) +
  SL-015 head (42c4adc0); the SL-016 orchestration commits rebased onto it.
  `main`/`stable` bookmarks not moved. Three conflicts resolved, all
  additive: `commands.lisp` (both sides' commands kept), `packages.lisp`
  (both export lists), `queries.lisp` (main's `define-window-query` macro
  from IMP-057 gains SL-015's `(attributes :attributes)` field, so
  `orphans` also serves attributes; `window-item` carries `:attributes`;
  `windows` docstring takes SL-015's wording). Gate on the merged tree,
  fresh `nix develop`: test 5976/0, lint 0 warnings (second run),
  integration 903/0. Still to do at preflight: the premise sweep (item 0)
  and items 1–7.
- **Preflight items 0 (rest) and 1–7 (seat, 2026-12-07).** Premise sweep
  (Sonnet): no premise broken; one ledger variance (C-267, contexts query in
  `context-item`). quotient re-probed, no form change: jail `just test`
  5976 / 0, and `just lint` now runs in the jail (shellcheck present).
  Host baseline in a fresh `nix develop`: test 5976 / 0, lint 0 (twice),
  integration 903 / 0, style-independence pass, perturb all rows pass.
  Super+v and Super+Shift+v free. Slice ready → started. Details: notes
  § Implementation run.
- **C1 PHASE-01 (2026-12-07): completed.** Code c5e7f33c, doctrine
  91f159fa. Gate: test 6139 / 0, lint 0, integration 903 / 0, style pass,
  perturb pass; VT-1..3 pass. No pixel moved: 16-row committed regression
  table plus a 192-case scratch differential, byte-identical. F-9 control:
  10 failures. Sonnet wrote tests (contract transcription); no Opus. pi
  ~$0.16. Deferred IMP-097 (float style readers not on the `orrery` facade).
  Lesson for briefs: pi `implement` ran out its 900 s clock starting the
  host-only `style-independence`; every pi brief says "never run integration,
  style-independence or perturb".
- **C2 PHASE-02 (2026-12-07): completed.** Code 8f232aeb, doctrine
  de7ded4f (record-delta `--force`: IDE-020's ce0a695e in range). Gate: test
  6273 / 0, lint 0, integration 903 / 0, style pass, perturb 19 / 19;
  PHASE-01..02 VT pass. Reader sweep done by the sub-orchestrator (30 sites,
  all classified; no consult). Controls: 17 / 1 / 2 failures. Sonnet wrote
  tests; no Opus; pi ~$0.10. Plan adaptation: `evaluated-plan :floating`
  moved to new PHASE-03/EX-8. Deferred to PHASE-09: `move-to-context` of a
  window floating in the source signals (unreachable before the toggle).
- **C3 PHASE-03 (2026-12-07): completed.** Code 08248525, doctrine
  d7be1740 (record-delta `--force`: IDE-020's ccda351b, 10a3a8aa in range).
  Gate: test 6355 / 0, lint 0, integration 903 / 0, style pass, perturb
  19 / 19; PHASE-01..03 VT pass. Worked example `(489 301 942 508)` matched
  first time; no Opus diagnosis. Controls all red (clamp-before-rounding 6,
  before-insets 17, unstable sort 2, liveness without floating 11, trusting
  the plan's input 2); control targets corrected and logged (the worked
  example's clamp offset is (0 0), so clamp rows carry clamp order). Opus
  review (user ruling): no blocker; F1–F5 fixed, F6 accepted. Sonnet tests;
  pi ~$0.05. For C4: `*corner-float*` in t/drag-session.lisp is a
  never-focused fullscreen float — re-check its four drag tests if 04's
  active occurrence can select it.
- **C4 PHASE-04 + PHASE-09 (2026-12-07): both completed.** PHASE-04 code
  0ab13645, doctrine bfb6f389; PHASE-09 code 37a6fd41, doctrine 6d955a7e
  (record-delta `--force`: SL-017's ee3ae054, doctrine only, in range).
  Gate after 09: test 6461 / 0, lint 0, integration 903 / 0, style pass,
  perturb 19 / 19; PHASE-01..04, 09 VT pass. SL-013 zoom tests untouched;
  `*corner-float*` drag tests pass unchanged. Controls red (04: 13 / 2 / 5;
  09: 2 / 5 / 10). Test helper `entry-position` renamed `entry-index` before
  the export. C2's deferral settled: a context move carries the float's
  layer and marks. Sonnet tests ×2; no Opus; pi ~$0.21. The charter ran past
  the 130 k soft cap (~175 k at hand-back) to finish 09: noted; later
  charters stay single-phase.
- **C5 PHASE-05 (2026-12-07): completed.** Code 35423d37, doctrine
  ed98d114 (+ CHR-022). Gate: test 6561 / 0, lint 0, integration 936 / 0
  (+33), style pass, perturb 19 / 19; PHASE-01..05, 09 VT pass. Controls red
  (hint 1, outset arithmetic 1, refused-toggle clears hint 3). Opus review
  (user ruling): no blocker; F1, F2, F6 fixed; F8 → CHR-022 (fixture
  duplication); F3 → reconcile (an unsendable float empties `fresh-plan`, so
  no tile in that cell can float: design-consistent). VA-1 pass. One new
  integration test's expectation corrected (ending fullscreen stores
  `:fullscreen :off`; it now asserts the layer). Sonnet tests + VA-1; pi
  ~$0.06; ~95 k context.
- **C6 PHASE-06 (2026-12-07): completed.** Code 668bec29, doctrine
  a4b5e4fb. Gate: test 6691 / 0, lint 0, integration 936 / 0, style pass,
  perturb 19 / 19; PHASE-01..06, 09 VT pass. Tree-edit command table: every
  command in design § Tree-edit commands on a float goes through one of the
  five helpers. Review F-1 (major): three guard tests could not fail (the
  model edits are already no-ops on a float) → two helper-contract tests
  added. Controls red (split guard 1, plan-reading 2, layer rule 2, helper
  guards 2). VA-1 pass; `Super+Shift+v` was free. Sonnet tests (one wrong
  row corrected) + VA-1; no Opus; pi ~$0.18 (implement hit its request
  ceiling wandering into jj/.doctrine). For the morning report: a new memory
  (c48a96fc) says multi-modifier chords are hard on the user's keyboard;
  DEC-181 names `Super+Shift+v`, so it was followed.
- **C7 PHASE-07 (2026-12-07): completed.** Code 6d74fbcb, doctrine
  4368ba1f. Gate: test 6749 / 0, lint 0, integration 945 / 0 (+9), style
  pass, perturb 19 / 19; PHASE-01..07, 09 VT pass. EX-5: 9 moved
  assertions, none weakened (before/after in notes), plus 13 arity-only
  edits (`render-operations` dropped its unused FOCUSED). No-float
  regression row equals today's order; hit-tile tie-break tests
  byte-identical. Review (pi): no blocker; F-4..F-9 fixed (F-5 a VT-4
  variance: the "adopted" test sends the raise list without `render`).
  Control: floats without `:top` → integration 943 / 2. Sonnet tests; no
  Opus; pi ~$0.11. For C8: give the shadow its own chrome key kind so
  `raise-operations` leaves it out; `hit-tile` uses planned rects only.
- **C8 PHASE-08 (2026-12-07): completed.** Code 9d8fe507, doctrine
  91d98e70. Gate in a fresh `nix develop`, run in a temporary jj workspace
  at 9d8fe507 (since removed) because another writer's uncommitted edits in
  src/commands/commands.lisp, src/packages.lisp (`#:pick-command`),
  t/seat.lisp and t/layers.lisp failed perturb in the shared tree: test
  6789 / 0, lint 0, integration 967 / 0 (+22), style pass, perturb 19 / 19.
  The PHASE-08 commit excludes that writer's packages.lisp hunk (checked: no
  `pick-command` in 9d8fe507); their edits remain uncommitted, untouched.
  No protocol error. Opus review (user ruling): request order and the empty
  input region before first commit confirmed against the XML; F-1..F-5
  fixed. Controls red (4 / 3 / 3 / 2 + integration 965 / 2). Slice-wide
  VA-1 (Sonnet): nothing in src/river, src/foreign, src/session; no impure
  model function; one design-placed decision in src/wm (`start-drag` drops
  the drag site for a float) and three borderline design-placed routings —
  all logged for audit. verify-vt: every VT of PHASE-01..09 passes.
- **Run halted before audit (seat, 2026-12-07).** 9 / 9 phases completed;
  slice `started` (status shows "divergent: phases complete", expected until
  /audit). Next: `/audit SL-016`.
