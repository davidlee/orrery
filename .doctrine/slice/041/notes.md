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

## Autonomy log

One line per envelope decision: phase · what · why · tier (decided / deferred / escalated).
- PHASE-01 · `folded-container-rects` kept as is, its selection moved to `folded-container-bars` shared with the new `strip-stops` · tests outside the phase call it (VA-1) · decided
- PHASE-01 · VT-1 gained `a-step-shrinks-the-origin-by-the-styles-overlap` and `step-towards-chooses-the-strict-then-beyond-nearest-stop` beside the plan's keywords · names only · decided
- PHASE-01 · `doctrine slice record-delta` writes the default checkout's gitignored `.doctrine/state/slice/041/boundaries.toml` (linked-worktree resolution) · charter requires the verb; runtime state only, no tracked file · decided
- PHASE-02 · pool order: bar stops in `placed-bars` order, then frames (the design's example order) · "plan order" left open by the design; one rule, no per-kind order · decided
- PHASE-02 · `layer-stops` extracted; `plan-neighbour` filters through it (no behaviour change; control 06 fails its layer tests) · one layer rule for both pools · decided
- PHASE-02 · control 03 (strip-first across the axis) recorded as an equivalent mutant, not weakened · tabs of one bar share a row · decided
- PHASE-02 · two tests added after review (F-1, F-2 of RV-254) · gaps the oracle found · decided
