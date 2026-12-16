# Notes SL-037: Camera animation: ease the scrolling camera through a pure motion layer

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Drafting

The leads read from the code on 2026-12-16 are answered in the design: what
render records (sec-2, sec-4), the shift and the single tier reader (sec-3), the
drag paths (sec-5), the ticker's loop and lifecycle (sec-6).

- The model part (`strip-after`, `frame-plan`) was run against the real model
  code as a throwaway prototype; sec-2 and sec-8 quote its numbers.
- Two pi surveys fed sec-3, sec-4 and sec-8: readers of the tiers, chrome redraws
  under a shift, and existing tests at risk. By reading only; no suite was run.
- `t/fixtures/plans.lisp` defines `strip-plan`, so the new record is
  `drawn-strip`: a `strip` struct would clash with it.

The `design-accepted` act recorded before any design existed went stale when the
first section was declared. The user accepted all eight sections on 2026-12-16, and
the design locked at revision 65.

### For review

Drafter's choices, not covered by the user's decisions:

- sec-4: motion state is a record on the WM, replaced by each render, not a slot
  of the cell.
- sec-3: `cell-tiers` reads the frame plan for every reader, `arrange` included.
- sec-2: a motion is live while its offset is not 0, so it ends when the offset
  rounds to 0, a little before its duration is over.
- sec-6: the ticker's first request goes out at once, at the cost of one nearly
  motionless frame per slide.
- sec-6: the saver and the subscribers move to a shared `make-reporting-thread`.

The whole design has been run as a throwaway patch over f949d561
(`research/raw/rv213-prototype-3.patch`, gitignored; the cases in
`rv213-codex-cases.lisp` and `rv213-same-sequence.lisp`). Both suites passed with
the slide on by default. On a headless river 12 slides ticked every 16 to 17 ms,
rested at about 168 ms, and sent nothing after; the thread ended at `stop`. The
patch leaves out `make-reporting-thread`, the `settle-drags` change and the wording
of the warning. Not run: a ticker failing on a live river.
The same patch applies to main at c7ef5cfc, and both suites pass there too.

Checked in river's source (`WindowManager.zig`, `Seat.zig`, dba7e0e): a render
follows every manage before the next one, and river holds input back during a
sequence, then hit-tests it against the scene just rendered. So a press is read
at the offset it was made at.

### Would another review pass help?

No further pass on the design is proposed. The last one (RV-213, Codex) ended with
all 18 findings verified and none new, and the design has been run, not only read.
Only sec-8's test wording changed after it, for STD-004 and STD-005.

What is left shows better in code than in the text, so phase reviews should probe:

- a ticker that fails, or a WM thread that cannot start, on a live river;
- `make-reporting-thread` and the `settle-drags` change, which no prototype has;
- tests that scroll a strip on river and then assume it is at rest:
  `in-wm-settled` can return between two ticks;
- how the slide looks and feels, which only the user can judge.

## Planning

- **Tell the user when PHASE-04 ends:** until PHASE-05 is complete, a strip whose
  root sets `:duration` by hand can drop a swap on the wrong tile (RV-221 F-2,
  tolerated). The default is 0 until PHASE-05/EX-10.
- A Codex probe in a scratch copy reproduced that fault with the prototype less its
  drag rules; both suites passed over it, so no existing test would notice.
- PHASE-03's start failures can be tested without a compositor, by stubbing the
  display operations (probed by Codex). `t/fixtures/running-wm.lisp` bypasses `start`.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-16, for charters A to E (PHASE-01 to PHASE-06). Operating sketch:
`orchestration.md`. Main copy, jj workspace `default`, from `46dd763e`.

- **User rulings** (2026-12-16): the sketch is agreed: five charters; one Codex checkpoint (`gpt-6.2-sol`) before
  PHASE-05/EX-10; one Opus review of PHASE-03's thread code. Push the user one line when PHASE-04 ends. Never promote;
  never edit `~/.config/orrery`. If the river test shows that the ticker's requests bring no frames, stop and tell the
  user. Stop before audit, with PHASE-06 in progress and VH-1 open.
- **Host gate** (authoritative): `nix develop -c just gate`. Baseline 19422/19422, lint 0 warnings.
  `nix develop -c just integration`: 186 tests, 1217 checks. Send output to a file and read the exit code.
- **pi forms** (probed): `implement` writes the tree and `just test` exits 0 there with the host's count, so no
  sandbox-only test failures. `judgement` is read-only. Both have sbcl, just, rg, jj, doctrine; `implement` also has
  river, foot, jq, socat, shellcheck, cmp; neither has nix.
