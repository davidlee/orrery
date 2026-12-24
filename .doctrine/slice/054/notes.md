# Notes SL-054: Input reaches the right window: focus, presses and the switcher after a transition

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Sufficiency: what to challenge before drafting (2026-12-24)

**Superseded** by the assessment below and by the decisions; kept as history.

The user has **not** accepted sufficiency. They asked for a fresh agent to assess it
critically. These are the weak points the outgoing agent knows of; assume there are
others. "Told" marks what the user was told more firmly than the evidence allows.

1. **DEC-470 may be wider than what was asked.** The user agreed to a *folded strip*
   in a float, or the bar of a float minimised to it. The record says "a floating
   container's bar". DEC-376 gives a title or a tab in a floating container to that
   window alone, so the wide reading contradicts it. Not probed: a swap press on such a
   tab or title; a resize press on a folded strip in an open float (what grows?).
2. **DEC-472 has no mechanism.** `keyboard-focus` is a reader and cannot record. Which
   transitions write the fallback (hiding a layer, minimising the last window, a
   detach, a context switch), and how does it stay clear of `forget-active-cell`, which
   returns an overlay with no history to the base, and of DEC-083 (a history write voids
   the selection)? "Active window" is undefined for a second seat, and when every window
   is minimised. `cell-window` (`src/model/display.lisp:196`) looks close; pi's reading,
   not tried.
3. **DEC-363 against the user's 2026-12-16 ruling in IMP-174** ("leave it as it is").
   DEC-363 is later and its text is plain; the user confirmed it on 2026-12-24. Not
   probed: `unpin`, `move-window`, and a second seat's preview ended by the first seat.
4. **DEC-463's edges.** Does a command with no target still end the switch?
   `focus-sibling` returns early on a plain float and leaves it up, and
   `t/commands.lisp:2797` requires that. Undecided for `toggle-pinned-focus`,
   `restore-last` and the reach commands.
5. **DEC-474 says the arrow "passes over" the strip.** The user was asked only whether
   focus stays on A. With another window beyond the strip, the two differ. Today's code
   passes over.
6. **inq-6 (ISS-041): "harmless" is inference. Told.** `keyboard-window-after`
   (`src/wm/seat.lisp`) says a `clear_focus` takes the keyboard from a non-exclusive
   layer surface. Look for a path that forgets the sent focus with an empty context while
   a launcher holds the keyboard: an unlock (`src/river/river.lisp:76`) is one candidate.
7. **inq-6 and inq-7 are proposals.** The user saw both, did not object, and did not
   plainly accept them.
8. **ISS-055's one-seat claim rests on 5 of 15 mismatches.** The other ten were not
   looked at. The second-seat comparison used the press *rule*, as orrery drops a second
   seat's presses on chrome.
9. **ISS-050 has two more zoom readers.** `grab-bar` reads the stored plan's zooms as
   `drag-start-site` does; `install-drag` asks `display-plan`. Neither was probed with a
   closing float.
10. **Evidence limits.** Probes are over hand-built fixtures; nothing was tried live.
    Rows without a tick in `research/research.md` are pi's and unchecked.
11. **Is it one slice?** Five mechanisms share a theme, not code. Challenge whether it
    should split, for example into focus (ISS-041, ISS-051), presses (ISS-050, ISS-056)
    and the switcher (IMP-090, IMP-172, IMP-174, ISS-055).

## Sufficiency assessment (2026-12-24, second agent)

Verdict: not sufficient when assessed. The four rulings, inq-6 and inq-7 are since settled;
the user accepted sufficiency and the governance list on 2026-12-24.
Probes `suff*.lisp` and in-memory prototypes `fix*.lisp` are in
`.doctrine/state/slice/054/probes/` (gitignored); `suite.lisp` runs the unit suite over one.

Needs a ruling, one at a time:

1. **Ruled 2026-12-24: end first, measure from the committed focus (DEC-463 amended).**
   DEC-463, which window a command measures from. Preview b, committed a, tiles a b c d:
   `focus-next` gives c from the preview, b if the switch ends first. `focus-previous`,
   `focus-last` and `focus :right` differ too. Same ruling settles a command with no target
   (today the switch stays up).
2. **Ruled 2026-12-24: selection-mode stays up, as today (DEC-463 amended).**
   DEC-463 and selection-mode. `:selecting` is a gesture and the mode falls through, so
   "as a click does" makes Super+End, Super+Home and Super+Shift+l leave selection-mode.
   Today only `focus-sibling` does. DEC-463's "only through the control socket or a
   second seat" is wrong for this case.
