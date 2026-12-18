# Notes SL-041: Directional focus over inactive tabs and minimised windows, restoring on release

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Review passes (design run rev 53)

Passes so far: a hostile read of sec-1..3 before the run reached review (not on
RV-248; its five findings were applied in draft), and RV-248 F-1..F-3 over
sec-1, 4, 7, answered fix-now at rev 52-53 and awaiting the raiser's verify.

A further pass would probe:

- sec-4's Unresolved step (added for F-1/F-3): every exit path from it
  (release, Escape, click, context switch, display change, a reach key), and
  that `end-gesture`, `leave-mode` and the departure rules behave with a step
  that has no candidate; that no reader assumes a pending gesture has one.
- sec-5's `plan-inputs` change: the forest as a sixth value and a positional
  argument of `evaluate-cell` / `replan`; every caller of both, and whether
  `:preview nil` leaves any reader of the previewed history (zoom, float
  stacking) inconsistent with the plan a step measures on.
- sec-2/3 against code: `bar-item-rects` vs `bar-press-regions` coordinates,
  and `step-towards` extraction leaving `plan-neighbour`'s tests unchanged.
- the cost F-2 states (`owned-windows` per `seat-history` read while a
  container stop is pending): whether any per-frame path reads it repeatedly.

None of these touches a settled decision; each is a correctness read of the
draft against the code, which a fresh-context reviewer does better than the
author.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · reviewing (design run rev 49)

### Produced
- IMP-183 — origin backlog item; rulings on strip geometry, in-strip stepping, deferred restore
- SL-041 scoped; research at `research/research.md` (gitignored; curated, load-bearing rows ✓)
- DEC-356 — inactive tab previews active by history raise; cancel restores
- DEC-357 — minimised candidate previews shown restored; commit restores
- DEC-358 — Super+Tab switcher offers minimised windows (scope widening)
- DEC-359 — pool: per-tab rects, minimised container as one strip, one stop for a minimised window in an inactive tab
- DEC-360 — next step measured from the candidate's pool rect
- DEC-361 — one candidate reader over pending-switch / pending-step; switch-only sites generalise (amended by DEC-363, DEC-364)
- DEC-362 — reach-<direction>, *reach-keymap*, Super+Alt+arrow shipped
- DEC-363 — mid-gesture changes
- DEC-364 — a pending step holds its subject (window, or container by id) and cell
- DEC-366 — a step measures on the plan evaluated without the preview (fresh read, inq-11)
- DEC-367 — reach pool: every tab one stop by its tab rect; the active tab's replaces its frame (fresh read, inq-12)
- DEC-370 — every reach step measures from its subject's pool entry; focused window when nothing pending (critical read, inq-13)
- design.md sec-1..8 drafted and materialised (rev 45); 12 design-target selectors
- ISS-055 — Super+arrow and a press resolve a folded strip to different windows (found in sec-2 review)
- commits 1f555856..a5341e27 (doctrine only; no code)

### Learned
- mem.fact.focus.switcher-preview-is-history-raise — preview is a history raise; tabs have no rect of their own
- design apply refuses declaring and disposing a new inq- in one submission ("unknown node"); split them

### Open
- review stage: no section reviewed yet; first hostile review of sec-1..3 (pre-run, other session) applied — findings 1-5 adopted; two-step reach out of a container tab collapsed at user's ruling
- DEC-385 (user): `seat-switch` and `drop-from-switch` kept switch-only; amend DEC-361 at reconcile
- sec-4 assumption: containers inside floats carry ids (stamp-ids covers cell tree only, cell.lisp:85,127); check in first phase
- DEC-370 held fallback: tab rect along the strip's axis, frame across it — build only if leaving a tab feels odd
- correction given to user: a reach step costs one fresh-plan, same as Super+arrow (not an extra evaluation)
- inq-1's note still says DEC-356..363 (cosmetic)
- reconcile targets: sec-8 table (DEC-011/030/346/263/284/360/361/367, SPEC-006, REQ-067, DEC-250 status, IMP-166, ISS-055)

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-18, PHASE-01 to PHASE-06 (charters A to E plus the checkpoint, per
`orchestration.md`). jj workspace `sl-041` at `.worktrees/sl-041`, from `9ea86238`. Every path, command and doctrine verb
below runs from the workspace root.

- **User rulings** (2026-12-18): run in the jj workspace; never move `main`/`stable`; never promote; never touch
  `~/.config/orrery` or the user's live orrery. No Codex unless the user opts in. Commit by explicit path (jj), source and
  `.doctrine` separately. Halt before `/audit` with the morning report. PHASE-06/VH-1 is the user's.
- **Workspace**: `.envrc` is untracked, so it was copied from the default checkout; `CL_SOURCE_REGISTRY` names the
  workspace (the `justfile` also exports it from its own directory). `.doctrine/state/` is per checkout: sheets
  materialised here, `boot.md` generated here (`doctrine boot -p .`).