- **pi lint: run it twice.** The sandbox starts every run with an empty fasl cache, so a run's first `just lint` exits 1
  with 2 or 3 warnings (ISS-040: `context-cell`, `destroy-proxy`) and the second exits 0. Only the second counts. Every
  `implement` brief says so, or the worker tries to mend them.
- **Policy caps**: 280k context, 900 s, $1 a run.
- **Env**: background tasks enabled; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset; session in auto mode. Codex models
  listed 2026-12-16: `gpt-6.2-sol` is current for its tier.
- **Other writers**: sessions on SL-026 and SL-036 hold uncommitted `.doctrine` files here. None had changed `src` or
  `t` at the start.
- **Operator inputs**: none needed.

## Review passes

### PHASE-01 (charter A, 2026-12-16)

Commits `004a46a0` (camera, frame plan), `e15a55ee` (settings), `859a2ae6` (motion layer). Gate 19579, lint 0; integration 1217. RV-225: nine
findings, four fixed, five tolerated. SL-036's `.doctrine` commits lie between the second and the third, and in the recorded range.

| pass | who | cost | outcome |
|---|---|---|---|
| red: cameras, frame plan, settings | pi `implement` | $0.05 | right first time; 8 tests, each red for its own reason; one repeated shift folded |
| red: the motion layer | pi `implement` | $0.12 | every number right; 396 lines, rewritten by hand to 240 |
| green | sub-orchestrator | | smaller than a brief; green at the first run |
| oracle per clause and quote | pi `judgement` | $0.05 | three gaps that mattered: settings never varied, a live slide ended by offset 0, bad settings with nothing held |
| review of the diff | pi `judgement` | $0.13 | the same first gap; `strip-after` signalled for a plan with no tree |

Controls, each in a copy of the tree, all caught:

| broken | caught by |
|---|---|
| the offset's sign turned | `offset-camera-shows-a-rect-its-offset-to-the-right` and nine more |
| floats moved too | `a-frame-plan-leaves-floats-and-their-titles` |
| `camera-then` without the plan's own camera | `a-frame-plan-records-the-camera-its-tiles-are-seen-from` |
| containers, or bars, left where they are | `a-frame-plan-draws-the-tiles-its-offset-to-the-right` |
| a retarget without the offset last drawn | `a-retarget-starts-from-where-the-held-window-was-drawn` |
| the old history | `the-held-window-comes-from-the-new-history` |
| an inactive tab held: in either plan, in both | `an-inactive-tab-is-not-the-held-window` |
| only the focused window can be held | `opening-a-window-eases-from-the-window-that-had-the-focus` |
| an unchanged camera drops the motion | `an-edit-that-keeps-the-camera-keeps-the-slide` and seven more |
| a motion kept when every tile is replaced | `replacing-every-tile-drops-the-slide` |
| a motion kept when the held window stays in place | `a-scroll-that-leaves-the-held-window-in-place-ends-the-slide` |
| a setting reported: though nothing moves; with nothing held | `closing-an-off-screen-column-starts-no-slide`; `a-strip-with-none-before-it-is-drawn-at-rest` |
| the easing always linear; the duration always 100 | `a-slide-runs-by-the-settings-its-strip-has-when-it-starts` |
| no end to a motion; an ended one kept; a late start | `motion-offset-is-the-share-of-the-distance-its-easing-leaves`; `a-slide-advances-with-the-instant-and-ends-on-the-target` |
| `next-tick` counts from now each time; never starts again | `next-tick-keeps-its-cadence-and-starts-again-after-a-pause` |
| a zoomed tile, or any rule, slides | `easing-strip-p-is-true-for-a-strip-without-a-zoomed-tile` |
| the default is 180 | `run-duration-and-run-easing-read-the-params` |

VA-1, read in the diff: `animation.lisp` reads no clock, does no I/O and names no WM; no file but `camera.lisp` adds or negates a camera's x (the `tree`
query reports it, as before); no standing expectation in `t/plan.lisp`, `t/camera.lisp` or `t/properties.lisp` is edited.

### PHASE-02 (charter A, 2026-12-16)

Commit `a5e62846`. Gate 19608, lint 0; integration 1217. RV-226: six findings, three fixed, three tolerated.

