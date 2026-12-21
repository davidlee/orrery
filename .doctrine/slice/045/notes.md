# Notes SL-045: Move a floating container to another context; send a run to a pad as one

Durable per-slice scratchpad — tracked in git.

## Design surface triage (design run rev 5, 2026-12-21)

Evidence: `research/research.md` round 1 (gitignored; ✓ rows verified).

### Open questions (the run's inquiries)

- **OQ-1** `pin`: does it send the selection too, as `send-to-pad` will? Both
  go through `send-to-overlay`.
- **Primitive shape.** A whole-entry move beside `move-window-to-context`, or
  a floating branch inside `move-items-to-context`? What does it return
  (outcome keyword, or the windows that arrived)?
- **OQ-3** The destination already holds some windows: DEC-210 applied to an
  entry (drop them from the container, settle the remnant; all overlap means
  detach only).
- **OQ-4** Carry: the focus follows, and the selection stays on the moved
  container through `moved-container-selection`. Wording for DEC-214.
- **OQ-5** Moving out of a pin or pad into a sequence context: it stays
  floating (DEC-266, one-float precedent) or tiles?
- **Send a run.** Sending a selection to an overlay: which refusals stay
  (a root, an embed, no box), and how a run's outcome is reported
  (`warn-move-outcome` was written for one window).
- **OQ-2** Box across outputs: one cell per context today (DEC-093), and
  the box is stored in fractions, scaled and clamped when placed. Expected to
  resolve as a note: the box moves unchanged; IMP-004 owns per-output cells.

### Risks

- Departures: a pad at either end makes the move a pad operation (DEC-284).
  The new path must capture and settle as `move-window-to-context` does.
- Seats other than the commanding one: their occurrences in the source must
  go (DEC-216), and their focus must fall to a window that stays.
- `toggle-floating-in-context` returns T, not the entry. The send must find
  the new entry again (`holding-entry` on a window of the run).

### Assumptions

- No restore-format change: format 9 already stores a container in a floating
  entry (SPEC-004, DEC-353).
- The picker needs no request change if `send-to-pad` acts on the selection:
  the picker already runs `send-to-pad NAME` for the commanding seat.

### Constraining governance

ADR-004 (§7 floats beside the tree), ADR-005 (a cell per context × output),
DEC-257 (overlays draw floats only), IMP-122 (refuse a tiled arrival),
DEC-210, DEC-211, DEC-214, DEC-216, DEC-255, DEC-266, DEC-269, DEC-282,
DEC-318, DEC-319, DEC-326, DEC-347, DEC-350, DEC-351; SPEC-003; POL-001,
POL-002; STD-002, STD-005.

### Revisions owed

DEC-351 (its consequence), DEC-214 (the destination wording), DEC-282
(window → selection), SPEC-003 (the send and move command text).

## Revisions owed at reconcile (design run inq-8, 2026-12-21)

One REV, written at reconcile:

- DEC-351: consequence replaced (choice stands): DEC-393, DEC-394.
- DEC-214: "in the destination tree" → "in the destination, its tree or its
  float": DEC-395.
- DEC-282: "moves a window" → "moves the selection"; "writes neither slot nor
  flag" stays: DEC-393.
- SPEC-003: `send-to-pad`, `send-to-overlay`, `pin`, `unpin`,
  `carry-to-context`, `move-items-to-context`: DEC-393..397.

## Sufficiency review (orrery.61, design rev 19) → inq-9..12 (rev 22)

Four findings, all verified against source and accepted (user "yes"):