- **Host gate** (authoritative): `nix develop -c just gate` from the workspace. Baseline at `9ea86238`: 23006 checks,
  0 failed, lint 0 warnings. `nix develop -c just integration`: 190 tests, 1249 checks, 0 failed, 11.3 s.
  `.doctrine/state/slice/041/gate.sh LOG [RECIPE]` runs either and prints the counts.
- **pi forms** (probed, cwd = workspace): `read` is read-only and sees the workspace. `implement` writes it; `just test`
  gives the host's count (23006, 0 failed), so no sandbox-only test failures. The first `just lint` of a run fails on a
  cold cache (4 style warnings, exit 1); the second gives 0 warnings. Only a repeat counts. Both forms have sbcl, just,
  rg, jj, doctrine, river, foot, jq, socat, shellcheck, cmp, python3, timeout; neither has nix or grim.
- **Form rebuild** (user-approved, 2026-12-18): the forms built 2026-12-09 named an older river without
  `river-axis-bindings-v1`, so `just test` failed to load in the sandbox. Rebuilt from `~/flakes/dev-envs` with this
  project as input; `.quotient/forms/{read,write}` in the default checkout now link `x0s67fkz…-quotient-read` and
  `f427n11d…-quotient-write`; approvals recorded. A later river change needs the same rebuild.