| pass | who | cost | outcome |
|---|---|---|---|
| red: four presses and drops, the drag that ends at once, `tile-drag-p` | pi `implement` | $0.07 | right first time; shortened by hand; every test seen red on the host before the filter (VA-1) |
| green | sub-orchestrator | | green at the first run |
| oracle per clause | pi `judgement` | $0.05 | found that a drop tested a closed pin only |
| review of the diff | pi `judgement` | $0.10 | a docstring that named the wrong step, a repeated helper, the closed zoomed window (F-4) |

Controls, each in a copy of the tree:

| broken | caught by |
|---|---|
| the filter out of `drag-start-site` | `a-press-on-a-closed-tile-focuses-nothing`, `a-press-on-a-closed-float-focuses-the-tile-beneath`, `a-tile-drag-pressed-through-a-closed-float-ends-in-that-sequence` |
| out of the drop's tiers above | `a-drop-on-a-closed-float-lands-on-the-tile-beneath` |
| out of the drop's own plan | `a-drop-where-a-closed-tile-overlaps-a-live-one` |
| the live checks filtered too: the tiles last drawn; the fresh plan | `a-drop-where-a-closed-tile-overlaps-a-live-one` |
| the live check's floats filtered too | none at first; now `a-drop-on-a-closed-float-lands-on-the-tile-beneath`, with a float of the drag's own cell |
| the currency check's floats filtered too | `a-press-on-a-closed-float-focuses-the-tile-beneath` |
| a closed window takes no press but hides what is beneath | the same |
| `tile-drag-p` true for a swap only; for every kind | `tile-drag-p-is-true-for-a-swap-and-a-resize-only`, and the zoom tests of `settle-drags` |

### PHASE-03 (charter B, 2026-12-16 and 17)

Commits `721ab69a` (`make-reporting-thread`), `fba62216` (`motion-instant`, `with-clock`), `0e8589e1` (`tear-down`), `a6b99f6c` (the ticker), `3f92d508` (a docstring). Gate 19688,
lint 0; integration 1217, both on the final source. RV-227: twelve findings, six fixed, six tolerated; one of those is ISS-049.

| pass | who | cost | outcome |
|---|---|---|---|
| red: the ticker, the start, the teardown | pi `implement` | $0.20 | stopped at its request limit with no answer; the draft reversed a shared list in place and did not run; rewritten by hand from the same brief, 28 checks seen red |
| green | sub-orchestrator | | green at the first run |
| oracle per clause and quote | pi `judgement` | $0.08 | four gaps that mattered: the cadence, `with-clock` with the new clock, the order of the two closes, a WM thread that fails |
| review for races | Opus `capsule-worker`, fresh, read-only | 156k tokens | one major fault, reproduced here before the repair (F-1); one untested rule (F-4); a fault of the design (F-2) |
| controls | the seat | | found that two tests hung against a runaway ticker (RV-227, the second major) |

The ticker's tests passed 20 times in a row, and 20 more beside 64 busy loops on 32 cores. No thread but the main one is alive when either suite ends (each run whole in one process).

Controls, each in a copy of the tree, bounded at 300 s, all caught:

| broken | caught by |
|---|---|
| the handoff not closed after a failure in the loop | `a-failed-ticker-closes-the-handoff`, `an-aborted-ticker-closes-the-handoff` |
| no last request | the same two, and `a-closed-handoff-ends-a-sleeping-ticker` |
| the last request unguarded; made before the close; the loop unguarded | `a-failed-ticker-closes-the-handoff` |
| the end not protected from an abort | `an-aborted-ticker-closes-the-handoff` |
| the ticker started after the WM thread | `a-session-starts-without-a-ticker`, `a-failed-start-leaves-no-ticker` |
| a ticker that cannot be made: the handoff left open; not reported | `a-session-starts-without-a-ticker` |
| no `tear-down` in a failed `start` | `a-failed-start-leaves-no-ticker` |
| any unwind of `start` tears down | `an-interrupted-start-leaves-the-connection-to-the-wm-thread` |
| the gate closed after the disconnect; after the handoff; the disconnect skipped when a release fails | `tear-down-closes-before-it-frees` |
| the teardown leaves the handoff open | the same, and three more |
| no teardown when the dispatch fails | `the-ticker-ends-with-a-wm-thread-that-fails` |
| no wait between ticks; a put ends that wait | `the-ticker-waits-a-period-between-requests`, `the-ticks-keep-their-cadence`, `a-closed-handoff-ends-a-sleeping-ticker` |
| each tick counts from the request; `with-clock` ignores the clock's name | `the-ticks-keep-their-cadence` |
| the first request a tick late; the sleep on an empty handoff has an end; a closure posted | `an-emptied-handoff-stops-the-requests` and others |
| the ticker takes the value | the same and four more |
| a closed gate does not end the loop; sent past the gate | `a-closed-gate-ends-a-ticking-ticker` |
| no report to the starter's stream | `a-failed-ticker-closes-the-handoff`, and the saver's and the subscribers' own tests, unedited |