- inq-9: carry to a pad is `carry-to-pad NAME` (keeps the destination kind
  for the picker's "Create pad" row; checks before `ensure-pad`);
  `carry-to-context` refuses an overlay. DEC-395 amended.
- inq-10: float first only when some window will arrive; all-overlap
  detaches with no box. DEC-397 amended.
- inq-11: summons reach windows inside open floating containers; `summon-pad`
  takes an explicit target from `carry-to-pad`. DEC-398.
- inq-12: the whole-entry mover opens held destination occurrences for one
  window and for a group. DEC-399. Tiled-container difference: ISS-061.

Drafting note from the review: `unpin` of a group keeps today's behaviour:
reveal the destination float and follow it with the keyboard, also when the
current context's float tier starts hidden (`src/commands/tiers.lisp` unpin).

Revisions owed, added to the reconcile REV: DEC-283 (summon wording: grouped
floats, explicit target), SPEC-003 § Move (`move-window-to-context`'s overlap
contract now via `move-float-to-context`), DEC-395/397 amendments are in
place.

Added while drafting (run rev 59, RV-270): SPEC-003 also owes `window-place`
finding windows in hidden groups, `raise-or-run`'s one summon with a target,
and `carry-to-pad`. User rulings 2026-12-21: selected windows the destination
already holds are dropped from the source whatever the selection's shape, for
sends, moves, carries and `unpin` (DEC-394, DEC-397); a run or container
selected in an embed may be sent (slice Non-Goals).

## Further review passes (2026-12-21, after RV-271)

None needed before planning. RV-270 (orrery.61) covered every section and the
whole draft: 17 findings, verified. RV-271 (two pi reviewers, code fit and
behaviour) then found 13: 11 repaired, 2 rejected on evidence, all verified at
run rev 71 with no new defect.

For the plan: what the implementation has to prove, because prose settles it
poorly, is the order of history writes when the pad is shown
(`departure-order`), departures settling once per move (`with-pad-departures`),
and a pending claim during `carry-to-pad`.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-21 · reconciled and closed · source on 035eaaf6

### Produced
- design run inq-1..12 settled — DEC-393..399 minted, DEC-210 adopted, two notes (inq-7, inq-8)
- minted: ISS-061 — tiled-container moves keep held destination occurrences minimised
- `design.md` — seven sections; 18 design-target selectors
- RV-270 — review of the draft by orrery.61: all 17 findings verified; RV-271 — the reviewing pass by pi, all 13 verified, concluded
- user rulings recorded in DEC-394, DEC-397 and the slice's Non-Goals
- `plan.toml`, `plan.md` — six phases; `commitment-ledger.toml` — 100 commitments
- RV-273 (commitments, by pi), RV-274 (sequencing, by Codex) — plan review; all 17 findings verified
- research round 1 — `research/research.md` (gitignored), ✓ rows verified
- RV-276 — the audit: nine findings, all verified; holds the reconciliation brief
- REV-050 — reconcile: SPEC-003, REQ-049, REQ-051; DEC-351, DEC-214, DEC-282, DEC-283 amended with it
- minted: IMP-214 — `toggle-floating` on a group in an overlay splits it
- implementation — ac9256db, c9aa2b1b, 0a2735f2, fbb8150f, 1c10651e, documents 125946d0; see § Implementation run

### Learned
- `mem.fact.orrery.perturb-16way-timing-flake` archived: since ISS-027 `just perturb` runs one child, not one per row
- none new for memory from audit or reconcile: the findings live in RV-276 and the amended records
- none new for memory from the design: the gotchas found (carry-to-context to a pad errors; summons see only top-level floats; arrivals append to history) are recorded in DEC-395 and DEC-398 contexts

### Open
- ISS-066 — a promotion that changes a noctalia plugin manifest needs a config reload
- pi is out of balance at its provider since PHASE-05's review
- IMP-214 — needs a ruling on part of a group and on windows two overlays hold
- IMP-093 — a window opened from a group in an overlay doesn't join it; its line there is split
- IMP-213 — a refusal through the picker can be hidden
- ISS-061 — tiled-container overlap opening, outside SL-045

## Implementation run (super-orchestrator, 2026-12-21)

Preflight, before the first charter:

- **Baseline green** on the host at b461b252: unit 26 185 checks, lint 0 warnings, integration 196 tests.
  The unit check count varies by one between green runs.
- **Host gate, parallel**: `/tmp/claude-1000/s/254516808890/scratchpad/pgate.sh`, run from the tree: `just test`, `just lint` and
  `just luau-test` at once, about 20 s. `pgate.sh integration` adds `just integration`, about 25 s in all.
  The same recipes as `just gate`, in a fresh `nix develop`. test and lint each have a fasl cache of their own;
  integration uses the normal one. Logs in `pgate-logs/` beside it. One host gate at a time.
  Fallback: `nix develop -c just gate`.
- **pi**: both forms approved. In the write form `just test`, `just lint` and `just luau-test` all pass, no
  sandbox-only failures; run them at once, each compile with its own `XDG_CACHE_HOME` under `/tmp` (about 20 s).
  The read form cannot write to the repo. pi's caches are its own, so it cannot break a host compile, but its edits
  can: no host gate while pi edits.
- **Background tasks** are on and spawn depth is unset: a spawn wakes its parent.
- **Disk**: / is 99% full (25 GB free). Copies for controls go one at a time, and only their maker removes them.
- **Other writers**: SL-046 (design, `.doctrine/slice/046`, `.doctrine/review/272`, `275`) and
  `.doctrine/backlog/idea/039-…`, in this same working copy. Commit by explicit path.
- **Parked in advance**: PHASE-06/VH-1, the picker hand check, needs the user. No promotion, restart or live load.

### PHASE-01 (sub-orchestrator A)

Commit `ac9256db`. Gate 26354 checks, 0 failed, lint 0; integration 196 tests, 1318 checks, 0 failed.

- **VA-1.** `with-pad-departures` reduced to its body: every settling witness fails, those through
  `move-float-to-context`, `detach-held` and the one-window move. Settling forced after a refusal and after `:unchanged`:
  `a-refused-group-move-settles-no-seat` fails, for each of the three breakages alone too.
- **No red run.** pi's draft of the tests did not compile, and the rewrite first ran against the code; the controls
  stand in for the red evidence.
- **Controls** (in copies): 30 in all, each caught by a test. Among them: order read after the write (only the shown-pad case catches it),
  order from any cell, tree order, detach before the store, held windows not opened, pruning the unopened entry, an embed counted as held.
- **For later phases.** `move-float-to-context` gives a group no focus and does not select it, also when it settles to one
  window: the command must. `departure-order` sees only what SOURCE owns: windows a shown pin or pad also holds
  fall back to tree order. A floating container given to `move-window-to-context` as WINDOW now moves whole, where it was refused
  (its docstring does not say so). No caller can pass one, by a search in PHASE-03: `send-to-overlay` and `transfer-window`
  get the focused window, or the window a caller of `pin-window` or `move-window` names, and a window id resolves to windows only. `leaving-box` has no direct test yet; it is
  covered through the one-window move.
- **Test helpers** at the end of `t/floating-containers.lisp`: `moving-wm`, `move-whole`, `move-named`, `floated-in`,
  `stored-state`, `refused-p`, `place-context`, over `seated-wm`'s places (:base, :pins, :pad, :there).
- **Control runner** beside `pgate.sh`: `nix develop -c python3 ctl/ctl.py ctl/c1.py [names]`, six copies at a time, 25 MB each,
  removed after each run; it seeds from `cache-test`, so run the gate first.

Review passes:

| run | profile | outcome |
|---|---|---|
| tests | implement | stopped at the 280k context ceiling; coverage right, uncompilable, far too long; rewritten |
| code | implement | right structure; dropped `window-arrived` for a group's window sent to an overlay, and no test noticed; focus without the SEAT guard; both fixed, the first now tested |
| oracle and review | judgement | 11 findings: 6 fixed (tests), 5 tolerated or not a defect |

### PHASE-02 (sub-orchestrator B)

Commit `c9aa2b1b`. Gate 26383 checks, 0 failed, lint 0; integration 196 tests, 1318 checks, 0 failed.

- **Red first**: the five new tests failed (15 checks) before the source changed, each for the missing behaviour.
- **Controls**: 7, each caught by a new test: a summon or `window-place` that sees only top-level floats, a summon that takes a minimised window,
  a target unchecked or ignored, `raise-through-pads` that does not open the window, and one that summons without the target
  and focuses in a second step (caught by the summoner record alone). An eighth, a summon that reads only a window's own mark,
  was itself broken and shows nothing; the case has a row in `show-pad-focuses-the-first-open-window-of-a-group`.
- **VA-1**, by reading: `summon-pad` has one `user-focus` and one write of the record; `raise-through-pads` has no focus step after a
  summon; no existing test edited; `seated-wm` already builds a pad with a group, so no new fixture.

### PHASE-03 (sub-orchestrator B)

Commit `0a2735f2`. Gate 27021 checks, 0 failed, lint 0; integration 196 tests, 1318 checks, 0 failed.

- **Red first**: with every new test written and no source changed, 175 checks failed, across all eleven tests that VT-1 to VT-4 name. The tests added after the review (below) ran only against the code; a control each stands in.
- **Controls**: 25 in copies. 24 were caught at once; `reveals-after-moved-only` (floats shown after `:moved` but not `:detached`) survived until a
  row was added for a float the destination already has.
- **VA-1**, by reading: the shape rule is in `check-float-shape` only, whole-float detection in `whole-float-of` only; one existing test
  replaced, none edited.
- **For PHASE-04.** `check-float-shape` and `check-movable` take DESTINATION NIL for a context not yet made. `move-floating-items` must not
  be given one window: a window of a group that the destination lacks would be detached and lost, since one window passes
  `check-float-shape`. `move-items` and, by the design, `unpin` send one window through `move-window`. `items-windows (items)` in
  `commands.lisp` lists the windows of a selection. `move-window` still answers only the outcome.
- **For PHASE-05.** `run-to-context` takes an optional check of the destination; `check-carry-destination` holds the interim pad message, tested word
  for word in `carry-to-context-refuses-a-pad-and-the-pins`. `select-arrived` takes the arrived item's `item-windows`.
- **Test helpers** in `t/floating-containers.lisp`: `group-command-wm`, `select-group`, `select-part`, `*float-parts*`, `context-floats`.

Review passes:

| run | profile | cost | outcome |
|---|---|---|---|
| code | implement | $0.08 | right on the first run; `check-movable` had its own wording of `check-attachable`'s refusal, as briefed: the brief's mistake, now `check-attachable` itself |
| review | judgement | $0.18 | 6 findings, all verified by reading: an unknown position given the shape message (fixed), a precondition of `move-floating-items` (documented), four test gaps (closed) |

### PHASE-04 (sub-orchestrator C)

Commit `fbb8150f`. Gate 27364 checks, 0 failed, lint 0; integration 196 tests, 1318 checks, 0 failed.

- **Red first**: 124 checks failed, in eleven of the twelve first tests, each for the missing behaviour. `leaving-box-is-the-box-a-window-occupies`
  tests a function that already worked, so it was green from the start; a control stands in. So do controls or reading for the rows added after the code.
- **Controls**: 26 in copies, each caught in the end. Two first survived and got a test each: `check-sendable` without `leaving-box` (the move
  refuses later with the same words, so only a new pad shows it), and `leaving-box` reading the current context's plan for any cell.
- **The single-window trap is gone**: `move-floating-items` hands one window to `move-window`, so no caller can detach a window the destination lacks.
- **Found and fixed**: `unpin` first asked whether the pins float the selection's first window. A base selection whose first window the hidden pins also
  hold was then taken as pinned. It now asks whether the keyboard's context is the pins (`focused-context`).
- **VA-1**, by reading: `send-to-overlay` alone serves `pin`, `pin-window` and `send-to-pad`; the box of a leaving window comes only from `leaving-box`; no
  existing test edited. Fixtures: `seated-wm`'s windows now have ids, their names, so that a message can be checked for the window it names;
  `*travel-box*` and `*float-parts*` moved to `t/fixtures/wm.lisp`.
- **Not reachable**: `pin` of what is pinned with the pins hidden (VT-1), since the keyboard is not on a hidden pin; tested with the pins shown.
- **For PHASE-05.** `check-sendable`, `send-to-overlay` and `send-to-made-pad` (`pads.lisp`, was `send-window-to-pad`) take `(items source overlay)`; only
  `send-to-pad` itself still passes `(list (focused-window))`, with `holding-context` for its source. `pin` uses `movable-run` and `focused-context`.
  `send-to-made-pad` answers the outcome alone; `carry-to-pad` also needs what arrived.
- **For PHASE-06.** The docstrings of `pin`, `unpin` and `move-window` are up to date; no other document was changed.
- **Test helpers** at the end of `t/tier-visibility.lisp`: `pin-wm`, `unpin-wm`, `select-tiles`, `selected-names`, `without-area`, `is-refused-whole`,
  `window-refusal`, `*tiled-selections*`. Control file: `ctl/c4.py`.

Review passes:

| run | worker | cost | outcome |
|---|---|---|---|
| tests | Sonnet capsule-worker | 206k tokens | compiled, table-driven, red for the right reasons; one row had a state that cannot exist (floats hidden with the keyboard on one) |
| code | pi implement | $0.22 | right structure from a precise brief; stopped at the 60-request ceiling chasing that row; an untrue `unpin` docstring; the brief's own mistake made the `unpin` defect above |
| review | pi judgement | $0.20 | no code defect; 5 test gaps, 4 closed, and `pin` by `holding-context` tolerated (differs only for a window shown twice); it missed the `unpin` defect, fixed before it ran |

### PHASE-05 (sub-orchestrator D)

Commit `1c10651e`. Gate 27949 checks, 0 failed, lint 0; integration 196 tests, 1318 checks, 0 failed. `verify-vt` passes.

- **Red first**: 141 checks failed before the source changed, in all eleven new tests, in the edited pad message, and in the picker's
  pad test. The halves of the tests that call `carry-to-pad` failed as an undefined function; the controls show what they check.
  Three parts added after the code (a run whose first window the shown pins also hold; carries from the pins and from an embed) ran only against it.
- **Controls**: 20 in copies, each caught by a test: the pad made before the check, no check, the check always given NIL, the focused window alone,
  a root sent, the source taken as the current context or as the first window's holder, a summon without the target or with the wrong one, a second
  focus step (caught by the summoner record), no summon after `:detached`, one after `:unchanged`, no outline, an outline on a group not moved, the wrong name in
  messages, a send that shows the pad, a late window that takes any keyboard, `detach-held` without departures. Control files: `ctl/c5.py`, `ctl/c5b.py`.
- **VA-1**, by reading: both commands go through `send-selection-to-pad`; `send-window-to-pad` and `send-to-made-pad` are gone; the picker's hint
  and header say what the commands do. The docstring of `pick-send-panel` still said "the focused window" and is corrected.
  Existing tests edited: the two EX-10 names. `*tiled-selections*` moved to `t/fixtures/wm.lisp` unchanged, for load order.
- **Source** is the keyboard's context (`focused-context`), as for `pin`; the check and the send get the same one.

Review passes:

| run | worker | cost | outcome |
|---|---|---|---|
| tests | Sonnet capsule-worker | 241k tokens | compiled, table-driven, right reasons for red; one read a shipped default box, now given |
| review | pi judgement | $0.15 | no answer: the provider's account ran out of balance after 27 requests; a continuation failed at once |
| review | Sonnet capsule-worker, in its place | 83k tokens | no code defect; gaps for the pins, an embed and a second seat closed; a "mixed run from an embed" rejected, since a selection resolves in one tree |

### PHASE-06 (sub-orchestrator D)

Commit `125946d0`, the slice's final source tree. Met: EX-1, EX-2, EX-3, VA-1. EX-4 and VH-1 met later the same day: § VH-1.

- **Gate** 27950 checks, 0 failed, lint 0; **integration** 196 tests, 1318 checks, 0 failed; **`just perturb`** `all: pass`, exit 0, first run, 29 s, no other suite beside it.
- **EX-3**: the slice's diff from b461b252 touches no river test (`t/*-headless.lisp`). The new tests bind `*pads*` and give the boxes they compare; `perturb` changes every shipped
  default and stays green.
- **Documents** read against the commands: `docs/contexts.md`, `docs/keys.md`, `contrib/noctalia/README.md`. `docs/contexts.md` also gained a `send-to-pad` row, which `carry-to-pad` refers to.

## VH-1: picker hand check (accepted by the user, 2026-12-21)

**Promote `125946d0`**: `just promote 125946d0`, then restart orrery. noctalia reads the picker from the same stable checkout, so the picker changes at the
promotion and the commands at the restart: check only after both, and reload the plugin if the hint is still the old one.

Before each row: tile three or more windows, focus one that has a neighbour to its right, press Super+/ then Right (a run of two), then Space (keeps the run).
Super+Shift+j opens the picker. For the existing pad use "free", made by Super+Shift+n on some window first; Super+n shows and hides it. Leave it hidden before rows 1 and 2.
For a new pad type a name nothing has, such as `vh1`: the list offers "New context" and "New pad", and the pad row is `New pad ‘vh1’` (the design calls it "Create pad").
A success also shows a notification, `send-to-pad: moved container … (2 windows) into pad "…"`; that is what the command says, as before.

- [ ] 1. Pad `free`, Enter: the pad stays hidden and the keyboard stays in the context. Super+n then shows both windows as one group.
- [ ] 2. Pad `free`, Shift+Enter: the pad is shown with the group outlined in it, and the window that had the keyboard still has it.
- [ ] 3. `New pad ‘vh1’`, Enter: nothing is shown. `orrery pads` lists `vh1`, not shown; `orrery show-pad vh1` shows the group.
- [ ] 4. `New pad ‘vh2’`, Shift+Enter: the pad is made and shown, with the keyboard on the same window.
- [ ] Tiled run: rows 1 to 4 as above; the tiles left behind close up.
- [ ] Floating container: select a run and Super+l floats it as one; Super+i outlines the container if it isn't outlined already; send it to `free`: it keeps its size and place.
- [ ] Refused selection: float three windows as one, press Super+Shift+i until one window is selected, select two with Super+/, Right, Space as before, send to `New pad ‘vh3’`: a notification says
  "only a whole floating container, or one window of it, can change context; nothing moved.", nothing moves, and `orrery pads` has no `vh3`.
- [ ] The line under the list no longer says that a pad takes the focused window.

Result: accepted. Asked to confirm the remaining rows, with the list in front of them, the user replied "yeah ok VH seems good"
(2026-12-21): an acceptance of the whole check, not a report row by row, so the boxes stay unticked.

**The refused-selection row, same day:** the user first reported not seeing the refusal. From a terminal, the live session answered
"refused: orrery: only a whole floating container, or one window of it, can change context; nothing moved." Through the picker the
notification had been hidden behind the windows of a shown pad, and the user had looked for it in the picker itself. No defect in SL-045's
commands. The user's ruling: "VH pass".

On the way: 2026-12-21, promoted at b32a1900: Shift+Enter did nothing, because noctalia had started before IMP-208's
`capture_keys` change and does not hot-reload `plugin.toml`. The user ran `noctalia msg config-reload` and reported that it then worked (ISS-066).

## Autonomy log
<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · the tests are the sub-orchestrator's rewrite of pi's draft (1116 lines, did not compile, own WM builders; now about 330 on `seated-wm`) · a brief for the rewrite cost more than the rewrite · decided
- PHASE-01 · the fixture `seated-wm` also takes container literals and a further context "there"; `place-cell` names it; no existing test edited (EX-10) · one fixture per idea (STD-003) · decided
- PHASE-01 · `with-pad-departures` evaluates its context forms more than once, DESTINATION first; left, since all three uses pass variables · decided
- PHASE-02 · tests and source written by the sub-orchestrator, no worker (about 20 lines of source) · a brief cost more than the work · decided
- PHASE-03 · the tests are the sub-orchestrator's, the source pi's · contract tests and code by different hands · decided
- PHASE-03 · `check-attachable` exported from `orrery.wm`, so that a refused move says what it said before · no second wording · decided
- PHASE-03 · `run-to-context` refuses a position no context has before it judges the selection's shape · "names no context" is the existing contract; the design's NIL means a new name · decided
- PHASE-03 · `run-to-context` given an optional check, for `carry-to-context`'s refusal between "already there" and `check-movable` (EX-8) · keeps one order of checks · decided
- PHASE-03 · pi's `run-to-context` flattened and three docstrings rewritten · clarity · decided
- PHASE-04 · `move-floating-items` gives one window to `move-window`; `move-items` left as it was · removes the trap in one place, inside the design · decided
- PHASE-04 · contract tests by a Sonnet worker, source by pi, repairs and the later rows by the sub-orchestrator · tables of exact messages; small repairs cost less than a brief · decided
- PHASE-04 · `unpin` tells a pinned selection by `focused-context`, not by who holds its windows · "a wider selection outside the pins is refused" (EX-7) · decided
- PHASE-04 · `seated-wm` windows get ids and two parameters move to the fixtures; no existing test edited · messages that name a window could not be told apart; load order · decided
- PHASE-04 · VT-1's "pinned already" case is tested with the pins shown · no keyboard can be on a hidden pin · decided
- PHASE-05 · the tests are a Sonnet worker's, the source (about 30 lines) the sub-orchestrator's · a brief cost more than the code; different hands kept · decided
- PHASE-05 · `*tiled-selections*` moved to the fixtures, not counted as a test edit under EX-10 · read when `t/pads.lisp` compiles; text unchanged · decided
- PHASE-05 · the review went to a Sonnet worker · pi's provider refused every request (402, no balance) · decided
- PHASE-05 · the docstring of `pick-send-panel` corrected with the picker · it repeated the hint the phase removes · decided
- PHASE-06 · `docs/contexts.md` gained a `send-to-pad` row and a short paragraph on floats, beyond EX-1 · the `carry-to-pad` row refers to it · decided
- PHASE-06 · parked `in_progress` on EX-4 and VH-1 · the user promotes and checks · deferred to the user