3. **Ruled 2026-12-24: the whole float; reason corrected (DEC-470 amended).**
   DEC-470's premise is false. A plain press on a folded strip nested in a float takes
   that group alone, not the whole float (probed). Swap on a tab or title in a float
   already takes the whole float.
4. **Ruled 2026-12-24: edges from the float's own outline (DEC-470 amended).**
   DEC-470, resize on a folded strip in an open float. The existing edge rule reads the
   hidden windows' zero-height rects: at the bottom strip it moves the float's top, or an
   inner top edge, by which window is picked.

Settled by probe, for the design:

- DEC-472: one step before `arrange` ("no keyboard window: focus `cell-window` of the
  presented cell") covers hiding a pad, minimising the only remembered window and entering
  an unvisited context, for both seats. All minimised stays none. Six unit tests change; one is
  `a-window-maximised-and-pinned-leaves-the-base-unzoomed`, to look at in design.
- inq-6, **ruled 2026-12-24 (DEC-478)**: "harmless" was wrong in one path. Launcher up over an empty context, lock, unlock:
  a clear is sent, and river (`Seat.zig` manageFinish) then takes the keyboard from the
  launcher. Skipping the clear when `keyboard-window` is NIL avoids it (`fix041b.lisp`); the
  rows left failing name ISS-041, plus one redundant clear after an unlock.
- inq-7, **ruled 2026-12-24 (DEC-479)**: passing over works both ways round; `step-switch` needs the WM as an argument.
- DEC-363: `unpin` and `move-window` behave as `pin` does, for one seat and for a second
  seat's preview. `toggle-floating` ends only the commanding seat's switch, but it does not
  change cell, so DEC-363 does not ask more.
- DEC-474: passing over a covered strip reaches the window beyond (probed). With the press rule
  in place the second seat's 76 mismatches become 0. Of the one-seat 15, 14 are covered
  strips; one is a tab group with every window minimised, which a press restores and an
  arrow skips (DEC-328).
- ISS-050 concerns a maximised float only. Under a fullscreen one the stored plan hides
  every tile, so no tile was on screen and a press rightly does nothing (`suff5.lisp`). `grab-bar`: river names what
  is on screen, so a bar under the zoom is probably not reachable (inferred).
- One slice is fine; the five mechanisms are separate phases.

Not tested: a real river, or a live session.

## Drafting findings (2026-12-24, third agent)

No design section is declared yet. Drafts: `.doctrine/state/slice/054/draft/sec-01..07.md`
(gitignored); prototypes `draft*.lisp` beside the probes, each run against the unit suite.

- DEC-472, **ruled: the fallback joins the history last** (record amended). First place is
  why `a-window-maximised-and-pinned-leaves-the-base-unzoomed` broke: the old window did not
  get the keyboard back. Last, and as a step of `manage` before `arrange` rather than inside
  it, one existing test changes, not six (`draft051.lisp`).
- DEC-363: `with-pad-departures` run for any overlay, the pins too, ends the switch for `pin`,
  `unpin` and `move-window`, pins shown or hidden, one seat or two
  (`draft363-membership.lisp`). Five tests pin the opposite. One is
  `a-covered-step-resolves-again-when-uncovered`: a reach step whose window a move into the
  pins covers now ends, as it does under a pad. Read from DEC-363's third point; not put to
  the user.
- DEC-470: `drop-site` already finds the strip; a thin reader over it serves the press, and
  `hit-tile` stays as it is. Swap needs no more. Resize takes `grid-edges` over the float's
  outline, so a corner of the outline moves two edges. A minimised group nested in an open
  float still resizes the float. (`draft470.lisp`, `draft470-float-edges.lisp`)
- DEC-479: `switch-step` with a predicate; with no WM every candidate is accepted, or eleven
  tests that step without one break (`draft172.lisp`).
- DEC-474: `strip-focus-window` can go; `sibling-step` passes the suite on `subject-window`
  (`draft055.lisp`).
- DEC-463: ending only a pending switch or step first covers all the focus commands
  (`draft463.lisp`); two tests change.
- ISS-041 on river: `empty-context-takes-the-keyboard` is the model for the integration test.

Not tested: a real river; the drafts' code samples are not compiled except `float-edges`.

## Drafting done (2026-12-24, fourth agent)

`design.md` holds seven sections. It replaces the drafts, which it corrects in these points:

- `subject-window` stays in `src/model/neighbour.lisp`; only `strip-focus-window` goes.
- `toggle-floating` on a pin or a pad's window does change its cell, through
  `move-window-to-context`, so the departure rule covers it.
- ADR-006 rolls back a command that fails, not one that is refused.
- Dropping a removed window's zoom in `plan-without` also reaches the composed display and drops.
- Every float minimised to its bar shows a strip, for tabbed, accordion, share-h and share-v (probed).

All prototypes loaded together, on a fresh load and not a saved core: 4774 unit tests, ten
fail, and they are the ten section 7 lists. The eleventh, for `strip-focus-window`, goes with
its function. A saved core fails some proxy tests by itself: river's interface versions
are foreign memory and do not survive the save.

## Planning (2026-12-24, fifth agent)

- Each prototype group run alone over the unit suite, fresh load, 4774 tests: sent focus 3
  failures, fallback 2, press 0, arrow 0, gesture 7. Together the design's twelve, no overlap.
  The groups: `fix041b`+`fix041c`; `draft051` with RV-305 F-3 and `fix-rv305-f3b`; `fix050a`,
  `draft470`, `draft470-float-edges` with F-2; `draft055`, `draft055-neighbour`; `draft172`,
  `draft463`, `draft363-membership` with F-5.
- Plan review, kept off a review ledger as every finding was minor. A pi reader checked the
  plan against the design: four minor points on proof and wording, all taken. A second, on
  sequencing, ran out of context with no answer; the planner checked load order, callers and
  test names by hand instead, which is not an independent review.

- Workspace `.worktrees/sl-054` made on eedcf299, the state directory copied in. PHASE-01/EN-1
  met. EN-2 in part: `nix develop -c just gate` there is green (31148 checks);
  `just integration` is not run yet and is the first step of PHASE-01. From here SL-054's
  doctrine writes happen in the workspace, with `-p .` where the verb takes it.

## Implementation run

Seat: `/super-orchestrator` (postal `orrery.98`), started 2026-12-24. Read this before starting a phase.

- **Where.** jj workspace `sl-054`, `W=/home/david/dev/orrery/.worktrees/sl-054`. Every edit, build and doctrine command of this slice names `W` explicitly, because a session's working directory may be another slice's tree: check `pwd`, and never write to `.worktrees/sl-053` or the default checkout.
  - `jj -R $W …`, with paths as `'root:src/wm/seat.lisp'`; `doctrine … -p $W`; absolute paths for reads and edits.
  - `nix develop $W -c just -f $W/justfile gate` (also `integration`, `perturb`, `check-config`). The inherited shell is stale and its `CL_SOURCE_REGISTRY` names the default checkout, so a bare `sbcl` tests the wrong source; `just` sets it.
- **Workers (user ruling).** Anthropic subagents, not pi. No quotient runs.
- **Version control is jj**, never git for writes. Commit by path: `jj -R $W commit <paths> -m …`. Do not move `main` or `stable`, promote, push or rebase. `.doctrine` commits are separate from code commits.
- **River lock, agreed with SL-053 (postal `orrery.94`).** Every run that starts a river (integration, perturb, check-config, a single headless test) goes under
  `flock -w 540 /run/user/1000/orrery-river.lock <command>`. Exit 1 with no output means busy: try again. `just gate` stays outside it. One SL-053 run may still finish without the lock: until no other headless river is seen running, look before starting one. Never stop a process this slice did not start; the user's own session is a river too.
- **Baseline.** gate green on bd0e06ef (31149 checks). Integration green on 045e93a2, before any code (PHASE-01/EN-2): 220 tests, 1637 checks, 16.2 s.
- **New doctrine ids (user ruling).** Backlog items and other new records are created in the default checkout so that ids do not collide at the merge. Only the seat does this: leave the item's title and text in the Autonomy log.
- **SL-053 runs in parallel.** It adds a `project-host` slot in the `wm` class of `src/wm/wm.lisp`, exports in `src/packages.lisp`, and moves helpers of `t/ticker.lisp` and `t/session-script.lisp` into `t/fixtures/`; it also edits `t/headless.lisp` and `t/fixtures/{wm,restart,stand-ins,subscribers}.lisp`. It does not touch `manage`, and `src/commands/commands.lisp` is unchanged so far. Keep edits to these small and do not reformat or move code.
- **Boundaries.** This workspace has its own `.doctrine/state/slice/054/boundaries.toml`, so that phase commands do not write the default checkout's. Check that after completing a phase.
- **Never** reload or restart the live session, edit the user's config, or run a nested session on the user's desktop.

### PHASE-01, done (2026-12-24)

Commit c67e295c. Boundary 066e9cdd..c67e295c.

- **Red, unit:** 19 checks failed, all in the three tests below. `nothing-is-cleared-when-no-window-has-the-keyboard`
  passed before the fix: it pins behaviour that holds today.
- **Red, on river (EX-5):** `a-refocused-window-loses-the-keyboard-to-an-empty-context`, run before the fix, failed: the
  hidden window got the text ("a", "b", "c"). So ISS-041 is a real defect on river, no longer an inference; the test stays.
- **Existing tests changed (EX-4):** the three listed. In `the-keyboard-follows-focus-and-contexts` two rows; in
  `the-keyboard-follows-layer-surfaces-and-the-lock` two rows, one of them the clear after an unlock.
  `empty-context-takes-the-keyboard` keeps its checks; its body moved into a function the new test shares.
- **Green:** gate 31168 checks, lint 0 warnings; integration 221 tests, 1646 checks.
- The clear after an unlock is sent only when that sequence completes. When it ends early, river applies the `clear_focus`
  it held, no window has the keyboard, and there is nothing left to clear (`:sends-clear :when-complete` in the table).

### PHASE-02, done (2026-12-24)

Commit c4779f0d. Boundary 6deee2f6..c4779f0d.

- **Red, unit:** 12 checks failed, all in the four new tests. Rows that passed already are marked "holds today" in the tests:
  every window minimised, an empty context, only a pin and a pad left, a removed seat's history, a tile focused before the float.
- **Existing tests changed (EX-6):** the two listed. `another-layer-answers-an-open-window` expects f and p, drawn on top, where it
  had h and r, stored last. In `the-keyboard-follows-the-primary-seat-when-it-changes` the next seat now has a fallback, so
  a sequence that ends early leaves the keyboard on a.
- **Green:** gate 31190 checks, lint 0 warnings; integration, not asked of this phase, 221 tests, 1646 checks.
- No forward `declaim` was needed: the lint reports none of the calls to later files.

### PHASE-03, done (2026-12-24)

Commit 73fda353. Boundary 8011a172..73fda353.

- **Red, unit** (`runs/p03-red-unit.log`): the maximised closing float, the swap, the resize and the closed caption window on a strip, and
  `plan-without`'s zoom all failed for the defect. The two `press-site-` tests and the `float-edges-` test failed only because the functions
  did not exist. `a-press-as-a-fullscreen-float-closes-does-nothing` passed before: it pins behaviour that holds today.
- **Existing tests changed (EX-6):** none; the diff of `t/` only adds lines.
- **Green:** gate 31225 checks, lint 0 warnings; integration 221 tests, 1646 checks.
- `docs/pointer.md` also had two cells wrong or empty for a plain MouseLeft on a strip in a float; both now follow DEC-470's first amendment.

### PHASE-04, done (2026-12-24)

Commit acc7c410. Its boundary starts at e2f738d7, the fix to `grab-ready-wm`'s docstring.

- **Red, unit** (`runs/p04-red-unit-corrected.log`): 4 checks failed, all in `an-arrow-onto-a-strip-follows-the-pressing-seats-history`. The test read the
  folded group before minimising in its first red run (`p04-red-unit.log`), so one check there failed for the wrong reason; the corrected
  test was run again over the old source. `an-arrow-passes-over-a-covered-strip` passed before: it pins behaviour that holds today.
- **Existing tests changed (EX-4):** none but the retired function's own, removed. One comment in `t/drag-session.lisp` was corrected.
- **Green:** gate 31227 checks, lint 0 warnings. The count differs by one or two between runs of the same tree: a ticker test makes as many checks as it sees ticks (inferred from the logs).

### PHASE-05, done (2026-12-24)

Commit 670f2ebe. Boundary e1753575..670f2ebe.

- **Red, unit** (`runs/p05-red-unit-final.log`, the final tests over the source before the change): 235 checks failed, all in the new tests and the changed
  ones below. Passed before, and named so in the tests: selection-mode, a preview of another window, `focus-sibling` with a tile previewed (three rows), and
  `unpinning-from-hidden-pins-keeps-the-preview-of-the-same-windows-tile`.
- **What the gesture table cannot show:** in the no-target rows of `focus-last`, `focus-other-layer` and `toggle-pinned-focus` the preview has no target either, so
  they show only that the gesture ends. The other rows check that the preview would have given another answer.
- **Existing tests changed (EX-6), the seven and no other:**
  - `a-sibling-step-while-the-switcher-previews-a-float-…`, now `…-ends-the-switch-and-steps`
  - `focus-other-layer-while-the-switcher-previews-a-float-…`, now `…-ends-the-switch-and-moves`
  - `pinning-a-previewed-window-into-shown-pins-…`, now `…-ends-the-preview`
  - `a-window-pinned-while-it-is-the-candidate-…`, now `…-is-the-next-switchs-as-a-pin-both-cells`
  - `a-move-between-contexts-keeps-a-pending-candidate-still-shown-both-cells`, now `a-candidate-moved-into-the-pins-ends-the-switch-and-is-offered-by-the-next-both-cells`
  - `cancelling-a-switch-restores-the-earlier-focus-both-cells`: only its setup, a new switch after the pin
  - `a-covered-step-resolves-again-when-uncovered`: starts on a window the pins already cover
  - The tests of `t/pads.lisp` named after the macro are renamed with it.
- **Closing runs (EX-8), all on 670f2ebe:** `just gate` 31770 checks, lint 0 warnings; `just integration` 221 tests, 1646 checks; `just perturb` "all: pass";
  `just check-config` runs clean against the user's config. Logs `runs/p05-*.log`.
- **Landing (EX-9):** `main` is at 2928d4bf, which holds SL-053's plan and none of its code. So SL-053 lands second: it rebases onto main once this slice is there,
  and repeats the gate, the integration run and the perturbation run on the result.

## Autonomy log

- PHASE-01: `empty-context-takes-the-keyboard` was refactored, not on EX-4's list: the new river test shares its body, and its checks are unchanged. Tier: decide.
- PHASE-01: `doctrine slice verify-vt` prints "keyword present" for tests not written yet (UNATTRIBUTABLE); a phase's keywords count only once it says PASS. Tier: note.
- PHASE-02: integration run as well, since `manage` changed. Tier: decide.
- PHASE-02: deferred, for a backlog item (chore). Title: "The test fixture drawn-floats shares its name with the model's". Text: `drawn-floats` in `t/fixtures/plans.lisp` answers the windows a plan draws as floats; `orrery.model`'s `drawn-floats` (`src/model/chrome.lisp`) answers the floats' items, containers included. A test that calls it gets the fixture. Rename the fixture, for example to `drawn-float-windows`. Tier: defer. Seat: minted as CHR-055 in the default checkout.
- PHASE-02: deferred, for a backlog item (chore). Title: "The unit suite runs over its 5 s budget". Text: `just gate` in `.worktrees/sl-054` reports 10.6 s, the same after PHASE-01 and PHASE-02, and 10.5 s with only PHASE-01's tests added. The time before the slice was not measured, nor the load on the machine. `scripts/time-tests.lisp` finds the slow tests. Tier: defer. Seat: no new item. CHR-027 covers it and records 10.4 s on 2026-12-23, before this slice.
- PHASE-03: `site-drag` takes the strip as `&optional`, since an existing test calls it with five arguments. Tier: decide.
- PHASE-03: the tiled strip of VT-2 is a folded container's, not a window's, so that the test covers the layer condition of `press-site`. Tier: decide.
- PHASE-03: two cells of the drag table in `docs/pointer.md` corrected for a plain press on a strip in a float. Tier: decide.
- PHASE-03: deferred, for a backlog item (issue). Title: "A resize press on a folded window's strip in a float takes an edge inside the float". Text: in a float `(accordion () e c d)` with e open, a resize pressed on d's strip along the bottom gets d's `:top` edge, owned by the accordion, from `grow-edges`, because d is folded to no height (probed as a pure function; what the drag then does was not followed). On a folded container's strip the press moves the float's own edge (DEC-470). SL-054's design leaves a window's strip to `hit-tile` on purpose; whether it should follow the container's rule is a decision. Tier: defer. Seat: minted as ISS-077 in the default checkout.
- PHASE-03: deferred, for a backlog item (chore). Title: "grab-ready-wm's docstring gives the focus order the wrong way round". Text: `grab-ready-wm` in `t/fixtures/drags.lisp` says FOCUS is most recent first; it passes it to `make-test-wm`, which takes the most recent last, as `pinned-grab-wm` says. Tier: defer. Seat: no item; a one-line fix, made before PHASE-04 in its own commit.
- PHASE-04: VT-3 names `a-sibling-step-passes-a-minimised-window` in `t/commands.lisp`, which steps onto a container, in place of `t/selection.lisp`: that file is rightly unedited, so `verify-vt` could not attribute it. The tests of both files pass unedited. Tier: decide.
- PHASE-04: deferred, for a backlog item (chore). Title: "recent-window has no caller left in src". Text: since `sibling-step` asks `subject-window`, `recent-window` (`src/model/plan.lisp`) is used only by its export and its tests in `t/plan.lisp`. Remove all three. SL-054's PHASE-04 allowed no other test to change. SL-054's design sec-5 cites it as a forward call from `selection.lisp`, which no longer holds. Tier: defer. Seat: minted as CHR-056 in the default checkout.
- PHASE-05: a gesture that previews a window's tile is kept when `unpin` takes that window out of the hidden pins: the previewed tile stays where it was, which is the design's rule. EX-5's "with the pins shown or hidden" is read so for `unpin`, and a test pins it. Tier: decide.
- PHASE-05: two tests beyond the plan, that one and `a-move-into-the-pins-that-covers-a-steps-window-ends-the-step`, which keeps the setup the covered-step test gave up. Tier: decide.
- PHASE-05: deferred, for a backlog item (chore). Title: "docs/keys.md does not describe the reach commands". Text: the `reach-left` … commands (DEC-362, shipped on Super+Alt+arrow) appear in `docs/keys.md` only in the sentence SL-054 added on focus commands during a preview. Add them to the table of focus commands, with what a release and a cancel do. Tier: defer. Seat: minted as CHR-057 in the default checkout.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-24 · audit done, in the default checkout · dcbcde1b

### Produced
- `design.md`; design-target selectors
- scope and eight reproductions; probes in `.doctrine/state/slice/054/probes/`
- minted: DEC-463 — focus commands and a pending switch; DEC-470 — presses on a
  floating bar; DEC-472 — fallback window recorded; DEC-474 — arrows and higher layers
- minted: DEC-478 — when a clear is sent; DEC-479 — a switcher step passes over hidden windows
- amended: DEC-250 — its one exception; DEC-463, DEC-470 — four rulings
- probes `suff*.lisp`, prototype fixes `fix*.lisp`, beside the reproductions
- amended: DEC-472 — the fallback joins the history last
- prototypes `draft*.lisp` and section drafts, in `.doctrine/state/slice/054/`
- minted: IMP-236 — selecting a layer with only minimised windows (out of scope)
- extended: IDE-020 — linger, how long a window had the keyboard
- corrected by probe: ISS-055, ISS-056, IMP-174
- opened: RV-305 — adversarial review of the design
- `draft-all.lisp` loads every prototype, beside the probes
- **ruled 2026-12-24:** a reach step ends when a move into the pins covers its window
  (DEC-363 and DEC-284, applied to the pins)

- amended: DEC-478 — a focus request river still holds for a window counts too (RV-305 F-1)
- RV-305 F-1 to F-5 answered: `probe-rv305-f1.lisp`, `probe-rv305.lisp`; repairs in
  `fix-rv305.lisp` then `fix-rv305-f3b.lisp`, loaded after `draft-all.lisp`. The unit suite over both: 12 failures,
  all listed in design section 7

- opened: RV-306 — audit; its Reconciliation Brief is reconcile's input
- minted in the run: ISS-077, CHR-055, CHR-056, CHR-057

### Further review pass
Written after RV-305 concluded on 2026-12-24. None proposed. The design changed after the pass opened only
by the repairs to its five findings, and the reviewer checked each against its own fixture. A
further pass would probe two things: river's real behaviour at an unlock with a held focus
request (read in `Seat.zig`, not run), which the integration run is better placed to show; and
the fallback in a context with no plan yet, where stored order is a stated limit.

### Learned
- a fallback probe needs a `manage` before the change: without a plan there is no drawn order
- a test that holds a container across `minimise-in` asks about the old tree: read it afterwards
- a green gate does not show zero warnings: lint runs on the cache the tests warmed (ISS-040). Run
  `just lint` with an empty `XDG_CACHE_HOME`; `context.lisp`'s two are the known ones

### Open
- ISS-055's reproduction errored when rerun; its result is the third agent's
- SPEC-003, SPEC-006, REQ-050, REQ-066, DEC-008, DEC-250, DEC-263, DEC-284 — for reconcile, as RV-306
  lists. DEC-129 was checked and needs nothing