VA-1, read in the diff: the thread shape of EX-7 exists once; `stop` and `main` do not mention the ticker; `tear-down` is the old cleanup moved whole, inner `unwind-protect` included, with `handoff-close` added after `close-gate`.

### PHASE-04 (charter C, 2026-12-16)

Commits `e18ec4da` (the readers of a plan), `67094dbc` (render moves the strip), `e3f4b4b9` (chrome and presses), `3f650a61` (tighter tests, a docstring), `b1917caa` (the river test), `ce1ac907` (a comment, after the recorded range).
Gate 20062, lint 0; integration 187 tests, 1223 checks, both on the final source. RV-228: twelve findings, seven fixed, five tolerated.

**The ticker's requests bring frames.** On a headless river, with nothing asked for after the focus change, the strip is drawn about every 17 ms and settles on its target:
a 640 px slide of 600 ms goes 1280, 1261, 1244, 1226, 1208 ... 640. The test passed 20 times in a row, and 20 more beside 64 busy loops. With the ticker's requests off it fails: nothing is
drawn after the first frame, where the strip already was.

| pass | who | cost | outcome |
|---|---|---|---|
| the fixture of `t/motion.lisp` | sub-orchestrator | | a first version used names that other test files define; 48 checks of other suites broke |
| red: the slide, its record and handoff, the layout | pi `implement` | $0.11 | right first time, 7 tests; found that directional focus cannot tell the two plans apart |
| red: at rest, the held window, the warnings | pi `implement` | $0.21 | right first time, 9 tests; shortened by hand from 240 lines to 190 |
| green, chrome and river tests | sub-orchestrator | | green at the first run |
| oracle per clause and quote, readers of a plan | pi `judgement` | $0.21 | every reader as in design section 3; five gaps closed |
| review of the diff | pi `judgement` | $0.12 | no wrong order of events found; stopped at its request limit, answered when continued |

Controls, each in a copy of the tree, all caught by the final tests ("many" is ten tests or more):

| broken | caught by |
|---|---|
| the stored plan is the frame plan; the `tree` query gives the frame's camera | `the-layout-is-the-same-during-a-slide` |
| `fresh-plan` gives a frame plan | `a-command-in-mid-slide-reads-the-layout-at-rest` |
| the step reads frame plans; the tiers give target plans; the tiers read before the step; the windows drawn at rest | many |
| a put on every render; the handoff never emptied | `a-render-at-rest-writes-nothing-to-the-handoff` |
| a fullscreen float ignored: of the own cell, the pinned one, the pad | `a-fullscreen-float-draws-the-strip-at-rest`; the first only after its check of the record |
| a maximised float counted too; a tier of floats recorded | `a-maximised-float-leaves-the-slide-running`; the second only after its check of the record |
| a closed handoff ignored | `a-closed-handoff-draws-the-strip-at-rest` |
| the record merged, not replaced | many, `a-removed-context-leaves-no-drawn-strip` among them |
| any tiled tier recorded | `a-rule-change-draws-the-strip-at-rest`, `a-tile-zoom-draws-the-strip-at-rest` |
| the warning on every render; without the value; for the first bad setting alone | `an-invalid-setting-warns-once` |
| the pinned float held | `a-pinned-float-is-not-the-held-window` |
| two readings of the clock | `a-render-reads-the-motion-clock-once` |
| the chrome drawn at rest, on every frame or on the first | `the-chrome-of-a-sliding-strip-is-moved-and-not-redrawn` |
| each frame published | `the-renders-of-a-slide-publish-nothing` |
| the ticker's requests off, on river | `a-focus-scroll-is-drawn-in-between-and-settles` |

VA-1, read in the diff and by `rg` over `src`: `plan-current-p`, the drag comparisons and the `tree` query read the stored plan or camera; directional focus and the box of a floated tile read `fresh-plan`.
Frame plans reach `render`, `wm-desired-chrome`, `pointer-tiers`, `arrange` (sizes, zooms), `settle-drags` (zooms), `focus-other-layer` and `toggle-pinned-focus` (windows, the active leaf). Nothing reads a position between `arrange`
and `render`. `advance-strips` alone writes `wm-drawn-strips`. `cell.lisp` is unchanged. The river test takes `in-wm-settled` only before the focus change.