- **Policy caps**: 60 requests, 280k context, 900 s, $1 a run.
- **Scripts**, in `.doctrine/state/slice/041/`: `gate.sh`, `waitrun.sh`, `controls.py` (copy tree from the workspace),
  `rv.py` (target SL-041), `commit.sh` (jj commit with this session's trailer; refuses to run without paths).
- **Env**: background tasks enabled (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset): spawns run in the background and
  wake the parent. `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset. Session in auto mode.
- **Other writers**: none in this workspace. The default checkout holds other sessions' doctrine edits (IDEA-033,
  ISS-056, SL-026, SL-039, SL-040, memories); this run never touches them.
- **Operator inputs**: none needed.
- **record-delta from the workspace** writes `boundaries.toml` into the default checkout's gitignored
  `.doctrine/state/slice/041/` (runtime state, nothing tracked). Accepted by the seat after charter A; observation recorded.
- **Rebase before charter C** (seat): `main`/`stable` had moved to `2da9209e` (other slices' doctrine, and a `flake.nix`
  wlroots patch for ISS-032; no `src` or `t`). Line rebased onto it, no conflict, no bookmark moved. Host gate after:
  23114 checks, 0 failed, lint 0; integration 1249, 0 failed. The unit count varies by a check or two between runs
  (a property draws its cases): 23114, 23116, 23115 on the same tree. Compare failures, not the count.
- **Host river is now `cq1j16…`** (wlroots patch); the pi forms still bake `9dnx5…`. Same protocol XML, so pi's
  `just test` loads; the host gate stays authoritative.

## Review passes (implementation run)

### PHASE-01 (charter A, 2026-12-18)

Commit `094a0b9f`. Gate 23029 checks, 0 failed, lint 0; integration 190 tests, 1249 checks, 0 failed. RV-253: three
minor findings, two tolerated, one aligned. VA-1: `jj diff --git t/` of the phase has no removed or edited line;
`bar-focus` keeps its signature and callers.

| pass | who | cost | outcome |
|---|---|---|---|
| `focus-stop`, stubs, exports | sub-orchestrator | | red scaffolding |
| red | pi `implement` | $0.11 | 7 tests (6 red for their own reason, the strip characterisation green); every value checked by hand, none wrong |
| green | pi `implement` | $0.05 | right first time; kept `folded-container-rects`' shape (tests outside the phase call it) behind `folded-container-bars` |
| oracle and review | pi `judgement` | $0.06 | no behaviour change found; gaps: `focus-stop-strip` untested (PHASE-02 reads it), structural clauses only by reading |

Controls, each in a copy of the tree, all 6 caught:

| broken | caught by |
|---|---|
| ties to the later stop | `a-step-ties-go-to-the-earlier-stop`, `plan-neighbour-tie-goes-to-the-earlier-entry` |
| `folded` always NIL | `a-strip-stop-answers-its-container-as-folded`, `plan-neighbour-answers-the-folded-container-its-strip-stands-for` and two more |
| `bar-item-rects` in local coordinates | 22 press and drag tests (`a-title-takes-a-press-on-the-window-it-captions`, ...); not the VT-2 property, which compares the two readers to each other |
| caption filter dropped | `a-bars-item-rects-give-its-press-regions`, `a-tab-of-an-empty-container-takes-no-press` |
| `subject-window` ignores OWNED | `a-containers-window-is-its-most-recent-owned-open-one`, `a-press-on-a-strip-whose-windows-are-all-covered-focuses-the-pin` and two more |
| `subject-window` ignores HISTORY | the same two pure tests, `a-press-on-a-minimised-containers-bar-opens-it-and-focuses-its-most-recent-open-window` and two more |

### PHASE-02 (charter A, 2026-12-18)

Commit `b0e092a6`. Gate 23090 checks, 0 failed, lint 0; integration 190 tests, 1249 checks, 0 failed. RV-254: seven
findings, two fixed (tests added, proven by controls 08 and 09), three tolerated, two aligned. `jj diff t/` adds only.

| pass | who | cost | outcome |
|---|---|---|---|
| stubs, exports, design text extracted to the briefs | sub-orchestrator | | `p02-design.md` carries sections 2 and 3 verbatim |
| red | pi `implement` | $0.13 | 13 tests, all red for their own reason; frames printed and checked by hand (T10: q 895133 < tab 2 968256, squared doubled distances) |
| green | pi `implement` | $0.03 | right first time |
| refactor | sub-orchestrator | | one loop computes each stop's window and the owned filter; `layer-stops` shared by `plan-neighbour` and `reach-step` |
| oracle and review | pi `judgement` | $0.09 | the placement origin untested; a strip window by the plan's history would pass |
| repair | sub-orchestrator | | two tests: `a-reach-step-from-a-window-with-no-stop-measures-from-its-placement`, `a-strips-window-follows-the-seats-history-not-the-plans` |

Controls, each in a copy of the tree; 8 of 9 caught, the ninth an equivalent mutant:

| broken | caught by |
|---|---|
| the active tab's pane kept | `the-reach-pool-of-a-tab-bar-and-a-minimised-bar`, `a-minimised-window-in-an-inactive-tab-is-one-stop`, `a-tab-whose-window-another-cell-holds-is-no-stop` |
| strip-first off | `a-reach-step-prefers-the-next-tab-to-a-nearer-frame`, `the-first-reach-step-from-a-focused-tab-walks-its-strip` |
| strip-first across the axis | not caught: equivalent. A bar's tabs share a row, so a step across finds no strip stop and falls through to the whole pool |
| own-container tab offered (no exclusion by window) | `up-from-a-container-tabs-window-reaches-an-outer-tab` |
| owned filter off | `a-tab-whose-window-another-cell-holds-is-no-stop` |
| layer filter off (`layer-stops`) | `a-tile-does-not-reach-a-minimised-floats-strip`, two `plan-neighbour` layer tests |
| suppressed filter on | seven reach tests |
| placement origin removed | `a-reach-step-from-a-window-with-no-stop-measures-from-its-placement` |
| strip window by the plan's history | `a-strips-window-follows-the-seats-history-not-the-plans` and the placement test |

For later phases: `reach-pool` answers bar stops in `placed-bars` order (tabs, container strips), then window frames
but shared tab panes. `reach-step` takes the subject's first stop as origin. Test helpers `reach-pool-form` and
`reach-in` are in `t/neighbour.lisp`.

### PHASE-03 (charter B, 2026-12-18)

Commits `51d98d7b` (refactor: the forest as a sixth value and positional argument) and `1a231578` (feat:
`unsuppressing`, `opening-lineage`, PREVIEW). Gate 23115 checks, 0 failed, lint 0; integration 190 tests, 1249 checks,
0 failed. RV-255: eight findings, four fixed (tests, proven by controls 05 and 06, and one refactor), two tolerated,
one aligned, one follow-up (PHASE-04/VT-1). VA-1: every caller of `plan-inputs`, `evaluate-cell`, `replan`,
`fresh-plan` read (sheet lists them); only `evaluate-cell` reads a forest to evaluate; `cell-plan-current-p` now
compares against the plan-inputs forest; `drag-live-in-p` still reads the cell's (RV-255 F-5, tolerated).
`rg ':preview\b' src t` is empty (`:previewing`, a seat name in `t/tier-visibility.lisp`, predates the slice).

| pass | who | cost | outcome |
|---|---|---|---|
| red for the sixth value, refactor, call sites | sub-orchestrator | | `plan-inputs-answer-the-cells-own-forest` red (3 checks); 24 test call sites pass `(cell-forest cell)`; one older test hit `plan-current-p` by `multiple-value-call` (RV-255 F-7) |
| stubs, exports | sub-orchestrator | | `unsuppressing` identity, PREVIEW ignored |
| red | pi `implement` | $0.05 | 5 tests, 4 red for their own reason, the EQ one green against the identity stub; values checked by hand |
| green | sub-orchestrator | | shorter than a brief; green first run |
| oracle and review | pi `judgement` | $0.10 | 4 gaps and a duplicated focus-history filter that dropped `seat-focus-history`'s guard |
| repair | sub-orchestrator | | `seat-focus-history` takes HISTORY and FOREST; two tests and two assertions |

Controls, each in a copy of the tree; 5 of 6 caught, the third an equivalent mutant until PHASE-04:

| broken | caught by |
|---|---|
| `unsuppressing` skips ancestors | `unsuppressing-clears-the-subject-and-its-ancestors`, `unsuppressing-clears-what-restore-item-clears` |
| `restore-item` with its own walk (inside out) | `unsuppressing-clears-what-restore-item-clears`, `restoring-an-item-opens-its-containers-and-leaves-its-siblings`, the float restore test and three command tests |
| PREVIEW ignored for the forest | not caught: equivalent. `pending-candidate` resolves through `focusable-cell`, so no candidate is suppressed; PHASE-04/VT-1 proves it |
| stored history not used under PREVIEW nil | `a-preview-free-plan-shows-no-candidate` |
| `evaluate-cell` reads the cell, not FOREST (repair) | `evaluate-cell-evaluates-the-forest-it-is-given` |
| focus history keeps suppressed windows (repair) | `plan-inputs-answer-the-cells-own-forest`, `no-suppressed-window-is-ever-chosen`, `a-minimised-fullscreen-window-shows-no-zoom` |

For PHASE-04: `previewed-forest` (src/wm/wm.lisp) takes the window of `pending-candidate`; widen it to the pending
subject there. `drag-live-in-p` reads the cell's own forest (RV-255 F-5).

### PHASE-04 (charter C, 2026-12-18)

Commit `34032440`. Gate 23195 checks, 0 failed, lint 0; integration 190 tests, 1249 checks, 0 failed. RV-256: eight
findings, six fixed (four tests, a helper, the oracle's subject), one tolerated (`tier-chromes-of` fixture reads
`keyboard-focus`), one follow-up (the `pending-subject` seam in `previewed-forest` is equivalent until PHASE-05's
container step). VA-1: among existing tests, `jj diff t/` changes only the five of design section 6 (three renamed:
`the-switcher-offers-a-minimised-window`, `a-minimised-candidate-stays-the-candidate`,
`minimising-leaves-a-pending-switchs-entries`; `minimising-leaves-a-switch-the-window-another-cell-shows-open`
unchanged), the oracle (`gen-seated-state`, `reference-suppressed-p`, `no-suppressed-window-is-ever-chosen`) and the
shaded-float fixture (one `step-switch`); `commit-switch` is gone from `src` and `t`. `take-focus` still refuses a
suppressed window (DEC-328; `a-suppressed-window-takes-no-focus` unchanged and green). `drag-live-in-p` left reading the
cell's own tree and floats (RV-255 F-5): design names drag.lisp among the callers that do not change; a switch that
raises a new candidate mid-drag ends a resize or swap drag either way (the history differs), and a move or grow's
shade check wants the stored marks.

| pass | who | cost | outcome |
|---|---|---|---|
| stubs, exports | sub-orchestrator | | `shown-focus` (= `keyboard-focus`), `pending-subject`, `commit-switch` renamed `commit-pending` |
| red | pi `implement` | $0.16 | 14 tests and rewrites; 10 red for their own reason, 4 green by design (stub, unresolved commit, a kept test, `focus-last` before offers widen); two expectations wrong (an active window read off the stored tree; the second seat's keyboard order after minimising p), fixed at green |
| oracle rewrite | Sonnet `capsule-worker` | | reason: reader-by-reader transcription into a 4200-line file. `choice-defect-p`, `plan-forest-suppressed-p`, `each-reader-is-held-to-its-own-rule`; the generator starts the switch after the marks. Red on the coverage count only, as briefed |
| green, refactor | sub-orchestrator | | shorter than a brief; `suppressed-in-p` shared by `focusable-cell` and `occurrence-suppressed-p` |
| oracle and review | pi `judgement` | $0.10 | 3 untested sites (`reveal-float`, render's raise, `send-focus`), coverage predicate, a duplicate, a fixture |
| repair | pi `implement` | $0.07 | four tests, the predicate, `start-switching`; right first time |

Controls, each in a copy of the tree, on the final source; 10 of 11 caught, the fifth an equivalent mutant:

| broken | caught by |
|---|---|
| `pending-candidate` via `focusable-cell` | twelve tests, the property and `each-reader-is-held-to-its-own-rule` |
| `active-cell` follows a suppressed candidate | `a-pinned-suppressed-candidate-leaves-the-keyboard-until-release`, `the-keyboard-returns-to-the-committed-focus-for-a-suppressed-candidate` |
| chrome reads `keyboard-focus` | `a-minimised-candidate-is-previewed-restored` |
| no restore on commit | six commit tests |
| restore after the raise | not caught: equivalent. Nothing reads between the restore and the history write |
| `minimise-item` still drops | `minimising-leaves-a-pending-switchs-entries`, `minimising-leaves-a-switch-the-window-another-cell-shows-open` |
| `focus-last` takes the second offer as is | `focus-last-skips-a-minimised-offer`, `focus-last-passes-a-minimised-window` |
| render raises by `keyboard-focus` (repair) | `the-focused-raise-goes-to-a-previewed-minimised-candidate` |
| `send-focus` reads `shown-focus` (repair) | `the-keyboard-focus-sent-stays-off-a-previewed-minimised-candidate` |
| no `reveal-float` on commit (repair) | `a-commit-shows-the-floats-that-hold-its-minimised-candidate` |
| PHASE-03 control 03, PREVIEW ignored for the forest (re-run) | `a-preview-free-plan-keeps-a-minimised-candidate-suppressed` (a PHASE-04 repair test; VT-1's tests alone did not catch it) |

For PHASE-05: `pending-subject` answers only a switch's window and ignores WM; `previewed-forest` and
`plan-forest-suppressed-p` (t/properties.lisp) already unsuppress it, so a container subject flows through both.
`commit-pending` restores `pending-subject`. `occurrence-suppressed-p` and `suppressed-in-p` are the suppression test.
`tier-chromes-of` (t/fixtures/wm.lisp) still reads `keyboard-focus` (RV-256 F-6).

### PHASE-05 (charter D, 2026-12-18)

Commit `0083dacd` (one source commit). Gate 23338 checks, 0 failed, lint 0; integration 190 tests, 1249 checks,
0 failed. RV-257: eight findings, three fixed (two tests, a message), three aligned, two tolerated. EX-1: containers in
floats carry ids (`edit-floating` stamps every entry through `stamp-child`), checked against `a8998cf6` and recorded in
the phase sheet; no variance. VA-1: one candidate reader (`pending-candidate`, `etypecase` over the gesture), one commit
(`commit-pending`, unchanged), one set of departure rules (`capture-departures`/`settle-departures` over
`pending-candidate`); `step-resolution` passes `seat-stored-history` to `seat-owned-history`, and no reader reached from
`pending-candidate` reads `seat-history` (`rg`, and control 09 recurses).

| pass | who | cost | outcome |
|---|---|---|---|
| sheet, stubs, exports, docstrings | sub-orchestrator | | `pending-step`, `seat-pending`, exports of `pending-candidate`, `pending-subject` |
| red, `t/seat.lisp` (VT-1) | pi `implement` | $0.14 | 10 tests and `start-stepping`; 7 red for their own reason, 3 green by design (`seat-pending`, two unresolved tests that pass while steps are ignored) |
| red, `t/context.lisp` (VT-2) | pi `implement` | $0.10 | 8 tests, one per table row and EX-5; 7 red at their fixtures, the EX-5 one green by design. One fixture wrong: a two-window tabbed container dissolves when its window closes, so "next open window" could not be seen; made three windows, the history choosing against tree order |
| green | sub-orchestrator | | shorter than a brief; green first run |
| oracle and review | pi `judgement` | $0.07 | 2 untested clauses (the step's own cell, a container in a float), the container-window-minimised case, 5 minor (one wrong: `(values (f))` is one value) |
| repair | sub-orchestrator | | three tests, a message |

Controls, each in a copy of the tree, on the final source; 9 of 12 caught, one equivalent, one probe, one no result:

| broken | caught by |
|---|---|
| resolution without the owned check | `an-unresolved-step-commits-nothing`, `a-covered-step-resolves-again-when-uncovered`, `escape-ends-an-unresolved-step` and three VT-2 tests |
| window cached at step creation | `a-container-step-follows-its-next-open-window`, `minimising-a-container-steps-window-moves-it-to-the-next` and five more (first run's mutant was void: two `load-time-value` tables; fixed and rerun) |
| unresolved latched | `a-covered-step-resolves-again-when-uncovered` |
| step dropped on close | `a-container-step-follows-its-next-open-window`, `a-step-on-a-closed-window-is-unresolved`, `a-step-on-a-dissolved-container-is-unresolved`, `other-windows-leave-a-steps-candidate` |
| container restore clears inner marks | `a-step-commits-a-container-with-its-inner-marks-kept` |
| forest unsuppresses the window | not caught: equivalent. The window's opening lineage holds the container's, and its other members are never minimised, else the window is not open (RV-257 F-7) |
| departures ignore a step | `a-step-ends-when-its-window-changes-cell`, `a-container-steps-window-change-across-a-display-write-ends-it` |
| (probe) an unresolved switch captures nothing | three switch tests (`with-pad-departures-a-preview-no-cell-shows-switch-is-discarded`, ...): the switch clause in `capture-departures` is needed |
| resolution reads `seat-history` | no result: the suite aborts, control stack exhausted in `pending-candidate` / `seat-history` / `step-resolution` |
| `pending-subject` answers the window (repair) | `a-step-on-a-container-previews-its-most-recent-open-window` |
| a step resolves in the presented cell (repair) | `a-step-resolves-in-its-own-cell` |
| no float branch in `forest-container` (repair) | `a-step-resolves-a-container-in-a-float` |

For PHASE-06 and the checkpoint: `start-stepping` (t/fixtures/wm.lisp) places a step as `enter-mode` would.
`pending-candidate` resolves a step only with a WM (none without). A container stop whose current window is minimised
moves to its next open window (RV-257 F-3, read from design sections 2 and 4; worth the checkpoint's eye).
`capture-departures` captures a switch even unresolved (any write ends it, as before) and a step only when it resolves.

### Checkpoint (PHASE-03 to PHASE-05)

Diff `75c77386..0083dacd` (src, t) against design sections 4 to 6. Repair commit `2eb4359c`. Gate 23356 checks,
0 failed, lint 0; integration 190 tests, 1249 checks, 0 failed. RV-258: eleven findings; four fixed (one source defect,
three tests and a vacuous one made real), three aligned, three tolerated, **one open for the user (F-9 = RV-257 F-3)**.

| pass | who | cost | outcome |
|---|---|---|---|
| thread A: event sequences, stored vs previewed history | pi `judgement` | $0.11 | the hidden-pad step (major); previewed history in stored-state readers (wrong: unchanged readers, design keeps them); `plan-inputs` positional PREVIEW |
| thread B: commit safety, removable rules | pi `judgement` | $0.09 | the hidden-pad step; four untested rules (cell-scoped container history, preview-free stacking, the commit's suppression guard, the WM-less commit) |
| cross-read of both and the diff | Opus `capsule-worker` | | confirmed the hidden-pad step (context switch unaffected: `enter-context` ends gestures); found `an-unresolved-step-stays-across-a-display-change` vacuous (no pad in its fixture, so the show was refused); RV-257 F-3: the design does not settle it |
| repair tests | pi `implement` | $0.06 | four tests, right first time; T1 red for its own reason (2 checks) |
| fix | sub-orchestrator | | `step-resolution`: OWNED only while WM shows the step's cell |
| verify | pi `judgement` | $0.03 | no rule broken; T2 lacked a pending-step guard (added) |
| final verify | Opus `capsule-worker` | | inside the design; design line 259 wants a one-line variance at reconcile ("owned while shown") |

Controls, in a copy, on the final source; 4 of 4 caught, two PHASE-05 controls re-run (they edit `step-resolution`):

| broken | caught by |
|---|---|
| a step resolves in a cell not shown | `a-step-in-a-shown-pad-ends-when-the-pad-is-hidden` |
| container window by the whole stored history | `a-container-steps-window-follows-its-own-cells-history` |
| preview-free stacking by the previewed history | `a-preview-free-plan-stacks-by-the-stored-history` |
| an unresolved step captured by the departures | `an-unresolved-step-stays-across-a-display-change`, `a-covered-step-resolves-again-when-uncovered` |
| PHASE-05 01, resolution without the owned check (re-run) | seven tests, the new T1 among them |
| PHASE-05 11, a step resolves in the presented cell (re-run) | `a-step-resolves-in-its-own-cell`, T1 |

For charter E: `plan-inputs` and `fresh-plan` take PREVIEW positionally (RV-258 F-7): call `(fresh-plan wm cell nil)`,
not design section 7's `:preview nil`. A step now resolves only while its cell is shown. Reconcile list: design line 259
("owned while shown"), the positional PREVIEW, `focus-last` passing a stale offer (F-11).

### PHASE-06 (charter E, 2026-12-18)

Commit `05d034ac` (one source commit). Gate 23468 checks, 0 failed, lint 0; integration 191 tests, 1260 checks,
0 failed. Perturb (`just perturb`, all at once, machine at load 5 of 32): `all: pass`; unit 23468, 0 failed;
integration 191 tests, 1260 checks, 0 failed. River test `reach-releases-onto-a-minimised-window`: 20 of 20 in one
image (`river20.sh`), and red for its own reason with `reach` stubbed in a copy ("the release left the focus on" the
other window). RV-259: six findings, five fixed by tests, one tolerated (the shipped bindings, STD-001). VH-1 is the
user's: not verified, not recorded. Built on the current F-9 behaviour (RV-258); nothing here reads it.

| pass | who | cost | outcome |
|---|---|---|---|
| stubs, exports, `*reach-keymap*` | sub-orchestrator | | `reach` a no-op, the keymap with no bindings |
| red, VT-1 (`t/commands.lisp`), `with-test-switcher :reach` | pi `implement` | $0.20 | 11 tests; 9 red for their own reason, 2 green by design (the shipped exit; no stop, no mode); 54 requests against a 35 ask |
| red, VT-2 camera | pi `implement` | $0.09 | 2 tests, the design's numbers exactly (inner gap 20, 3/5 columns after a 3/10 spacer); test 2 lacked an assertion that the preview moved the camera (added) |
| green | sub-orchestrator | | `reach`, `reach-origin` (seat), `step-onto` (model; the fixture now uses it); green first run |
| river test (VT-3) | pi `implement` | $0.06 | right shape; `in-wm-settled` needs an observer this file has none of, replaced by `in-wm` and the existing wait |
| oracle and review | pi `judgement` | $0.08 | 4 untested clauses (context switch, stored history, the step plan's camera, the step's own cell), keymap shape, `*alt*` outside fixtures |
| repair tests | pi `implement` | $0.13 | 3 tests and a branch, each shown failing under its mutant first |

Controls, each in a copy, on the final source; 8 of 8 caught (07 first missed, caught after the repair):

| broken | caught by |
|---|---|
| 01 reach with PREVIEW t | `a-reach-step-measures-without-the-preview` |
| 02 a second key re-enters the mode | `a-second-reach-key-moves-the-step`, `a-reach-key-in-an-unresolved-step-starts-afresh` |
| 03 the keymap releases on Super only | `reach-keymap-releases-on-super-or-alt` |
| 04 no `entered-keymap` | `reach-commands-declare-the-reach-keymap` |
| 05 camera restored on cancel | both VT-2 tests |
| 06 the origin ignores the pending step | `a-reach-step-measures-without-the-preview`, `stepping-past-a-minimised-window-leaves-it-minimised` |
| 07 the pool by the previewed history | `a-reach-pool-reads-the-stored-history` (not caught before RV-259 F-2) |
| 08 a moved step takes the keyboard's cell | `a-reach-step-stays-in-its-own-cell` |
| (river) `reach` does nothing | `reach-releases-onto-a-minimised-window` |

Gotcha: an `sbcl` run under `nix develop` outside `just` loads the DEFAULT checkout's code unless
`CL_SOURCE_REGISTRY` names the workspace (`river20.sh` sets it); the first river runs here ran nothing. `nix develop`
also replaces `TMPDIR` with a directory under it, so perturb's logs land in `$TMPDIR/nix-shell.*/`.

## Autonomy log

One line per envelope decision: phase · what · why · tier (decided / deferred / escalated).
- PHASE-01 · `folded-container-rects` kept as is, its selection moved to `folded-container-bars` shared with the new `strip-stops` · tests outside the phase call it (VA-1) · decided
- PHASE-01 · VT-1 gained `a-step-shrinks-the-origin-by-the-styles-overlap` and `step-towards-chooses-the-strict-then-beyond-nearest-stop` beside the plan's keywords · names only · decided
- PHASE-01 · `doctrine slice record-delta` writes the default checkout's gitignored `.doctrine/state/slice/041/boundaries.toml` (linked-worktree resolution) · charter requires the verb; runtime state only, no tracked file · decided
- PHASE-02 · pool order: bar stops in `placed-bars` order, then frames (the design's example order) · "plan order" left open by the design; one rule, no per-kind order · decided
- PHASE-02 · `layer-stops` extracted; `plan-neighbour` filters through it (no behaviour change; control 06 fails its layer tests) · one layer rule for both pools · decided
- PHASE-02 · control 03 (strip-first across the axis) recorded as an equivalent mutant, not weakened · tabs of one bar share a row · decided
- PHASE-02 · two tests added after review (F-1, F-2 of RV-254) · gaps the oracle found · decided
- PHASE-03 · split into a refactor commit (forest positional, sixth value) and a feature commit · the refactor is gated alone, red first on its one new test · decided
- PHASE-03 · green and repairs by the sub-orchestrator, not pi · each shorter than a brief · decided
- PHASE-03 · `cell-plan-current-p` compares against the plan-inputs forest; `replan-follows-the-focus-off-screen...` calls it instead of `multiple-value-call #'plan-current-p` (assertion and message kept) · a sixth value broke the old call; the stored plan is evaluated from that forest · decided
- PHASE-03 · `evaluate-cell` keeps CELL, ignored (design's signature) · EX-3 names the shape; dropping it is a later refactor · decided
- PHASE-03 · `seat-focus-history` takes HISTORY and FOREST so `plan-inputs` shares its filter and guard (RV-255 F-1) · no parallel filter · decided
- PHASE-03 · VT-2's third test `unsuppressing-clears-the-subject-and-its-ancestors` and `evaluate-cell-evaluates-the-forest-it-is-given` added beside the plan's keywords · names only · decided
- PHASE-03 · control 03 (PREVIEW ignored for the forest) recorded as equivalent, proved by PHASE-04/VT-1 · no suppressed candidate can exist yet · decided
- PHASE-03 · `rg ':preview' src t` matches `:previewing` (pre-existing seat name); checked as `rg ':preview\b'`, empty · the criterion's intent is the keyword · decided
- PHASE-04 · one source commit, not the sketch's four · the rewritten tests break with the change that needs them, and the old oracle fails once a suppressed candidate resolves, so no smaller split is green · decided
- PHASE-04 · `the-switcher-leaves-out-suppressed-windows` renamed `the-switcher-offers-a-minimised-window` (VT-1's keyword) · its old name states the replaced rule, as EX-7 renames two others · decided
- PHASE-04 · `commit-pending` without a WM keeps `commit-switch`'s behaviour (history raised, no cell, no restore); an unresolved candidate now writes nothing and answers NIL · the design's sketch sets the cell unconditionally; the no-WM path is a snapshot path the design does not discuss · decided
- PHASE-04 · `focus-last` filters offers by `(eq cell (focusable-cell window))`, so a stale second offer is passed over too (today it focused nothing) · the design's words name `focusable-cell` · decided
- PHASE-04 · `drag-live-in-p` unchanged (RV-255 F-5 re-checked) · design lists drag.lisp among callers that do not change; outcome the same either way · decided
- PHASE-04 · `suppressed-in-p` extracted; `focusable-cell` uses it · one suppression test · decided
- PHASE-04 · oracle generator starts the switch after the marks (Sonnet) · gives suppressed candidates; a mid-switch minimise is covered by the deterministic tests · decided
- PHASE-04 · control 05 (restore after the raise) recorded as equivalent · nothing reads between · decided
- PHASE-04 · new tests beside the plan's keywords: `shown-focus-is-the-keyboards-without-a-candidate`, `commit-pending-commits-nothing-for-an-unresolved-candidate`, the four repair tests · names only · decided
- PHASE-04 · RV-256 F-6 (`tier-chromes-of` fixture reads `keyboard-focus`) tolerated · VA-1 bars editing an existing fixture; no test previews a suppressed candidate through it · decided
- PHASE-05 · one source commit, not the sketch's five · the tests of each part share the step fixture and the departures change needs the resolution; none smaller is green alone · decided
- PHASE-05 · red split into two pi runs (t/seat.lisp, then t/context.lisp) · one run's request budget; serial, no two compiles · decided
- PHASE-05 · green, repairs by the sub-orchestrator · each shorter than a brief · decided
- PHASE-05 · `forest-container` (model) added beside `find-container` · the step holds an id; the design names the lookup over tree and floats · decided
- PHASE-05 · `capture-departures` keeps capturing an unresolved switch (any write ends it, as before) while an unresolved step captures nothing · design section 4 gives the step's rule; the uniform rule breaks three switch tests (probe control 08) · decided
- PHASE-05 · without a WM a step resolves to nothing · the snapshot path the design does not discuss; owned-windows needs a WM · decided
- PHASE-05 · a container stop whose current window is minimised moves to its next open window; pinned by a test · design sections 2 and 4 derive the window from open windows each read; the table row's minimised "candidate" is read as the subject (RV-257 F-3) · decided
- PHASE-05 · control 06 (forest unsuppresses the window) recorded as equivalent; control 10 added on `pending-subject` · RV-256 F-8's distinction is observable only there · decided
- PHASE-05 · control 09 (`seat-history` from the resolution) gives no result (stack exhausted); recorded as not caught by a test, the suite aborts · rule: no result is not caught · decided
- PHASE-05 · new tests beside the plan's keywords: `seat-pending-answers-a-switch-or-a-step`, `a-step-on-a-container-previews-its-most-recent-open-window`, `a-step-commits-a-window-with-its-containers`, `a-step-on-a-closed-window-is-unresolved`, `a-container-steps-window-change-across-a-display-write-ends-it`, `other-windows-leave-a-steps-candidate`, `an-unresolved-step-stays-across-a-display-change`, the three repair tests · names only · decided
- seat · checkpoint chartered alone, then rebase, then charter E (sketch had one sub-orchestrator do both): rebases are the seat's and fall between charters · decided
- checkpoint · `step-resolution` resolves only while the step's cell is shown · design line 344 and DEC-284 give "display change ends uncommitted"; line 259's owned-windows alone let a hidden pad's step survive · decided
- checkpoint · `an-unresolved-step-stays-across-a-display-change` rewritten with a real pad, name kept · its fixture had no pad, so it tested nothing · decided
- checkpoint · three gap tests added (cell-scoped container history, preview-free stacking, the hidden pad) · controls c1-c3 · decided
- checkpoint · RV-258 F-5 (commit's suppression guard, partly held), F-6 (WM-less commit), F-10 (control 09 no result) tolerated; F-7 (positional PREVIEW), F-8, F-11 aligned · design text or unchanged readers · decided
- checkpoint · RV-258 F-9 (RV-257 F-3, a container stop whose current window is minimised) left open, behaviour unchanged · Opus: the design does not settle it (lines 98/114/259-262 vs the change-table row at 345) · escalated
- PHASE-06 · `reach-origin` (seat.lisp) answers subject, window and cell, and `step-onto` (switch.lisp) holds a container by id; `reach` stays thin · `step-resolution` is internal to the WM; one place builds a step (the fixture now calls it) · decided
- PHASE-06 · `with-test-switcher` takes `:reach`, an empty keymap releasing on Super and Alt · STD-001: tests set their own keymaps, one helper for the gesture keymaps · decided
- PHASE-06 · `reach-keymap-releases-on-super-or-alt` reads the shipped keymap's exit, held bits and cancel · mode options, which the perturbation run keeps; the bindings are config and are not read (RV-259 F-4 tolerated) · decided
- PHASE-06 · new tests beside the plan's keywords: `reach-commands-declare-the-reach-keymap`, `reach-keymap-releases-on-super-or-alt`, `a-reach-starts-a-pending-step`, `a-second-reach-key-moves-the-step`, `a-reach-pool-reads-the-stored-history`, `a-reach-step-stays-in-its-own-cell` · names only · decided
- PHASE-06 · `*alt*`, `*shift*` moved from `t/mode.lisp` to `t/fixtures/keymaps.lisp` · STD-003 (RV-259 F-6) · decided
- PHASE-06 · river test run 20 times in one image, not 20 suite runs · the suite would run 190 other tests each time; the test starts its own river each run · decided
- PHASE-06 · VH-1 left to the user; phase status per the CLI · charter · decided