### PHASE-05, up to EX-9 (charter D, 2026-12-17)

**PHASE-05 stays `in_progress`.** EX-10, the slide on by default, comes after the checkpoint review: `run-duration` still answers 0 when unset. `verify-vt` fails on VT-3, and on
VT-2 for one keyword, `a-strip-that-names-no-setting-slides`; both tests are EX-10's. `record-delta` is left to whoever does EX-10; its range starts at `666e03a6`.

Commit `666e03a6`. Gate 20419, lint 0; integration 187 tests, 1223 checks, both on that source. RV-229: nine findings, five fixed, four tolerated.
The checkpoint's input is ready in `.doctrine/state/slice/037/`: `checkpoint.diff` (`7d57bba5` to `666e03a6`) and `checkpoint-commits.txt`.

What ends a tile drag, whether a render saw it, and the strip in the next render. Every cell is a test row, and the next focus scroll slides after each:

| ended by | render never saw it | a render saw it |
|---|---|---|
| a release | at rest, for a swap and a resize | at rest: the drop's exchange, a last resize step, a focus scroll beside the release |
| a window opened, a window closed, a lock | at rest | at rest |
| its seat removed, the other seat scrolling, either way round | at rest | at rest |

| pass | who | cost | outcome |
|---|---|---|---|
| stubs: the slot, its export, the argument | sub-orchestrator | | |
| red: 12 tests from the criteria and the table, before the code | pi `implement` | $0.23 | stopped at its request limit with the tests in the tree, the cases right; a drop was made at x 1500 on an output 1000 wide, and a clock was set to a float |
| the tests shortened, shared checks and helpers, red again (85 checks) | sub-orchestrator | | |
| green | sub-orchestrator | | the two tests that then failed were faults of the tests |
| oracle per clause and quote | pi `judgement` | $0.13 | two gaps that mattered: how a float drag ends, which seat goes |
| review of the diff | pi `judgement` | $0.14 | by mutation: no press in a slide to the left; no wrong order of events found; stopped at its request limit, answered when continued |

Controls, each in a copy of the tree, all caught by the final tests ("one-sequence" is the tests of the table's second column):

| broken | caught by |
|---|---|
| the write in `grab-site` deleted (VA-1) | every one-sequence row, each at its own offset: `a-press-and-release-in-one-sequence-draw-at-rest`, `a-press-and-another-end-in-one-sequence-draw-at-rest`, `a-removed-seats-swap-draws-at-rest`, `a-scroll-beside-a-float-drag-eases-and-beside-a-tile-drag-does-not` |
| the write for a swap only; for a resize only | `a-press-and-release-in-one-sequence-draw-at-rest` |
| the write for a press that starts no drag | `a-tile-press-during-a-slide-focuses-and-starts-no-drag` |
| the slot cleared to nil and not to `tile-drag-running-p` | `a-scroll-from-a-resize-is-drawn-at-rest` and four more |
| the slot never cleared; cleared before it is read; not read; no strip recorded after a drag; an ended drag counts as running | one-sequence and others |
| a release, or the seat's removal, clears the slot | one-sequence; `a-removed-seats-swap-draws-at-rest` |
| a float drag sets the slot; counts as a running tile drag; sets it when a lock or a lost window ends it | `a-float-drag-leaves-the-slide-running` |
| the first seat's drag alone counts; does not count | `a-removed-seats-swap-draws-at-rest` |
| `moving-p` ignored; for a swap only; for a resize only | `a-tile-of-a-moving-strip-starts-no-drag`, `a-tile-press-during-a-slide-focuses-and-starts-no-drag` |
| `moving-p` applied to floats | `a-float-drag-leaves-the-slide-running` |
| `moving-p` for a slide to one side only | none at first; now `a-tile-press-during-a-slide-focuses-and-starts-no-drag` |
| `moving-p` true once the handoff is closed | `a-tile-drag-starts-without-a-ticker` |
| the refusal in `drag-start-site`; a press that hits the strip at rest | `a-tile-press-during-a-slide-focuses-and-starts-no-drag` |
| the pointer reads closed windows | `a-closed-window-takes-no-press-during-a-slide` and PHASE-02's tests |

Not run: the default back at 0, which goes with EX-10. Read in the diff: no drag code reads the clock or the drawn strips, apart from `cell-offset` in `grab-site`; `grab-site`, `tile-drag-running-p` and
`settle-drags` ask `tile-drag-p`; every strip in `t/motion.lisp` states `:duration` and `:easing` through `slide-params`.

## Autonomy log

- PHASE-01, decided (sub-orchestrator): the one check of the settings is `invalid-motion-params`, which answers the bad ones as a plist and nil when both are
  valid, so PHASE-04's warning can name the param and the value without a second check.
- PHASE-01, decided: `strip-after` and `easing-strip-p` take a plan of tiles (`layer-plan`) and do not look for floats; their docstrings say so.
- PHASE-01, decided: an infinite `:duration` passes the check (RV-225 F-5); the design takes any real number.
- PHASE-02, decided: `tier-with-plan`, in `display.lisp`, makes a tier over another plan, for `compose-display` and `pointer-tiers`.
- PHASE-02, decided: `drag-finish` no longer asks whether its target is closed; the target comes from a plan without closed windows.
- PHASE-02, decided: a press in the sequence where a zoomed window closes still does nothing, as before (RV-226 F-4); the design keeps the rule against drags
  under a zoom on the stored plan.
- PHASE-03, decided: `start` tears down on an `error` from `make-wm-thread` only, as the design says. An unwind with no error frees nothing, as before the slice: the WM thread may be
  running by then (RV-227 F-1).
- PHASE-03, decided: the WM thread is made by `make-wm-thread`, not by `make-reporting-thread`, so its `*error-output*` stays the global one.
- PHASE-03, decided: `send-manage-request` holds the request that `request-manage`, `post-to-manage` and the ticker each sent.
- PHASE-03, decided: the lower bound in the test of the wait allows 10 ms, one step of the coarse clock that a timed wait reads. A missing period is 16.7 ms.
- PHASE-03, deferred: ISS-049, a river that stops reading for about 5 s in mid-slide ends animation until a restart. The design gives that outcome, so no code was changed. It can happen from PHASE-04 on.
- PHASE-04, decided: a reader of plans, as `cell-tiers` takes it, is given the WM and the cell; `cell-target-plan` is `cell-plan` in that form. `display-tiers` takes keys.
- PHASE-04, decided: the warning reads the settings from the plan that `strip-after` judged, not from the cell, and names every bad one.
- PHASE-04, decided: the river test is in `t/arrangement.lisp`, since `t/headless.lisp` holds helpers and no test; VT-2's path in `plan.toml` follows.
- PHASE-04, decided: the river test's slide lasts 600 ms, so that a loaded machine still draws a frame in between.
- PHASE-04, decided: `advance-strips` is without the two lines about tile drags in the design's text; they are PHASE-05/EX-3.
- PHASE-05, decided (sub-orchestrator): `running-drags`, the running drags of a WM's seats, serves `running-swap-drag`, `tile-drag-running-p` and the guard of `grab-site`.
- PHASE-05, decided: `title-press-sent`, `drag-step-to` and `pressing` are in `t/fixtures/drags.lisp`, since two files use them (STD-003).
- PHASE-05, decided: a removed seat is tested with either seat as the one that drags; the design's rule gives both "at rest".
- PHASE-05, decided: no test of two strips on display (RV-229 F-6), since no display has two.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · plan reviewed, ready · 4ed35bf9

### Produced
- Design accepted and locked; plan in six phases with a commitment ledger.
  No source changed, so no gate was run.
- RV-213 — two pi reviews, then Codex (gpt-6.2-sol); 18 findings, all verified; concluded.
  Sec-8's tests were reworded for STD-004 and STD-005 after that
- RV-220, RV-221 — plan reviews (pi, then Codex); 14 findings, all verified; one tolerated
- DEC-337 amended: space past the strip's end during a slide is accepted (RV-213 F-2)
- DEC-339 amended: a scroll caused by releasing a tile drag is drawn at rest
- minted: ISS-046 — a swap press on a partly visible column at rest can swap on
  release; IMP-169 — refresh-rate cadence; IMP-170 — motion policy in the style

### Learned
- CHR-043 — what the wake sources cost and how even they are

### Open
- DEC-327, DEC-329, DEC-330, DEC-332, DEC-334 — the first five answers, each
  with amendment notes
- DEC-337, DEC-338, DEC-339, DEC-340, DEC-341, DEC-342 — the answers that amend
  them
- ADR-002 — its list of shared state needs a revision at reconcile (DEC-341)
- ADR-004 — the source of river requests and chrome geometry needs one too (DEC-329)
- SL-036 — touches the same code; neither slice waits for the other
