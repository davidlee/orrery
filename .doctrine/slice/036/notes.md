# Notes SL-036: Minimise: shade, fold and shelve a window without detaching it

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-17, for charters A to I (PHASE-01 to PHASE-11, up to the user's steps). Operating sketch:
`orchestration.md`. Main copy, jj workspace `default`, from `d1b970ca`.

- **User rulings** (2026-12-17): the sketch is agreed: nine charters, serial; both Codex checkpoints (`gpt-6.2-sol`); one Opus review of PHASE-08's
  cutover script; the run goes on past PHASE-08 without waiting. Never promote; never restart the user's orrery; never touch its state file, the
  real stable checkout, the `main` and `stable` bookmarks or `~/.config/orrery`. Rehearse the cutover in a clone only. Never find or stop a process by name:
  only by a pid recorded at its start. No `git stash`, `git checkout` or bare `jj commit`. Stop before audit, with PHASE-11 in progress and VH-1 and VH-2
  open, each a table of steps.
- **Pushes to the user**: the end of charter E, with the last commit that can be promoted without the upgrade; PHASE-08 committed, with the chore's id; any
  escalation or halt. The seat sends them.
- **Host gate** (authoritative): `nix develop -c just gate`. Baseline on `d1b970ca`: 20453 checks, 0 failed, lint 0 warnings.
  `nix develop -c just integration`: 187 tests, 1223 checks, 0 failed, 11.0 s. `.doctrine/state/slice/036/gate.sh LOG [RECIPE]` runs either and prints the counts.
- **pi forms** (probed): `implement` writes the tree; `just test` there gives the host's count, and `just lint` exits 0, so no sandbox-only failures. (SL-037 saw
  the first lint of a run fail on an empty cache; not seen today. Only the second lint counts.) `judgement` is read-only. Both have sbcl, just, rg, jj,
  doctrine, river, foot, jq, socat, shellcheck, cmp, python3, timeout. Neither has nix or grim: pictures are taken on the host.
- **Policy caps**: 60 requests, 280k context, 900 s, $1 a run.
- **Scripts**, in `.doctrine/state/slice/036/`: `gate.sh`, `waitrun.sh`, `controls.py`, `rv.py`, `p1-common.md` (rules for test writers), `commit.sh` (refuses to run without
  paths), `trials-pattern.sh` (a river of one's own).
- **Codex models**, listed 2026-12-17: `gpt-6.2-sol` is current for its tier; nothing listed supersedes a tier.
- **Env**: background tasks enabled; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset; session in auto mode.
- **Other writers**: `slice-026.toml` is dirty and belongs to another session, as do SL-037's records. No source file was dirty at the start. `main` and
  `stable` moved from `70b908ac` to `d1b970ca` during preflight, by another hand: the user or another session may promote at any time.
- **A rehearsal's clone** is a `git clone` with its remote removed, then `jj git init --colocate` and a stable worktree of its own. Not `cp -a`: the copied
  `.worktrees/stable/.git` still names the real repository, and `promote` would reset the real stable checkout.
- **Operator inputs**: none needed.

## Review passes

### PHASE-01 (charter A, 2026-12-17)

Commit `df27c030`. Gate 20632, lint 0; integration 1223. RV-232: nine findings, seven fixed, two tolerated.

| pass | who | cost | outcome |
|---|---|---|---|
| the mark's type, the literal, stubs and exports | sub-orchestrator | | its tests red first (5 checks) |
| red: the rest | pi `implement` | $0.18 | 14 tests, 9 red, 5 green already; two expected values wrong and one case left out, all mended by hand |
| green | sub-orchestrator | | smaller than a brief; the only failure was one of pi's wrong values |
| oracle per clause and quote | pi `judgement` | $0.06 | gaps that mattered: a tab that hides without suppressing, a group member from elsewhere, a window in a moved run |
| review of the diff | pi `judgement` | $0.14 | the same window in a run; `reitem` wrote `:off`; a dropped type check |

Controls, each in a copy of the tree, all 21 caught by the final tests:

| broken | caught by |
|---|---|
| `reitem` drops the mark; keeps zooms; writes `:off` | `an-edit-inside-a-minimised-container-keeps-its-mark`; `a-container-child-that-is-edited-loses-its-zooms-and-stays-minimised` (both others) |
| the mark not passed on at a collapse; it replaces the child's own marks | `a-collapsing-minimised-container-passes-its-mark-on` |
| the drop put in `fresh-child` | `moves-and-swaps-carry-the-minimised-mark` and two more |
| the drop for the moved container alone; for what it holds alone; zooms dropped too | `a-container-moved-to-another-context-opens-what-it-holds` |
| a moved tile, float, container, or window in a run keeps the mark | `a-window-moved-to-another-context-lands-open`; `a-container-moved-to-another-context-opens-what-it-holds` |
| `tree-set-marks` normalises; looks for a child that holds the root | `setting-a-mark-leaves-a-one-child-container-alone` |
| `suppressed-windows` without ancestors; without floats; with every float; `:off` counted | `suppressed-windows-are-the-minimised-and-those-under-a-minimised-container` |
| `:minimised` made a zoom | `a-mark-key-is-a-zoom-or-minimised-which-is-no-zoom` |
| a group drops the marks of a member from elsewhere | `a-new-group-is-open-and-its-members-keep-their-marks` |

VA-1, read in the diff: `src` writes `:minimised` in `reitem` and `normalise-child` only, and only for a child that had it. `suppressed-windows` alone decides suppression;
it subtracts `open-windows` from all the windows, and neither recurses, as `tree-windows` must not.

For later phases: a test tree takes `(:minimised ITEM-FORM)` as an item, and `tree-form`, `is-tree` and `cell-proxy-form` print it. `minimised-p` asks one child. `opened-child` opens a
child and all it holds.

### PHASE-02 (charter B, 2026-12-17)

Commits `e1a582e8` and `c1d30c5c` (one test moved). Gate 20998, lint 0; integration 1223. RV-233: nine findings, six fixed, three tolerated.

| pass | who | cost | outcome |
|---|---|---|---|
| slots, stubs, exports; the census of NIL readers | sub-orchestrator | | four to change: `recent-child`, `active-leaf`, `active-occurrence`, `accordion` |
| red 1: rules, camera | pi `implement` | $0.13 | 11 tests; every number right; one bad fixture argument |
| red 2: plan, chrome, properties | pi `implement` | $0.26 | stopped at 60 requests without an answer and without a run of its tests: rules quoted as symbols, an unexported function inside a `handler-case` that hid the error, a property that read a placement as a rect, one wrong expectation. Mended by hand |
| green | sub-orchestrator | | prepared while pi wrote the tests; no fault found by the first gate |
| oracle | pi `judgement` | $0.08 | copies and orientation untested; two open floats; a run with no bar height |
| review of the diff | pi `judgement` | $0.11 | a negative extent, an error in the design's own `bar-extent` when a bar is thinner than the border it shares; NIL readers and unmarked trees clean |

Controls, each in a copy of the tree, all 28 caught by the final tests (22 only after the review's test):

| broken | caught by |
|---|---|
| no cap; the room left out; by all the children; the room by one inset | `bar-extent-is-the-bar-and-its-room-at-most-an-equal-share`, `share-rules-give-a-minimised-child-its-bar-and-the-open-ones-the-rest`, `a-minimised-childs-bar-is-drawn-at-the-styles-bar-height` |
| a negative extent | `a-bar-with-no-room-left-is-not-drawn` |
| the fold skipped for a child the rule hid; a generic bar that stands | `a-rule-that-hides-a-minimised-child-still-gets-its-bar` |
| the generic bar as high as its slot; the container's own height ignored | `a-rule-without-the-trait-gets-a-bar-for-a-minimised-child` |
| a rule without the trait given NIL; one with it given a child | `a-rule-without-the-trait-is-given-a-child-when-nothing-is-open` |
| `run-extent` by the container's own params | `a-strips-camera-reaches-a-minimised-column-at-its-end` |
| `run-h` by the column's own width | `run-h-gives-a-minimised-column-a-bar-and-keeps-the-others-widths` |
| `recent-child` without its first, or its second, fallback | `an-open-tab-shows-before-a-minimised-group` |
| an empty group passed over | `active-child-agrees-with-reference` |
| a hidden tab not proposed a size; a minimised window proposed one | `a-hidden-tab-is-still-proposed-its-size`; `a-minimised-window-is-proposed-no-size` |
| suppressed by its own mark alone; a float's mark ignored | `a-window-is-suppressed-under-any-minimised-container` |
| a copied placement loses `suppressed-p` | `a-copy-of-a-placement-keeps-that-its-window-is-suppressed` |
| the topmost float, minimised or not; the bottommost open one | `with-no-open-tile-the-active-occurrence-is-the-topmost-open-float` |
| an accordion opens its first child; opens a lone minimised one | `an-accordion-never-opens-a-minimised-child` |
| the bar lies along the axis | `share-rules-give-a-minimised-child-its-bar-and-the-open-ones-the-rest` |
| `share-v` without `:style-params` | `the-collapses-trait-is-declared-by-every-built-in-but-master-stack` |
| `master-stack` shares by bars | `a-master-stack-still-splits-its-columns-by-weight-alone` |

VA-1, read in the diff: `bar-extent` alone holds a bar's extent (the rules through `shared-extents` and `column-extents`, the generic bar through `bar-atop`); `rule-placements` is the one place that folds for a rule
without the trait. In `t/`, the removed lines are two helpers' and one comment's: no expectation. The census of NIL readers is in the phase sheet, and the review found no other.

EN-2: the four functions of SL-037 stand as design section 3 says. No variance.

For later phases: **the interim test is `a-master-stack-still-splits-its-columns-by-weight-alone`, in `t/plan.lisp`**, and the path it holds is the local function `column` in `master-stack`; PHASE-04 deletes both. `weighted-extents` stays (`shared-extents` uses it).
`placed-along (axis rect children extents)` lays out any row or column and folds the minimised. `column-extents` gives a run's real widths, `shared-extents` a share rule's. The params of both must be `rule-call-params`. `item-entries` takes `:request` and `:suppressed` as keywords now.

### PHASE-03 (charter C, 2026-12-17)

Commit `2de94293`. Gate 21125, lint 0; integration 1223. RV-234: six findings, five fixed, one tolerated (IMP-177).

| pass | who | cost | outcome |
|---|---|---|---|
| stub, export | sub-orchestrator | | |
| red: direction, swaps, edges, drags | pi `implement` | $0.16 | 9 tests; two green already (swaps, drops). Three expected values of the brief forgot that a root is never collapsed; its resize test read one window only, so it was rewritten to read both sides of the boundary |
| green | sub-orchestrator | | prepared meanwhile; one NIL (a run that is the root) found by the first gate |
| oracle | pi `judgement` | $0.15 | the trait's guard in `owner-extent` and the root's style untested |
| review of the diff | pi `judgement` | $0.21 | the same two, and the edge across a bar's axis; code clean |

Controls, each in a copy of the tree, all 19 caught by the final tests (11, 14 and 19 only after the reviews' tests):

| broken | caught by |
|---|---|
| a minimised container entered | `a-window-passes-a-minimised-neighbour-in-one-step` |
| `entry-predecessor` among all the children, for either policy | `entry-predecessor-chooses-among-the-open-children` |
| the next sibling taken, not the nearest open one; in a strip too | `an-edge-beside-a-bar-trades-with-the-nearest-open-child`, `a-resize-beside-a-bar-follows-the-pointer` |
| a bar's own edges passed up; held across its axis; a bar widened in a strip | `a-minimised-childs-edges-do-not-move` |
| weights of all the children under `:collapses`, or of the open ones under any rule; the total by all | `an-edge-beside-a-bar-trades-with-the-nearest-open-child` |
| bars not subtracted; subtracted without the trait; at a `run-h` edge; by the wrong style, nested or root | `a-resize-beside-a-bar-follows-the-pointer` |
| `weight-sharers` on every edge | `weight-sharers-are-the-children-that-trade-weight-at-the-edge` |
| a run's edge is its last item's, bar or not | `a-run-that-ends-in-a-bar-resizes-at-its-last-open-column` |
| a drop allowed on a bar | `a-tile-cannot-be-dropped-on-a-bar` |

VA-1: the gate is green, and `check-boundary-follows` (`t/drag.lisp`) compares the two sides of the boundary, read from the plans before and after, with the pixels the pointer moved.

### PHASE-04 (charter C, 2026-12-17)

Commits `4fb0cfa4`, `ddc8ed89` (a test only). Gate 21309, lint 0; integration 1223. RV-235: seven findings, four fixed, three tolerated (one is IMP-178).

| pass | who | cost | outcome |
|---|---|---|---|
| red, three briefs: layout; steps and edits; properties | pi `implement` | $0.35 | a duplicate row with wrong values in the layout table; properties whose trials asserted nothing; the third stopped at its request limit. Mended by hand |
| green | sub-orchestrator | | prepared meanwhile, applied in one go |
| review of the diff | pi `judgement` | $0.24 | the vanished group (IMP-178), two gaps in the tests, one duplicate |
| oracle | pi `judgement` | $0.35 | the first run ended at its context limit without an answer; the second gave four gaps: one real, one for audit, two equivalent |

Controls, 31, each in a copy of the tree. 25, 29 and 31 are caught only by the reviews' tests; 05 is not caught, and is an equivalent change (only open children trade, and those of a shown column are all dealt to the same side):

| broken | caught by |
|---|---|
| placements with the master first; the side columns laid out the wrong way round | `a-master-stacks-placements-are-in-child-order-and-cover-the-rect` |
| the dealt columns read for the laid-out ones: layout, step, divider, sharers | `a-side-column-with-no-open-window-gives-up-its-width`, `a-step-in-a-column-keeps-the-columns-and-the-master`, `a-resize-in-a-side-column-follows-the-pointer` |
| a side laid out for any child; the one side shown without the other's bars | `master-stack-columns-are-those-laid-out` |
| the master is the first child, open or not | `the-first-open-child-is-the-master` and 12 more |
| `with-master` at the front, or at the index alone | `with-master-puts-the-master-back-and-keeps-it-the-first-open-child` |
| the children rebuilt master first: mirror, resize, hop, bar passed | `a-mirror-keeps-the-master-behind-a-bar`, `a-resize-keeps-the-order-of-the-children`, `a-master-stack-step-chooses-among-the-open-windows`, `a-window-passes-a-bar-in-a-column-of-a-master-stack` |
| a bar passed by its plain position, or with the columns left to change; the master not passing its bars | `a-window-passes-a-bar-in-a-column-of-a-master-stack` |
| a hop that leaves a bar alone in its column | `a-master-stack-step-chooses-among-the-open-windows` |
| arrivals placed without the bars before the master; beside the first child | `an-arrival-lands-in-the-column-it-was-sent-to` |
| the leaving child not told; its group judged without collapsing | `the-last-open-window-to-leave-the-masters-group-becomes-the-master` |
| a mirror, a refit with nothing open | `with-nothing-open-no-edit-changes-a-master-stack`, `bars-of-a-master-stack-with-nothing-open-can-be-grouped` |
| a bar's edge moves; the other column's bars subtracted | `a-bars-edges-do-not-move-in-a-master-stack`, `weight-sharers-are-the-children-that-trade-weight-at-the-edge` |
| no trait, no style params | `the-collapses-trait-is-declared-by-every-built-in` |

`verify-vt` found VT-3 short of `master-stack-columns`: the properties read it only through a fixture. The placements property now also asks that the columns laid out are those the reader answers (`ddc8ed89`).

VA-1 and EX-9: the gate is green; `rg 'cons master' src` finds one line, a count in `master-stack-refit`. No expectation for a `master-stack` without bars is edited. The lines taken out of `t/` are the interim test of PHASE-02, the `master-stack` rows and the name of the trait's test, the fixture of one property (its children are now children, not integers), and `columns-of`, refactored to share its body.

### PHASE-05 (charter D, 2026-12-17)

Commits `d6abce01` (the signatures), `1d158e83` (the shaded float). Gate 21398, lint 0; integration 1223. RV-236: eight findings, six fixed, two tolerated.

| pass | who | cost | outcome |
|---|---|---|---|
| red and green, both commits | sub-orchestrator | | 25 failures before the green, each for the behaviour that was missing |
| oracle | pi `judgement` | $0.13 | stopped at its request limit, answered when resumed: a fixture that shaded no float, the stacking's shaded floats, membership, the order of the raises |
| review of the diff | pi `judgement` | $0.16 | stopped likewise; the bar's height tested at 20 alone, one duplicate, a float too small for its client |

Controls, 21, each in a copy of the tree, all caught. 18 and 19 are caught only by the tests the reviews asked for. Ten were run again after those repairs; 01 to 03, 07 to 09, 13 to 15 and 17 were not, and their tests changed only by added or stricter assertions:

| broken | caught by |
|---|---|
| floats ordered by the filtered history | `a-shaded-float-keeps-its-place-among-the-floats` |
| the stacking left out of `plan-current-p`; not kept by the plan, or by its copies | `a-plan-is-current-for-the-stacking-its-floats-were-stacked-by`, `every-copy-of-a-plan-keeps-its-stacking`, `the-stacking-reaches-the-stored-plan-and-a-change-of-it-makes-it-stale` |
| `plan-inputs` with no stacking, or without the shaded floats | `the-stacking-reaches-the-stored-plan-and-a-change-of-it-makes-it-stale` |
| a tile's drag judged by the new history, or by the plan's history in place of its stacking | `a-tile-drag-outlives-a-change-of-the-floats-stacking` and the drags' own |
| the shaded bar not raised; its window raised; the tiers raised top to bottom | `a-shaded-floats-bar-is-raised-above-the-tiles` |
| the bar at the top of the box with titles on; higher than its box; no higher than 20; over the whole tile; the title and client kept | `a-shaded-float-is-its-title-where-the-title-was` |
| a shaded float that cannot be hit, or is hit over its box | `a-shaded-float-is-hit-on-its-bar-alone` |
| within one tier, the floats raised before the focused tile | `stack-operations-raises-a-pad-dim-item-first-in-its-tier`, `a-pad-dim-raises-after-the-pin-and-before-pad-rings-and-outline`: the pad's tests alone. RV-236's F-4 first credited the shaded float's |
| a shadow; not suppressed | `a-shaded-float-casts-no-shadow`, `a-window-is-suppressed-under-any-minimised-container` |

Not shown by any test, and equivalent today: `front-float` and `cell-plan-current-p` reading the history for the stacking. `plan-inputs` answers one list twice until PHASE-07.

### PHASE-06 (charter D, 2026-12-17)

Commit `97bc0f18`. Gate 21493, lint 0; integration 1223, in a fresh `nix develop`. `just perturb style` passes. RV-237: seven findings, four fixed, three tolerated.

| pass | who | cost | outcome |
|---|---|---|---|
| green and tests | sub-orchestrator | | prepared while PHASE-05's controls ran and applied together: **the tests were not run red before the code**; the controls stand in for that. Of the repairs, only the active tab's was seen red |
| oracle | pi `judgement` | $0.07 | one fault in the code: an active minimised tab with the pair unset; a minimised group's bar untested |
| review of the diff | pi `judgement` | $0.10 | the same gap for the group; the turn and the sides worked out and found right |

Controls, 28, each in a copy of the tree, all caught in the end. 23 was not caught at first (the base style of the test had no bar pairs). 27 and 28 are caught only by the rows the reviews asked for. 17, 18, 23, 27 and 28 ran on the committed source, the others before the last repairs:

| broken | caught by |
|---|---|
| turned the other way; not at all; before every step | `a-vertical-bar-is-the-horizontal-picture-turned`, `text-on-a-vertical-bar-starts-at-the-bottom` |
| the caller of `paint` drops the orientation | `a-vertical-items-picture-reaches-its-buffer-turned` |
| the sides not mapped, or swapped; the picture not composed lying down | `a-turned-bar-leaves-out-the-border-it-shares`, `a-vertical-bar-holds-the-picture-of-one-lying-down` |
| the orientation left out of `same-chrome-content-p` | `a-bar-that-turns-without-changing-size-is-drawn-again` |
| the request's orientation lost; a moved bar without its orientation or its mark | `a-vertical-bar-moves-with-its-tile` and others |
| a tile's, a float's, a group's bar not marked; every strip marked; no fallback; the fallbacks swapped; the tab never minimised; an active tab that keeps its colours | `a-minimised-bar-and-tab-take-the-minimised-pair-or-their-inactive-one` |
| the caption without the stacking, or its last fallback; blind to what is open; the open windows read by the stacking | `bar-caption-window-prefers-an-open-window-then-the-stacking-then-the-first`, `a-group-with-nothing-open-has-a-label-and-a-press-region`, `a-folded-containers-press-names-the-window-its-caption-comes-from` |
| the label, or the press region, by the active leaf | `a-group-with-nothing-open-has-a-label-and-a-press-region` |
| `style-with` drops the pair; the pair not checked | `style-with-changes-each-slot-and-keeps-the-rest`, `make-style-rejects-bad-bar-and-tab-colours` |

The look on a live river is not checked: VA-1 leaves it to PHASE-07.

### PHASE-07 (charter E, 2026-12-17)

Commits `4fe3a8ef` (EX-1 to EX-4) and `678bec31` (EX-5 to EX-8). Gate 21722, lint 0; integration 1223, in a fresh `nix develop`. `just perturb style` passes. RV-238: nine findings, four fixed, five tolerated.
**`678bec31` is the last source commit that can be promoted without the upgrade step**: PHASE-08 changes the saved format.

| pass | who | cost | outcome |
|---|---|---|---|
| census, tests, green, both commits | sub-orchestrator | | written by hand: the briefs would have cost more. 84 checks red before the first green, 18 before the second |
| oracle | pi `judgement` | $0.06 | three gaps that mattered: the mark and nothing else, an entered context, two seats told apart in the tier readers |
| review of the diff | pi `judgement` | $0.05 | the interim of a press on a bar (PHASE-10); the readers found clean. It did not read the tests, and said so |

Five tests were green when written, since the first commit's code already satisfied them, so controls alone show that they can fail: the two of arrivals, the zoom, `focus-last` and the tier readers of `another-layer-answers-an-open-window`.
The property stopped on faults of its own before the code of the second commit stood, so it too was first seen to fail in the controls. So were `minimising-leaves-a-switch-the-window-another-cell-shows-open`,
`a-previewed-float-is-still-raised` and the two tests the oracle asked for.

Controls, 38, each in a copy of the tree: 36 caught, 2 equivalent (23 and 33). `src` did not change after they ran. 05, 06, 10 and 30 were run again after their tests changed:

| broken | caught by |
|---|---|
| `pending-candidate`, `switch-occurrences` unfiltered | `a-preview-ends-when-its-window-is-minimised`; `the-switcher-leaves-out-suppressed-windows` |
| `summon-target`, `front-float` unfiltered, each alone | `a-summon-passes-a-shaded-float` |
| the tier readers unfiltered: both ways, by the layout alone, by the history alone; the set lost in composition | `a-tiers-layout-never-answers-a-minimised-window`, `another-layer-answers-an-open-window` |
| `departed-cell-p` unfiltered; the cell not forgotten; the primary seat only | `minimising-the-last-open-window-of-an-overlay-returns-the-keyboard`, `a-window-pinned-later-does-not-take-the-keyboard` |
| the filter in `owned-windows` | `a-suppressed-window-is-out-of-the-focus-history-until-it-is-restored` |
| the refusal after the switch ends; no refusal; a refusal that restores | `a-refused-focus-leaves-a-pending-switch-alone`, `a-suppressed-window-takes-no-focus` |
| the stacking after the filter; without the preview; the history unfiltered; `cell-plan-current-p` by the history | `a-shaded-float-keeps-its-rank-while-the-keyboard-passes-it` |
| folded accordion strips left out too; `plan-item-rects` or `folded-container-rects` unfiltered | `a-direction-passes-a-minimised-bar` |
| next and previous, the sibling step, `neighbour-on`, its strip's window, its plan, each unfiltered | `next-and-previous-pass-a-minimised-window`, `a-sibling-step-passes-a-minimised-window`, `a-folded-containers-strip-leads-to-an-open-window-of-the-cell` |
| the switch not dropped from; ended whole; dropped though another cell shows the window open | `minimising-takes-its-windows-from-a-pending-switch`, `minimising-leaves-a-switch-the-window-another-cell-shows-open` |
| a close keeps the cell for a shaded float; a cell beneath shows the window; arrivals or an entered context by the unfiltered history; occurrences forgotten; a container's windows not suppressed | a test each |
| `front-float` ordered by the history (23) | not caught, equivalent: the history is the stacking less the minimised windows, so the open floats stand in the same order in both, and the minimised ones are skipped |
| a minimised item's outline from the filtered rects (33) | not caught, equivalent: it falls to the strip's box, which is the same rect |

VA-1. The census is in the phase sheet. The look, on a headless river of its own (`p7-look.sh`; pictures `p7-*.png` in `.doctrine/state/slice/036/`), read by the sub-orchestrator: the label of a minimised `share-h` column is legible
and reads upwards from the bottom; with the shipped gap the bar stands level with its neighbours, and with no gap it shares its border with them; in a `run-h` strip the bar moves with its tile, seen in the middle of a slide and at its end;
a shaded float is its title bar, at the box's top without titles and where the title was with them. `take-focus` on the bar's window left the keyboard where it was.

For later phases: `minimise-item (wm cell item)` is the one operation that minimises; `focusable-cell (window)` and `focusable-windows (wm cell)` say where a window may take the focus. `press-chrome` still offers `owned-windows`: PHASE-10. Test fixtures: `seated-wm`
(several seats over base, pins and pad), `minimise-in`, `mark-minimised`, `keyboards`, in `t/fixtures/wm.lisp`.

### PHASE-08 (charter F, 2026-12-17)

Commits `eae77224` (EX-5, EX-6: events and queries), then in direct succession `4f0905d0` (CHR-045: the script and its steps) and `5acf25f8` (EX-1 to EX-4). Gate 21797, lint 0; integration 1230, in a fresh `nix develop`. RV-239: twelve findings, ten fixed, two tolerated.
**`eae77224` is the last source commit that can be promoted without CHR-045's steps.** From `5acf25f8` on, a restart onto the promoted build, by a crash too, loses the arrangement unless CHR-045's script is already running. The promotion is one of its steps.

| pass | who | cost | outcome |
|---|---|---|---|
| tests, green, the script, the harness | sub-orchestrator | | by hand. Red first: 69 checks for the events and queries, 9 for the rest, and the river test of EX-4: the window reported no dimensions and did not close (ISS-048) |
| oracle | pi `judgement` | $0.08 | seven gaps: four closed, one read, one the rule PHASE-01 tests already, one not a gap |
| review of the diff | pi `judgement` | $0.09 | stopped at its request limit with no answer, and was resumed; four small findings, tolerated |
| review of the script and its steps | Opus, read-only | | one blocker, six major, three minor: RV-239. All repaired but one minor, and every run rehearsed again |

Five tests were green when written, since earlier phases satisfy them (the codec, the rebuilt tree, the saved focus, the saver); controls show that they can fail.

Controls, 26, each in a copy of the tree, all caught. `src` did not change after they ran; a few of the tests were extended. 08 and 09 of the first table first failed for a wrong reason and were written again:

| broken | caught by |
|---|---|
| an arriving window gives an event; the marked item alone gives one; a context read alone | `a-window-that-arrives-minimised-gives-no-minimise-event`, `a-minimised-container-gives-an-event-for-each-window`, `a-window-is-told-for-each-context-where-it-is-minimised` |
| the kinds swapped; after `layout_changed`; before the attachments; a layout event for a mark | `the-order-within-one-change`, `changes-that-send-no-event` |
| the query by the window's own mark; in order of use; without the overlays; the tree line with no mark | `a-window-item-of-a-minimised-container-is-minimised`, `a-window-item-names-the-contexts-where-the-window-is-minimised`, `a-tree-line-ends-with-the-minimised-mark` |
| `proposed-p` never set; set by the first pass alone; no first proposal; the first pass before the tiers; only windows a context holds; only minimised ones; closed or unadopted ones too | `a-window-never-sent-a-size-is-sent-0-by-0-once` and its neighbours |
| not set for a matched window | `a-matched-window-is-sent-no-first-proposal` |
| format 6; the marks of a container, or of a float, dropped | `the-restart-state-format-is-seven`, `a-mark-round-trips-on-a-window-a-float-and-a-container` |
| the mark out of the saver's comparison | `a-change-to-each-saved-fact-is-written`, `each-saved-fact-triggers-a-publish` |
| the saved focus loses its minimised windows; the restored tree not normalised | `a-saved-focus-on-a-minimised-window-falls-to-the-next-open-one`, `a-restored-container-keeps-its-mark-or-passes-it-to-its-last-child` |

VA-1, the cutover. `.doctrine/state/slice/036/p8-run.sh SCRATCH N RUN...` (gitignored) makes each run: a headless river in a runtime directory of its own, a copy of river's init with its loop, the orrery of `ec7ef7ae` (format 6) from a stable checkout inside a clone with no remote, then the script and the promotion inside the clone.
The processes were known by the pids recorded at their start, and their environments were read from `/proc`: `XDG_RUNTIME_DIR` and `XDG_CONFIG_HOME` in the scratch directory, no `DISPLAY`, no `ORRERY_*`. The source and the script rehearsed are those committed, byte for byte. Five windows over two contexts and a pad; the one in the hidden pad had never been drawn.
Every run first gave the script a wrong pid: `REFUSED: the parent of 2400575 is '2400573', not 2400569. Nothing was stopped or changed.`

| run | what the script and orrery said | after it |
|---|---|---|
| the whole cutover | `NOT STOPPED: show each of these until it is drawn` names the pad's window, and orrery runs on; after it is shown: `5 windows checked; orrery stops.` `CONVERTED: ..., 5 windows` `DONE.` `The loop, 2400573, goes on.` | copy written 14:06:24.738, old orrery gone .763, new one started 14:06:25.766: the successor waited. Format 7, new code, the arrangement the same line for line |
| the decoder refuses the file | `GIVING UP: the new orrery refuses the file` `NOT CONVERTED. The file is as it was, and [stable] is at ec7ef7ae..., the old code.` | file byte for byte the copy; old orrery back, format 6, arrangement the same |
| a window arrives in a hidden pad after the check | `GIVING UP: 1 window came after the check: 66229030...` `NOT CONVERTED.` | as above |
| the old orrery killed (-9) before the check | `GIVING UP: orrery ended, and its windows were not checked` `NOT CONVERTED.` | as above |
| the same, with the promotion still at work | as above; the late promotion: `the stable checkout has local changes`; a second run of the script then converts | as above, then format 7, arrangement the same |
| Ctrl-C | `GIVING UP: Interactive interrupt` `NOT CONVERTED.` | the loop goes on, the same orrery runs and answers, stable at the old code |
| the script killed (-9) | the guard alone: `NOT CONVERTED.` `The loop goes on.` | as above |
| its terminal closed | nothing could be said | as above |
| the runtime directory closed to writing | `GIVING UP: Error opening ...: Permission denied` `NOT CONVERTED.` | old orrery back, arrangement the same |
| `put`, the recovery by hand, after a conversion | `PUT: ... is now ...` | format 7, the arrangement the same |
| a second run beside the first; the form before the promotion | `REFUSED: another run of this script is at work.`; `NOT STOPPED: the promotion of ... has not ended.` | nothing changed |

The bookmarks `main` and `stable` stay on the new commit after each failure, and the next `just promote` completes.

The user's own, read only. At 13:53:35, before the first rehearsal, and at 14:08:42, after the last: `main`, `stable` and the stable checkout at `f21667b4e2e8d5ef6abd758625696e50a6fbfcc1`, all three, both times. The state file went from `dbc7b8dc5a5ab6af` (13:48:37) to `ca34c4145d9e90d4` (14:07:13), format 6 both times: the live orrery's own saves, as no rehearsal had its path.

For later phases: `propose-size` is the one sender of a size. A test that calls `arrange` over a window in a hidden place sees a first 0 x 0 for it unless the fixture sets `window-proposed-p`; `first-proposals` in `t/fixtures/requests.lisp` reads them. The events' and the window items' field `minimised` stands after `contexts`. PHASE-10/EN-2 needs the cutover rehearsed again if the upgrade is not done by then: `p8-update.sh` and `p8-run.sh`.

### Checkpoint 1, PHASE-01 to PHASE-08 as one diff (charter G, 2026-12-17)

Repairs: `8b317008`, and two answers in `src/model/plan.lisp` that went in with `23e80f06`. Gate at `8b317008`: 21810 checks, lint 0; integration 188 tests, 1230 checks. RV-240: ten findings, all verified by Codex, concluded.

| pass | who | cost | outcome |
|---|---|---|---|
| the whole diff | Codex | | five findings (F-1 to F-5): an accordion with nothing open, the order of a moved group, a seat with no history, a missing test, the caption |
| layout and drawing | pi `judgement` | $0.19 | the bar of a tile with no extent (F-6), which Codex missed; F-8 |
| seats and operations | pi `judgement` | $0.13 | F-7, F-9; called clean the question where Codex found F-3 |
| the repairs | pi `judgement` | $0.09 | two faults older than the slice: ISS-052, ISS-053 |
| verify, twice | Codex | | F-8 contested, then settled by the docstring of `evaluate`; F-10 raised and repaired |

Controls, 7, in a copy, all caught; the four on `plan.lisp` ran again after its last change: the strip of a tile of no extent; the caption by the filtered history first, by it alone, and not by the open windows; room kept in an accordion with nothing open; a moved group in the filtered order; floats that share a seam.

### PHASE-09 (charter G, 2026-12-17)

Commits `cf942b63` (EX-1, EX-2), `23e80f06` (EX-3 to EX-6, EX-10), `8cb9ed61` (EX-7 to EX-9), `cc7adb6a` (review). Gate at `cc7adb6a`: 22063 checks, lint 0; integration 188 tests, 1230 checks, 11.2 s, in a fresh `nix develop`. No Claude worker.

| pass | who | cost | outcome |
|---|---|---|---|
| tests, green | sub-orchestrator | | by hand, red first for each commit: 22, 69, 6 and 1 checks |
| oracle | pi `judgement` | $0.11 | twelve gaps: five closed, one not a gap (a container has no zoom to lose), the others structural, or another phase's |
| review of the diff | pi `judgement` | $0.14 | stopped at its request limit and was resumed; RV-241: seven findings, three repaired, one not reachable |

Tests green when written: `a-refused-focus-keeps-the-mark`, `restoring-what-is-open-writes-nothing`, and the rows added for the oracle; controls show that they can fail.

Controls, 41, in a copy, all caught. Those that the last commit touches ran again on it.

| broken | caught by |
|---|---|
| `restore-item` without the containers above; from the inside out; dropping every mark; opening what is inside; showing the floats | `restoring-an-item-opens-its-containers-and-leaves-its-siblings`, `restoring-a-float-opens-it-alone-and-shows-no-hidden-layer` |
| the focus before the restore; a route that does not restore (pins, another context) | `focusing-a-minimised-window-by-name-opens-it` |
| the mark gone, or the pins shown, without a seat; a hidden pad's refusal that opens | `a-refused-focus-keeps-the-mark` |
| `minimise` of the focused window alone, of a run as one, of the first item, in the current context alone; the root not refused | `minimise-marks-what-the-selection-covers`, `minimise-refuses-the-root` |
| `restore-last` by `focus-window`; where the keyboard is; by the filtered history; in tree order; the never used in reverse; the floats not shown | `restore-last-keeps-the-mark-of-a-pad-that-shows-the-window`, `restore-last-opens-each-minimised-window-in-turn` |
| `detach-minimised` with a closed window; without those under a container; one call each; in every context; by the selection | `detach-minimised-passes-a-window-that-just-closed`, `detach-minimised-takes-every-minimised-window-out-of-the-current-context` |
| a suppressed window floated, or sent to an overlay | `floating-a-run-leaves-its-minimised-members-in-the-tiles`, `a-minimised-window-is-not-sent-to-an-overlay` |
| a request that marks every occurrence, or one not in view; a request kept | `a-request-minimises-the-occurrence-in-view`, `a-request-with-no-occurrence-in-view-is-ignored` |
| an early request: placed open, claimed open, focused, its flag kept, or cleared by the rules alone | `an-early-request-marks-the-occurrence-before-its-first-size` |
| the flag of a matched window kept | `a-matched-windows-early-request-is-dropped` |
| `:minimize` tied to `*client-maximize*`; `:maximize` always | `minimise-is-advertised-and-maximise-follows-its-variable` |

VA-1, read: in `src`, `restore-item` alone clears the mark in place; `opened-child` clears it for a child that arrives in another cell. No helper in `t/` has a command's name. No key is bound.

For later phases: `restore-item` and `minimise-item` take (CELL ITEM) and (WM CELL ITEM), ITEM a window or a container. `open-and-focus` in `src/commands/commands.lisp` restores in the showing cell, then focuses. `suppressed-names`, `ask-minimise` (`t/fixtures/wm.lisp`) and `by-name-wm`, `minimised-mix-wm` (`t/commands.lisp`) serve tests. Two capability tests of `t/zoom.lisp` became the one in `t/cell.lisp`.

### PHASE-10 (charter H, 2026-12-17)

Commits `60cb47e2` (EX-1 to EX-3, the pure value), `00b2d751` (EX-2 to EX-5, EX-10, EX-11: tiles and containers), `5600db59` (EX-6 to EX-9, EX-13: floats), `ed1b11b9` (oracle and review). Gate at `ed1b11b9`: 22405 checks, lint 0; integration 189 tests, 1240 checks, 11.5 s, in a fresh `nix develop`. No Claude worker.

| pass | who | cost | outcome |
|---|---|---|---|
| tests of the pure value | pi `implement` | $0.06 | red first, 41 of 41 rows on the stubs; every expected outcome right; the driver was three times as long as needed and was folded by hand |
| the other tests, green | sub-orchestrator | | by hand, red first for each seam: 40 and 23 checks |
| oracle | pi `judgement` | $0.12 | ten gaps: three closed, the others structural, or not gaps |
| review of the diff | pi `judgement` | $0.14 | RV-242 with the oracle's: eight findings, three repaired, five tolerated with a reason |

EX-11's river test ran 20 times before its commit and 20 times on the final source, all passed, in a runtime directory of its own. It was written with its code and first seen to fail in a copy where a press does not read the mark.
Green when written, as nothing acted on a release yet: what loses a hold, and a modifier's drag over a shaded bar. Controls 34, 36 and 38 show that they can fail.

Controls, 48, in a copy of the final source, all caught:

| broken | caught by |
|---|---|
| the interval 219, 221, or exclusive for the pair; the pause one shorter, one longer, from the press, ended by a drag, or only where a window takes the focus | `a-table-of-presses-and-releases-gives-the-designs-outcomes`, `presses-are-ignored-for-one-interval-after-a-restore`, `a-floats-bar-acts-on-its-release`, `a-press-on-a-minimised-containers-bar-...` |
| the threshold 7, inclusive, by the axis; not sticky; on a modifier's drag; none; motion written below it | `the-interval-is-220-ms-and-the-threshold-8-pixels`, `a-float-held-by-its-bar-moves-once-...`, `a-drag-that-returns-to-its-start-is-not-a-click`, `a-drag-with-a-modifier-moves-from-the-first-pixel-and-is-no-click` |
| cells by EQUAL or not at all; any subject; a tab that pairs; the pair not cleared; an ignored press stored; a drag that does not come between | the table, `a-press-on-a-tiles-title-...`, `a-drag-with-a-modifier-comes-between-two-clicks` |
| the clock read in the sequence, for a press and for a release | `a-slow-sequence-does-not-stretch-the-double-click-interval`, `a-release-has-the-time-at-which-river-reported-it` |
| a container's press: the region's window when opened, or with nothing open; none when all are covered; the first in tree order; windows not owned, or minimised | `a-press-on-a-minimised-containers-bar-...`, `a-press-on-a-group-with-nothing-open-moves-no-focus` |
| the mark not read; the focus left out; a float that acts on the press; no act without a hold | `a-press-on-a-minimised-windows-bar-or-tab-...`, `a-floats-bar-acts-on-its-release`, `a-press-restores-a-shaded-float-where-no-drag-can-start` |
| the release without its check; the shade not compared; a begun drag lost with the mark | `a-release-after-a-close-in-the-same-drain-does-nothing`, `a-release-after-the-shade-changed-by-other-means-does-nothing`, `a-drag-goes-on-when-only-the-mark-changes` |
| the region's title: never, for a container, not redrawn; the checks of cell, window and region | `a-press-region-knows-a-title-from-a-tab-and-a-strip`, `a-bar-that-becomes-a-title-...`, the tests of SL-024 and SL-029 |

VA-1, read: `motion-instant` is read for gestures in `src/river/river.lisp` only, twice; `gesture.lisp` reads no clock; `t/gesture.lisp` is in `orrery.asd` and its suite ran. SL-037's pointer and drag tests are unedited.

For later phases: `bar-press`, `press-bar` and `group-of` (`t/fixtures/drags.lisp`) press what the WM draws for a window or a container, at an instant; `with-bars`, `pressed-at` (`t/seat.lisp`) and `after-events`, `float-state` (`t/drag-session.lisp`) run gestures. PHASE-11 owes `docs/architecture.md` a row for `model/gesture.lisp`.

### Checkpoint 2, PHASE-09 and PHASE-10 as one diff (charter I, 2026-12-17)

Repairs: `49cba5e7`, `397bbec2`, `72bb9c65`. Gate at `72bb9c65`'s source: 22502 checks, lint 0. RV-243: twelve findings, ten repaired, two tolerated, all verified by Codex, concluded. No Claude worker.

| pass | who | cost | outcome |
|---|---|---|---|
| the whole diff | Codex, strong tier | | F-1 to F-7: what a command, a close or a client's request queued in the drain of a press or a release does to it |
| events and gestures | pi `judgement` | $0.11 | F-9 in part; called clean three of the races that Codex found |
| the tests | pi `judgement` | $0.15 | F-9, guards that no test held; one finding wrong, as it misread a tree literal |
| the repairs | pi `judgement` | $0.14 | F-10. Stopped at its request limit with no answer, and was resumed |
| verify, three times | Codex | | F-4 contested twice and F-11, F-12 raised on the same function: a comparison of children, then of marks, was not enough. The one writer of the mark now tells the held drag, and the release compares the shade as well |

Every repair was seen red first (13, 11, 6 and 2 checks). Controls, 31, in a copy, all caught; those on the functions changed later ran again on `72bb9c65`, with those of PHASE-07, 09 and 10 that touch them:

| broken | caught by |
|---|---|
| a closed window focused; a command without a seat that switches, shows or opens | `focusing-a-window-that-just-closed-keeps-the-marks`, `a-refused-focus-keeps-the-mark`, `restore-last-without-a-seat-opens-nothing` |
| every request posted; every request at once | `an-early-request-marks-the-occurrence-before-its-first-size`, `a-request-is-acted-on-after-the-commands-queued-before-it` |
| the hint kept, or cleared for the item alone | `a-hint-lapses-once-its-target-has-been-minimised` |
| a bar folded away is pressed; only its parent looked at; its own mark counted | `a-press-on-a-bar-that-a-minimise-in-its-drain-took-away-does-nothing`, `a-press-on-a-minimised-windows-bar-or-tab-restores-and-focuses-it` |
| the hold: kept when the shade changed back, or its float was replaced; lost by a mark that changes nothing, another float's, or another cell's; lost past the threshold; not checked for ownership | `a-release-after-the-shade-changed-and-changed-back-does-nothing`, `a-release-after-the-float-was-replaced-by-an-open-one-does-nothing`, `a-mark-that-does-not-change-the-floats-shade-leaves-the-hold-a-click`, `a-drag-goes-on-when-only-the-mark-changes`, `a-release-after-a-higher-tier-took-the-float-does-nothing` |
| a restore without the containers above, that opens what is inside, drops the other marks, shows the floats or leaves the focus | `restoring-an-item-opens-its-containers-and-leaves-its-siblings`, `restoring-a-float-opens-it-alone-and-shows-no-hidden-layer`, `a-floats-bar-acts-on-its-release` |

### PHASE-11 (charter I, 2026-12-17; completed 2026-12-18)

Commits `f7781c1e` (the facade's docstring, two gaps of the table below), `16d74e8d` and `e742e0ac` (tests, from the two readings below), `595f2c20` (the documents). pi `judgement` drafted the table of key tests ($0.07); every name in it was found again in its file, and its gaps were closed or judged here.

**Closing runs** on `e742e0ac`, whose `src` is that of `f7781c1e`, each in a fresh `nix develop`, nothing else compiling, a short `TMPDIR`: gate 22523 checks, 0 failed, lint 0; integration 189 tests, 1240 checks, 11.4 s; `just perturb` (POL-002): pass, every default changed at once in one run of both suites. The first run, on `f7781c1e`, failed: `a-hint-lapses-once-its-target-has-been-minimised`, a test of checkpoint 2, took its window's place from the shipped `*new-window-policy*`. It binds the policy now (`16d74e8d`).

**The cutover, again (EN-2)**, with the code of `f7781c1e`, from `f21667b4`, the build that runs now. The clone has no remote, and its git root and its stable worktree are its own.

| run | outcome | no key worked for |
|---|---|---|
| the whole cutover, with no fasl of orrery's own code in the cache of the stable checkout | five windows, format 7, the arrangement the same; then `put`, the same | 4.3 s |
| the same, with the fasls of the old build there | the same | 3.3 s |
| the decoder refuses the file | `NOT CONVERTED`; the old orrery is back on its file, byte for byte the copy; the arrangement the same | |
| the old orrery killed while the promotion is at work, then the script once more | the late promotion is refused; then converted, the arrangement the same | |

The time is from the stop to the new init file, the loop's pause of a second included; the rehearsal's init file is small, and the user's own loads on top. CHR-045 says so now, in place of "perhaps a minute".
The user's own, read only, at 16:29:17 and at 16:31:49: `main`, `stable` and the stable checkout at `f21667b4`, the state file `a15bea279e12fb9e`, format 6, both times.

**VA-1**: the diff of `t/` since `d1b970ca`, searched as a whole; each phase's was read line by line at its review. No test reads the user's config: the one new `load-init-file` is the tests' own directory. Every new helper was looked up in every file: `float-state` and the shaded float's literal were used by `t/drag-session.lisp` and `t/motion.lisp`, and moved to `t/fixtures/drags.lisp` (`e742e0ac`). The perturbed run covers the shipped defaults.

| criterion | state |
|---|---|
| EX-1, VT-1 to VT-5 | met. The samples of `docs/control-socket.md` are the output of a headless run, compared with its lines by value |
| EX-2, VA-1 | met, on `e742e0ac`. A later change of source needs the three runs again |
| EX-3, EX-6, VA-2 | met: the two lists below, compared item by item with the design |
| EN-2 | met, as above |
| EX-4, VH-1 | met: CHR-045 done 2026-12-17 (live file converted to format 7, 20 windows); the user reported "VH pass" on 2026-12-18 |
| EX-5, VH-2 | met: the user ran the table on 2026-12-18 and reported "VH pass". Step 4 first failed through the user's config (IMP-181, fixed); the centred master-stack's change of shape is as designed and parked as IMP-182; step 21's premise was wrong (mpv sends no request at startup) and the run-time request was honoured; step 24: the user's config now sets `:bar-minimised` |

#### The design's key tests, and what covers each (EX-3)

| the design says | file: tests |
|---|---|
| For every sharing rule, the placements are in child order and cover the rect exactly while any child is open, and each minimised child takes the ... | properties: `placements-are-in-child-order-and-cover-the-rect`, `a-master-stacks-placements-are-in-child-order-and-cover-the-rect`; rules: `share-rules-give-a-minimised-child-its-bar-and-the-open-ones-the-rest`, `run-h-gives-a-minimised-column-a-bar-and-keeps-the-others-widths`, `a-minimised-childs-bar-is-drawn-at-the-styles-bar-height` |
| With every child minimised, the bars lie at the start of the rect, and an accordion shows strips only. | rules: `every-child-minimised-packs-the-bars-at-the-start`, `an-accordion-never-opens-a-minimised-child` |
| More bars than fit still leave every open child some space. | rules: `more-bars-than-fit-leave-every-open-child-some-space` |
| Minimise then restore gives the same tree and the same plan. | properties: `minimise-then-restore-gives-the-same-plan` |
| Master-stack gives each of the layouts drawn in section 3, and each child gets its own placement when a bar stands before the master. | rules: `a-side-column-with-no-open-window-gives-up-its-width`, `master-stack-columns-are-those-laid-out`, `the-first-open-child-is-the-master`; properties: `a-master-stacks-placements-are-in-child-order-and-cover-the-rect` |
| A window entering a master-stack lands in the column it was sent to, or becomes the master, for each count of bars before the master. | direction: `an-arrival-lands-in-the-column-it-was-sent-to` |
| The last open window that leaves the master's group becomes the master when the group collapses into a bar, sent left or right, and goes to its ... | direction: `the-last-open-window-to-leave-the-masters-group-becomes-the-master` |
| A resize or a mirror with a minimised child before the master keeps the same master; a resize also keeps the order. With every child minimised, ... | rules: `a-resize-keeps-the-children-and-the-master-in-their-places`, `a-mirror-keeps-the-master-behind-a-bar-and-swaps-the-dealt-columns`, `a-bars-edges-do-not-move-in-a-master-stack`; direction: `a-mirror-keeps-the-master-behind-a-bar`, `with-nothing-open-a-master-stack-takes-no-step`; properties: `a-resize-keeps-the-order-of-the-children`, `with-nothing-open-no-edit-changes-a-master-stack` |
| A moved window passes a bar and never enters a minimised container, under every rule and entry policy. | direction: `a-window-passes-a-minimised-neighbour-in-one-step`, `a-window-passes-a-bar-in-a-column-of-a-master-stack`, `a-window-never-enters-a-minimised-container`; neighbour: `a-direction-passes-a-minimised-bar`; properties: `an-open-window-never-enters-a-minimised-container`; context: `an-arrival-never-lands-in-a-minimised-container` |
| A strip's camera reaches a minimised column at its end. | camera: `a-strips-camera-reaches-a-minimised-column-at-its-end` |
| In a tabbed container, an open window shows in preference to a minimised group, and to a group whose windows are all minimised. | plan: `an-open-tab-shows-before-a-minimised-group` |
| A resize beside a bar moves the boundary by as much as the pointer moved, for each row of the extent table in section 3. | drag: `a-resize-beside-a-bar-follows-the-pointer`, `a-resize-in-a-side-column-follows-the-pointer` |
| A rule from a user's config shows a bar for a minimised child, also one it would have hidden. | plan: `a-rule-without-the-trait-gets-a-bar-for-a-minimised-child`, `a-rule-that-hides-a-minimised-child-still-gets-its-bar` |
| Minimising a window leaves a one-child container elsewhere in the tree as it was. | tree: `setting-a-mark-leaves-a-one-child-container-alone`; context: `minimising-writes-the-mark-and-nothing-else` |
| No suppressed window is the focus, the active child, the zoom subject, a switch's candidate or a summoned pad's target, for any history. | properties: `no-suppressed-window-is-ever-chosen`; seat: `a-suppressed-window-takes-no-focus`, `the-switcher-leaves-out-suppressed-windows`, `a-preview-ends-when-its-window-is-minimised`; plan: `a-tree-with-nothing-open-evaluates`; zoom: `a-minimised-fullscreen-window-shows-no-zoom`; pads: `a-summon-passes-a-shaded-float`; neighbour: `a-tiers-layout-never-answers-a-minimised-window`; commands: `another-layer-answers-an-open-window` |
| A minimised container stays minimised through an edit inside it. | tree: `an-edit-inside-a-minimised-container-keeps-its-mark`, `a-container-child-that-is-edited-loses-its-zooms-and-stays-minimised` |
| `focus-window` opens the window and its containers, and leaves its siblings and other contexts alone. | commands: `focusing-a-minimised-window-by-name-opens-it`; context: `restoring-an-item-opens-its-containers-and-leaves-its-siblings` |
| A refused focus changes no mark. | commands: `a-refused-focus-keeps-the-mark` |
| In a tabbed container, a press on the tab of a minimised group opens the group and focuses its most recent open window. A press on the tab of an ... | seat: `a-press-on-a-minimised-containers-bar-opens-it-and-focuses-its-most-recent-open-window`, `a-press-on-a-group-with-nothing-open-moves-no-focus` |
| With everything minimised there is no focus, and a press on the bar or tab of any minimised child opens it, a container's whose windows are all ... | context: `minimising-gives-each-seat-its-next-open-window`; plan: `a-tree-with-nothing-open-evaluates`; seat: `a-press-on-a-minimised-windows-bar-or-tab-restores-and-focuses-it`, `a-press-on-a-minimised-containers-bar-opens-it-and-focuses-its-most-recent-open-window`, `a-press-on-a-group-with-nothing-open-moves-no-focus` |
| Next and previous pass a minimised window. | commands: `next-and-previous-pass-a-minimised-window`, `a-sibling-step-passes-a-minimised-window`, `a-side-command-passes-a-minimised-window`, `focus-last-passes-a-minimised-window` |
| Minimising the last open window of a pad or the pins returns the keyboard, and a window pinned later does not take it. | context: `minimising-the-last-open-window-of-an-overlay-returns-the-keyboard`, `a-window-pinned-later-does-not-take-the-keyboard` |
| A turned bar draws the horizontal picture rotated, checked by reading pixels. | paint: `a-vertical-bar-is-the-horizontal-picture-turned`, `text-on-a-vertical-bar-starts-at-the-bottom`; chrome-applier: `a-vertical-items-picture-reaches-its-buffer-turned` |
| A minimised bar and tab take `:bar-minimised`, and fall back when it is unset. A container's label follows section 4's order. | chrome: `a-minimised-bar-and-tab-take-the-minimised-pair-or-their-inactive-one`, `bar-caption-window-prefers-an-open-window-then-the-stacking-then-the-first`, `a-group-with-nothing-open-has-a-label-and-a-press-region`, `a-folded-containers-press-names-the-window-its-caption-comes-from`; context: `a-minimised-groups-caption-is-the-window-last-used-in-it` |
| Shading keeps the box; a shaded float stays raised above tiles and keeps its place among floats. | plan: `a-shaded-float-is-its-title-where-the-title-was`, `a-shaded-float-keeps-its-place-among-the-floats`; chrome: `a-shaded-floats-bar-is-raised-above-the-tiles`; cell: `a-shaded-float-keeps-its-rank-while-the-keyboard-passes-it` |
| A table of presses, motions and releases with times gives the outcome of each row in section 6. | gesture: `a-table-of-presses-and-releases-gives-the-designs-outcomes` |
| A drag that returns to its start is not a click. | drag-session: `a-drag-that-returns-to-its-start-is-not-a-click` |
| A release does nothing when the window closed or changed shade during the hold, the close and the release in one drain included. Under a ... | drag-session: `a-release-after-a-close-in-the-same-drain-does-nothing`, `a-release-after-the-shade-changed-by-other-means-does-nothing`, `a-release-after-the-shade-changed-and-changed-back-does-nothing`, `a-lock-or-a-switch-that-ends-a-hold-restores-and-minimises-nothing`, `a-release-after-a-higher-tier-took-the-float-does-nothing`, `a-press-restores-a-shaded-float-where-no-drag-can-start`, `a-release-after-the-float-was-replaced-by-an-open-one-does-nothing`, `a-mark-that-does-not-change-the-floats-shade-leaves-the-hold-a-click` |
| A press on a shaded bar leaves a pending switch alone. | seat: `a-press-on-a-shaded-bar-leaves-a-pending-switch-alone` |
| After a float held for longer than the interval is released and restored, a press on another bar is ignored until the interval has passed. | gesture: `presses-are-ignored-for-one-interval-after-a-restore` |
| A request marks the occurrence in view only, and is ignored when there is none, a float in a hidden layer included. | cell: `a-request-minimises-the-occurrence-in-view`, `a-request-with-no-occurrence-in-view-is-ignored` |
| `minimise` marks a window, each item of a run, or a container, and refuses the root. `restore-last` works through every minimised window in ... | commands: `minimise-marks-what-the-selection-covers`, `minimise-refuses-the-root`, `restore-last-opens-each-minimised-window-in-turn`, `restore-last-keeps-the-mark-of-a-pad-that-shows-the-window`, `detach-minimised-takes-every-minimised-window-out-of-the-current-context`, `detach-minimised-passes-a-window-that-just-closed`, `floating-a-run-leaves-its-minimised-members-in-the-tiles`; context: `minimising-writes-the-mark-and-nothing-else` |
| An early request marks the new occurrence before its first size proposal, with and without a claim. | cell: `an-early-request-marks-the-occurrence-before-its-first-size` |
| A minimised client is sent no size, and a hidden tab still is. An adopted window never sent a size is sent 0 × 0, once, whether it is minimised ... | plan: `a-minimised-window-is-proposed-no-size`, `a-hidden-tab-is-still-proposed-its-size`; cell: `a-window-never-sent-a-size-is-sent-0-by-0-once`; restore: `a-matched-window-is-sent-no-first-proposal` |
| Moving to another context lands open; attaching leaves the first occurrence minimised. | context: `a-window-moved-to-another-context-lands-open`, `a-container-moved-to-another-context-opens-what-it-holds`, `attaching-leaves-the-first-occurrence-minimised` |
| After a restart whose saved focus is suppressed, the keyboard is on the most recent open window. | restore: `a-saved-focus-on-a-minimised-window-falls-to-the-next-open-one` |
| The mark survives the codec on windows, floats and containers; a format 6 file starts fresh. | restart-state: `a-mark-round-trips-on-a-window-a-float-and-a-container`, `the-restart-state-format-is-seven`; saver: `a-format-6-file-is-reported-and-starts-fresh` |
| Events and queries report a container's windows one by one. | events: `a-minimised-container-gives-an-event-for-each-window`, `a-window-is-told-for-each-context-where-it-is-minimised`; control: `a-window-item-of-a-minimised-container-is-minimised` |
| On river: a minimised window is hidden, and a press on its bar brings it back. | chrome-headless: `a-press-on-a-minimised-windows-bar-brings-it-back` |
| On river: a window claimed by a hidden pad starts and closes. | pads-headless: `a-window-in-a-hidden-pad-starts-and-closes` |

Closed while the table was made: a step past a bar in a `tabbed` container, and under both entry policies in a `master-stack`. Left: a close in a drain before the release has no test over two drains; that a closed window ends a drag is `a-drag-is-not-live-while-locked-or-once-its-window-closed`'s (drag); `focus-window` opens deeper containers by `restore-item`, where they are tested.

#### What reconcile owes (EX-6)

From the design's § Reconcile owes:

- PRD-002's glossary: minimised, shade, fold, shelve, suppressed.
- DEC-156: minimise is now advertised. DEC-154: marks are no longer only zooms. DEC-193 and DEC-194: the new mark, and format 7.
- DEC-034: hidden tabs are still sent sizes; suppressed windows are not.
- DEC-326: a window never sent a size is sent 0 x 0 once, in a hidden pad or layer too, and one that no context holds as well.
- **ISS-048 is to be resolved at close.**
- DEC-250's names: `bar-activation` is `strip-focus-window`, and `bar-window` is `bar-destination`.
- The specs that cover bars, the plan and the restart state.

A word in the design, from the log:

- `bar-extent` stops at 0; the text gives -1 for a bar 2 high between boxes that share a 3 px border.
- Mirrored twice, one of two bars that stood before the master can still stand there; the prose says they end up after it (RV-235).
- IMP-176: a bar of odd thickness at a half-pixel offset is one pixel off "exactly" (EX-3 of PHASE-02).
- A press region and a press say whether the bar is a title (`title-p`); the design's list of slots has none.
- A test of SL-029 expected a container's bar to focus the first window in tree order; it now expects the last used. So do the tests of the capabilities expect `:minimize`.
- A lost hold is also one whose shade changed and changed back, or whose float was replaced by one of the other shade; PHASE-10's log said otherwise, and RV-243 withdrew it.
- A client's request is acted on in the order of the commands queued before it, but at once for a window not yet adopted.

Where the design is silent, and what happens today:

- A pad that shows only shaded floats draws no dim.
- A pointer resize over a shaded float changes its stored box, unseen but for the bar's width. **The user's question.**
- `toggle-floating` on a pin or a pad's window that the context holds minimised drops the pin and leaves the window a bar (ISS-054). **The user's question.**
- A second press by touch while the mouse holds a float takes the last press; a touch on a float's bar starts a hold that only the mouse ends (RSK-012, RV-243 F-1).
- An empty group counts as open in `recent-child`; `group` towards a bar takes the next open window beyond it; a container that refuses a focus says nothing.
- An accordion whose `:strip-height` is 0 draws no bars for its minimised children.

#### For the user: VH-1, the upgrade

Write in the last column what you saw. The steps, the commands and what to do when something fails are in CHR-045 (`doctrine show CHR-045`, or `.doctrine/backlog/chore/045/backlog-045.md`). This table says only what to check. Do not run `just promote` by itself first.

| step | do | it should | result |
|---|---|---|---|
| 1 | CHR-045, steps 1 and 2 | print `READY` and the two things to do; everything still works | |
| 2 | write down LOOP, and CHR-045's line for when no key works | be at hand away from the screen | |
| 3 | CHR-045, step 3: the `just promote` line | run the gate and integration, then say `main and stable at ...` | |
| 4 | CHR-045, step 4: the `load` form, and show the windows it names | say `N windows checked; orrery stops.` Keys stop for some seconds | |
| 5 | look at the first terminal | `CONVERTED: ... N windows`, then `DONE.` | |
| 6 | look at each context and each pad | every window is where it was, floats and pins too | |
| 7 | in the new REPL, `orrery.model:+restart-state-format+` | say 7 | |
| 8 | in the REPL: `(orrery:call-in-wm (lambda () (count 0 (orrery:wm-windows orrery:*wm*) :key (function orrery:window-width))))` | say 0 | |
| 9 | CHR-045, step 5 | leave no `.worktrees/cutover` | |

To start fresh in place of steps 1 to 6: just promote and restart. Say so here.

#### For the user: VH-2, the bars and the gestures

In your own session, after VH-1. First, in the REPL (nothing is written to your config):

```lisp
(orrery:bind "Super+n" 'orrery:minimise)
(orrery:bind "Super+Shift+n" 'orrery:restore-last)
(defun rule (name)
  "Give the container of the selection the rule NAME."
  (orrery:call-in-wm (lambda () (orrery:set-rule name))))
```

Use an empty context with three or four terminals, some with a long title. Titles on the tiles must be on (your config has them).

| step | do | it should | result |
|---|---|---|---|
| 1 | `(rule 'orrery:share-h)`, focus the middle window, Super+n | shrink to a narrow column; its title reads from bottom to top, sharp, and cut off cleanly when long; the others take the room; the keyboard goes to the window used before | |
| 2 | click that bar | open in its old place with the keyboard | |
| 3 | `(rule 'orrery:share-v)`, then Super+n on one | a row as high as a bar | |
| 4 | `(rule 'orrery:master-stack)`; minimise the master, then a window of the stack | the next window is the master, and the bars stand as rows in a side column | |
| 5 | there, minimise all of a side column | the column goes, and its bars join the other column or stand under the master | |
| 6 | `(rule 'orrery:tabbed)`, Super+n, then click the tab | stay a tab, in the minimised colours; the click opens it | |
| 7 | `(rule 'orrery:accordion)`, Super+n | be one of the folded strips; the next window is open | |
| 8 | `(rule 'orrery:run-h)`, Super+n on a column | a narrow column; the strip still scrolls to it | |
| 9 | `(rule 'orrery:overlay)`, Super+n, then Super+Shift+n | vanish with no bar, then come back with the keyboard | |
| 10 | select a container of two (Super+i), Super+n; click its bar | one bar with the title of the window used last; the click opens it and that window has the keyboard | |
| 11 | click the title of a tile; double-click it; drag it | focus; minimise; the drag does nothing more than the click | |
| 12 | click, quickly, a minimised bar twice | open it, and no more: the second click does nothing | |
| 13 | float a window with a title (Super+v); double-click the title | only the title is left, where it was: shaded | |
| 14 | drag the shaded bar | it moves, still shaded | |
| 15 | click the shaded bar | it opens on the release, where the bar is, with the keyboard | |
| 16 | drag the title of the open float by a few pixels, then by many | nothing below about 8 pixels; then it moves. The release minimises nothing | |
| 17 | double-click a little slower and a little faster | judge 220 ms: name a better number if it is wrong for you | |
| 18 | in a `run-h` strip wider than the screen, with a bar in view: move the focus so that it slides, and press the bar during the slide | open what you saw under the pointer | |
| 19 | minimise three windows, then Super+Shift+n three times | open them one by one, the last used first | |
| 20 | minimise two windows, then in the REPL `(orrery:call-in-wm (function orrery:detach-minimised))` | both leave the context; `orrery orphans` lists them, and `orrery attach-orphans` brings them back, open | |
| 21 | `mpv --idle --force-window --window-minimized=yes` | open as a bar; a click on it shows it | |
| 22 | the minimise button of a program that draws one | minimise it | |
| 23 | leave a tile, a float and a container minimised; restart orrery (Super+Ctrl+Shift+r) | come back minimised, each in its place; a click opens each | |
| 24 | look at the colours | `:bar-minimised` is unset, so a minimised bar looks like an inactive one. Say whether you want it apart | |

## Autonomy log

- PHASE-01, decided (sub-orchestrator): `minimised-p` and `opened-child` in `tree.lisp`, beside what the design names; `tree-windows` takes `:unless`, so the two new queries share its walk.
- PHASE-01, decided: a window that the destination holds already keeps its own mark there when the window is moved to it: it does not arrive, and `move-to-context` has always left that
  occurrence its own marks.
- PHASE-01, decided: the tree literal takes `(:minimised ITEM-FORM)`, for this phase and those after it.
- PHASE-02, decided (sub-orchestrator): one source commit, not one a seam: the rules' tests are red until the last seam.
- PHASE-02, decided: `bar-extent` is never negative. The design's text gives -1 for a bar 2 high between boxes that share a 3 px border, and evaluation then fails, against EX-2. For audit: a word in the design.
- PHASE-02, decided: an empty group counts as open in `recent-child`, though the design says "has an open window in it". `normalise` leaves no such group; a standing property has them, and EX-10 keeps it.
- PHASE-02, decided: a container inside a minimised one records its active child as before: the marks in it are its own, and nothing of it shows.
- PHASE-02, decided: an accordion whose `:strip-height` is 0 asks for no bars, so its minimised children take no space. It is given no `:bar-height`, as the design names four rules only.
- PHASE-02, decided: a minimised float's placement has `suppressed-p` already, by EX-9's words; its bar is PHASE-05's.
- PHASE-02, decided: a test literal `(:minimised 0)` marks the window 0; it was read as a window `:minimised` of weight 0.
- PHASE-02, deferred: IMP-176, a bar of odd thickness at a half-pixel offset is one pixel off EX-3's "exactly", as any tile is today. The cure changes expectations that stood.
- PHASE-03, decided (sub-orchestrator): a bar's edges along its rule's axis are held; across it the edge is its container's, and moves as for any child. An open child with only bars beyond it passes the edge up, to the nearest open window outside.
- PHASE-03, decided: `trade-weight` takes the children that share as an optional argument: the function is exported for rules in a config.
- PHASE-03, decided: a run that ends in a bar is resized at its last open item (`run-edge-item`), as an edge beside a bar is the nearest open window's.
- PHASE-03, deferred: IMP-177, a run with a bar inside it grows by more than the step asked for.
- PHASE-04, decided (sub-orchestrator): one source commit, not one a seam: the trait, the columns and the steps are red without each other.
- PHASE-04, decided: a step past a bar in a side column keeps the windows in the columns they show in. `:left-max` becomes 0 or `:all` only where the new order would deal an open window to the side that is not laid out.
- PHASE-04, decided: the master passes bars `:top` and `:bottom` when it shares one column with them.
- PHASE-04, decided: a hop needs another open window left in its column; without one the column would vanish, and the step goes out of the container.
- PHASE-04, decided: every edge of a bar in a `master-stack` is held, as along its rule's axis elsewhere.
- PHASE-04, decided: mirrored twice, one of two bars that stood before the master can still stand there (RV-235). It follows from the design's rule for the index; its prose says they end up after. For audit: a word in the design.
- PHASE-04, deferred: IMP-178, a window of the left column becomes the master when the master's one-window group vanishes; older than the slice.
- PHASE-04, noted: a run made wholly of bars is gathered into an open container for an edit, which would then be the master. The keyboard cannot select one today.
- PHASE-05, decided (sub-orchestrator): two source commits, the signature change first and alone; the tests were written by hand, as a brief would have cost more than the work.
- PHASE-05, decided: the `stacking` is a required positional argument of `evaluate-cell`, `replan` and `plan-current-p`, so that no caller can leave it out. `plan-inputs` answers the owned windows for it and for the history until PHASE-07 filters the history.
- PHASE-05, decided: a shaded bar is hit with its rings, as any window's frame is, and so it stands in the way of a tile dropped beneath it.
- PHASE-05, decided: a shaded bar is no higher than its box, and a style with bars 0 high draws none.
- PHASE-05, noted: a pad that shows only shaded floats draws no dim, as one that shows only minimised tiles. The design is silent.
- PHASE-05, noted for PHASE-10: a resize by the pointer over a shaded float changes its stored box unseen. The design has no row for it.
- PHASE-06, decided (sub-orchestrator): `paint` takes the orientation as a required argument, so that a caller cannot leave it out.
- PHASE-06, decided: `bar-caption-window` reads the history for open windows and the stacking only when none is open; a plan made by `evaluate` alone has no stacking.
- PHASE-06, decided: the mark of a tab is read from the child in the container its bar names; the `:tab` bar holds no copy.
- PHASE-06, decided: the shipped style leaves `:bar-minimised` unset. The text for `docs/configuration.md` is PHASE-11's.
- PHASE-07, decided (sub-orchestrator): a window minimised in the cell that shows it is focusable nowhere, though a cell beneath holds it open: the cell beneath does not own it.
- PHASE-07, decided: the operation settles a seat by `departed-cell-p`, as every other write to the display, so a seat that remembers no open window in an overlay leaves it, even when an open one it never focused is there.
- PHASE-07, decided: a tier carries its suppressed windows (`tier-suppressed`), so that its readers do not depend on a stored plan older than a minimise.
- PHASE-07, decided: a refused focus says nothing, as for a window no cell shows.
- PHASE-07, noted: `group` towards a bar takes the next open window beyond it, since `neighbour-on` serves it too.
- PHASE-07, noted: EX-6's arrivals are tested through an attach; every other way takes its place from `entry-position`.
- PHASE-08, decided (sub-orchestrator): the script stands beside its chore, `.doctrine/backlog/chore/045/`: it is used once and is no part of `src` or `scripts`.
- PHASE-08, decided: one process holds the loop stopped and another, its guard, resumes it, since a process killed with -9 cannot clean up. The guard reads the outcome from the file's own header.
- PHASE-08, decided: after a failed run an empty file in the stable checkout makes `promote` refuse until the script runs again, so that a promotion that ends late cannot move the checkout alone.
- PHASE-08, decided: the script has a second form, `put FILE`, for the recovery by hand: shell steps typed while no key works could leave the loop stopped.
- PHASE-08, decided: a window no context holds is proposed 0 x 0 as well, by EX-3's words (every adopted window that river has not closed).
- PHASE-08, decided: the `minimised` field stands after `contexts`, empty when there is none, in events and in both queries.
- PHASE-08, decided: two fixtures in `t/context.lisp` mark their hidden windows as proposed, as when they arrived; what those tests expect did not change.
- PHASE-08, noted: a context that opens or closes with a minimised window in it gives no minimise or restore event: EX-5 asks for windows a context holds in both snapshots.
- PHASE-08, noted: `eae77224` was first made with one red test, mended and folded in before anything else was committed; no bookmark was on it.
- Checkpoint 1, decided (sub-orchestrator): the caption of a group with nothing open reads the stacking alone, against the decision of PHASE-06 above: the history is filtered, so it named a window by its place in the tree.
- Checkpoint 1, decided: an accordion with nothing open keeps no room for an open child (`:open-min` 0).
- Checkpoint 1, decided: `evaluate` states that its history is filtered by the caller, and checks nothing.
- Checkpoint 1, deferred: ISS-051, a seat that leaves an overlay for a context where it has never had the focus has no keyboard window, though one is open. What it should take is the user's to say.
- Checkpoint 1, deferred: ISS-052 and ISS-053, two faults of drawing that are older than the slice.
- PHASE-09, decided (sub-orchestrator): `restore-last` passes over a window that river has closed, as `detach-minimised` does, and neither it nor `focus-window` opens anything without a seat.
- PHASE-09, decided: a window that cannot float because it is minimised is refused before it is sent to the pins or a pad.
- PHASE-09, decided: the tests of the capabilities expect `:minimize` as well, as EX-9 asks: an expectation changed on purpose.
- PHASE-09, noted: from an overlay, floating or attaching a window that the current context holds minimised leaves it minimised there, and it takes no focus. The design is silent. For audit.
- PHASE-09, noted: a hint on a window that was minimised and restored applies again. The design says "suppressed since", and its reason is a target inside a minimised container.
- PHASE-10, decided (sub-orchestrator): "within the interval" is up to and with 220 ms, for a pair and for the pause alike, and "passes the threshold" is a straight distance of more than 8 pixels.
- PHASE-10, decided: a press region says whether its bar is a window's own title (`title-p`), and `press` holds that too: a tab and a folded strip cannot be told from a title otherwise. A folded accordion strip counts as a tab, so a double-click on it opens its child and no more.
- PHASE-10, decided: the seat keeps its gesture state in one slot, `clicks`; the arrival of the press still to be acted on is a second, `interaction-instant`, beside `shell-interaction`, so that no earlier test is edited.
- PHASE-10, decided: river names one bar a sequence, and the latch keeps the last, as its test says; EX-10's two presses are handled by two slow sequences.
- PHASE-10, decided: a container's bar focuses the last used of its open windows, by the order its caption is read in, so a pending preview counts. One test of SL-029 expected the first in tree order, and now expects this: an expectation changed on purpose, for reconcile.
- PHASE-10, decided: a lost hold is told by comparing the shade at the press with the shade at the release. Opened and minimised again within one drain, a float keeps its hold.
- PHASE-10, noted: a touch that presses another bar while the mouse holds a float takes the last press, and the release then does nothing.
- PHASE-10, noted for audit: a resize by the pointer over a shaded float still changes its stored box unseen. Neither a criterion nor the design has a row for it, so it stays as it was.
- PHASE-10, noted: RSK-012 (river reports no release when the button is up before the sequence of the press ends) now also covers a click on a float's bar, which would stay held.
- Checkpoint 2, decided (sub-orchestrator): a hint lapses when its target is minimised, as the design says "suppressed since"; before, it applied again after a restore.
- Checkpoint 2, decided: a client's request to be minimised waits its turn behind the commands already queued; that of a window not yet adopted is taken at once.
- Checkpoint 2, decided: `focus-window` refuses a window that has just closed, with a message, before it switches a context or shows a tier.
- Checkpoint 2, decided: any change of shade during a hold loses it, though it is changed back in the same drain. This replaces PHASE-10's decision.
- Checkpoint 2, deferred: ISS-054, for the user: tiling a pin or a pad's window that the context holds minimised.
- Checkpoint 2, noted: RSK-012 also covers a touch on a float's bar, which starts a hold that no touch release ends; older than the slice.
- PHASE-11, decided (sub-orchestrator): the cutover is rehearsed from `f21667b4`, the build that runs now, and no longer from the last commit of format 6.
- VH-2, 2026-12-18: step 4 failed (a minimised master-stack child left no bar; with every child minimised, nothing). The cause was the user's config, not the slice: `extend.lisp`'s IMP-120 prototype rebuilt master-stack's traits slot by slot and lost `:collapses`, `:style-params`, `:refit`, `:run-edge` and `:run-rule`; with no `:bar-height` each bar was 0 high. The shipped traits give the bars (checked in the model at 3840 × 2126). IMP-181 adds `rule-traits-with`; the config uses it. Steps 4 and 5 are to run again on a build that has it.
- VH-2, 2026-12-18: step 21 failed by its premise. mpv 0.42 on Wayland sends no `set_minimized` at startup for `--window-minimized=yes` (WAYLAND_DEBUG: only set_title, set_app_id, destroy). Set at run time over its IPC socket, it sends `set_minimized`, and `orrery tree` then shows the window minimised. The early request (before adoption) has no live client to show it; its unit test stands (`an-early-request-marks-the-occurrence-before-its-first-size`).
- Audit, the user's rulings (2026-12-18): a pointer resize on a shaded float's bar is blocked (`5ad398d0`); ISS-054 option 1, in this slice (fixed); the double-click interval is `*double-click-interval*`, 300 by default, 220 in the user's config (`6c3ea64e`); RSK-012's touch-while-mouse-holds case stays a known limit.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · status done; RV-246 reconciled by REV-043 (done); ISS-048 resolved; workspace `sl036-audit` rebased onto main 4b3d8b06, gate 23004/0, lint 0, integration 190/1249/0, perturb pass; not yet promoted

### Produced
- Inquiry: 13 questions, accepted by the user as sufficient to draft
- minted: DEC-316, DEC-324, DEC-325, DEC-326, DEC-328, DEC-331, DEC-333,
  DEC-335, DEC-336, DEC-343, DEC-344, DEC-345, DEC-346
- amended: DEC-326, one 0 × 0 proposal for a window never sent a size (user,
  2026-12-16)
- minted: IMP-171 — float titles by default, and their missing initial display
- minted: ISS-048 — a window that opens into a hidden pad does not start until
  the pad is shown; confirmed on a headless river
- design.md, reviewed on RV-214 (concluded, 40 findings, all verified)
- plan.toml, plan.md, commitment-ledger.toml (one variance, on C-058)
- RV-223, plan review of commitments (pi): 11 findings, all verified
- RV-224, plan review of sequencing (Codex): concluded, 13 findings,
  all verified
- SL-036 is sequenced after SL-037
- RV-232 to RV-243: the reviews of the phases and of the two checkpoints; all concluded
- minted: CHR-045 (the upgrade of the live session, done 2026-12-17), IMP-176, IMP-177, IMP-178,
  ISS-051 (ruled by the user, deferred), ISS-052, ISS-053, ISS-054 (fixed at audit)
- VH-2 (2026-12-18): IMP-181 (`rule-traits-with`, done), IMP-182 (centred master-stack, parked by the user)
- RV-246, the audit, with its reconciliation brief and outcome
- REV-043 (done): SPEC-002, SPEC-003, SPEC-005, SPEC-006, PRD-002; reconcile notes on DEC-034, 154, 156, 193, 194, 250, 326, 344; RSK-012's touch case accepted
- the documents: `docs/layout.md` § Minimised windows, `docs/keys.md` § Minimising,
  `docs/control-socket.md`, `docs/configuration.md`, `docs/session.md`, `docs/architecture.md`

### Learned
- Code findings the draft carries: § Critical re-read, below
- river starts a window only once a size or fullscreen is requested
  (`river/Window.zig`, `manageFinish`, the `.ready` state); until then it has no
  configure and a close request waits. It does not repeat a window's size to a
  restarted window manager
- Probed on a headless river (2026-12-16): one 0 × 0 proposal starts a window in
  a hidden pad, which stays hidden and can then be closed
- A config that rebuilds a rule's traits slot by slot silently drops later traits
  (VH-2 step 4); IMP-181, and the class with IMP-179
- mpv 0.42 on Wayland asks to be minimised only at run time, never at startup
- The integration suite needs a short `TMPDIR`: socket paths past the Unix limit
  fail the session-script tests

### Open
- The workspace's commits are rebased on main, not on it; landing and promotion are the user's
- IMP-176, IMP-178, IMP-182 (parked), ISS-051 (deferred), ISS-052, ISS-053, RSK-012 (mouse case)

## Design surface triage (exploring, 2026-12-16)

### Constraining governance

- ADR-001..005: river client; WM thread owns state; pure decisions below thin
  appliers; stored layout tree with rules, geometry derived into the plan;
  contexts × outputs — one tree per cell.
- DEC-154: per-occurrence state is a mark; marks belong to the occurrence.
- DEC-156: capabilities set — advertising `minimize` amends this decision.
- DEC-193 / DEC-194: restart persists marks on tree/floating children; a format
  change bumps `:format`, a mismatch discards the file.
- DEC-236: maximise preserves an eligible title; fullscreen clears bars — a
  minimised occurrence cannot also be a zoom subject.
- DEC-233: a bar gives way between its subject and items painted below it.
- DEC-224 / DEC-232: bars carry stable `child-bar-key`s.
- DEC-250: bar activation is shared by press and direction (stale function
  names noted for reconcile).
- REQ-038: the plan is pure, complete and exact; hidden entries keep their rect.
- RSK-001: a zero-area window can hold focus unseen.
- PRD-002 (glossary: shade, fold, shelve), PRD-003 (config is the prototype
  surface; no new default bindings in `src/`).
- POL-001 (zero warnings), POL-002 (default-perturbation run green);
  STD-001..003 (tests supply shipped config; behaviour over shape; shared test
  support in `t/fixtures/`).
- DEC-034: hidden overlay tabs stay mapped and are proposed — the constraint
  that forces a distinguishability decision for hidden-vs-minimised.

### Shaping decisions already agreed

- State is one more per-occurrence mark `:minimised` alongside zoom marks;
  persists in restart state (DEC-193).
- Scope is the occurrence: visible where attached; detach drops the mark with
  the occurrence; reattach / attach lands visible; `move-window` lands visible;
  an orphan cannot be minimised.
- A hidden client never holds focus; the bar is the selectable unit. Press,
  direction, explicit named focus restore and focus; pure cycling (MRU) skips
  minimised occurrences.
- Client `minimize_requested` affects the current context's occurrence only;
  an adopted window may arrive already marked; `capabilities.minimize` is
  advertised once honoured.
- Drag on a shaded float's bar moves the bar for now (IMP-151 OQ-4).
- Shelving is a vertical bar (rotated fold), long direction perpendicular to
  the collapsing axis — no separate tray, band or bar plugin.
- Restore movement mode is deferred to IMP-166 (prototype in config once the
  mark exists).
- A command detaches every minimised occurrence of the current context.
- Event stream publishes minimise/restore as snapshot differences.
- Vocabulary (shade, fold, shelve + minimised mark) is added to PRD-002 at
  reconcile.

### First inquiry pass (rev 24; extended by § Critical re-read)

All nine questions resolved; the managed design run holds the map. Scope now
matches DEC-316, DEC-324, DEC-325, DEC-326, DEC-328, DEC-331, DEC-333,
DEC-335 and DEC-336. The original draft questions below are retained as design
surface evidence, not as unresolved questions:

- Collapse geometry: rules own it; master-stack collapses rows with no master
  column when all are minimised; overlay hides without a handle; tabbed keeps a
  tab; accordion reuses strips; axis-less rules get a folded strip (DEC-316).
- Vertical bar: whole-picture −90° rotation, bottom-to-top; thickness is
  `:bar-height` override else style bar height (DEC-324).
- Mark: `:minimised :on/:off` on occurrences, absence = not minimised; not a
  zoom. Persist via existing marks, bump restart format from landing baseline
  (DEC-325).
- Zoom/proposals: suppression preserves zoom intent, suppresses active content,
  zoom and descendant size proposals; ordinary hidden tabs retain proposals
  (DEC-326).
- Focus: one ancestor-aware suppression predicate; ordinary navigation skips,
  stored history retained; explicit focus restores target and ancestor path
  (DEC-328).
- Container bar activation: restore group, focus most recent eligible
  descendant; all descendants independently minimised leaves their marks intact
  and focuses none (DEC-331).
- Direction skips minimised bars (DEC-328, DEC-346); labels and presses share
  subject resolution; container caption has a fallback without active content.
- Bulk detach: current context only, detached only; all suppressed descendants
  including a minimised container's contents; selection ignored; no client
  closed (DEC-335).
- Client request: presented owning occurrence only; pre-adoption one-shot intent
  consumed on the destination chosen by placement or claim before rendering or
  focus; not client-wide; advertise capability (DEC-336).
- Float gestures: click restores promptly on release without drag; double-click
  applies the opposite of the state at first press; drag threshold commits and
  cancels click recognition, moving shaded bar without restoring or focusing
  hidden client (DEC-333).

### Critical re-read (2026-12-16, run revision 29)

A second agent checked the nine decisions against the code and the user's
replies. Four questions were added and answered: DEC-343, DEC-344, DEC-345,
DEC-346. Findings the draft must carry:

- `tile-under-title` puts a float's title above its box, so H5's "bar at the
  box's x/y" is wrong: the bar would jump on shading, and the second press of a
  double-click would land in the client.
- `reitem` gives a container no marks, and `normalise-child` keeps the inner
  child's: both drop a container's `:minimised` today.
- `entry-position` takes the most recent tile of the stored history unfiltered,
  so an arrival could land inside a minimised container.
- The restart format is 6 now (SL-035); the research says 4.
- `run-h` columns have their own widths (DEC-306); DEC-316 predates that.
- `plan-neighbour` already offers a folded leaf's strip as a candidate, so H8 is
  wrong, and the directional skip needs a filter.

### Defaults accepted with the sufficiency summary (2026-12-16)

Not asked as questions; the user accepted them in the summary as the draft's
starting point, easy to change:

- **Resizing:** an edge beside a minimised tile resizes the nearest open windows
  on either side.
- **Swapping:** a minimised tile keeps its slot, so swap commands and drops can
  trade places with it. Marks travel with their windows.
- **Gesture limits:** the double-click interval and the drag threshold are fixed,
  with no new settings.
- **Events and queries:** the event stream reports minimise and restore per
  context, and the window queries show the state, so pickers can use it.

### Open questions (design must settle)

Superseded by the resolved inquiry above; retained for chronology.

1. Where collapse geometry lives: shared rule helper vs evaluator pre-reserve
   vs per-rule handling; and what minimise means in accordion, run-h (camera)
   and an axis-less user rule.
2. Vertical bar representation: new request kind vs orientation field; picture
   step vs `:text` orientation; rotation binding in cairo; label direction;
   thickness token (style or fixed relation to bar height); whether a minimised
   container's bar rotates too.
3. Mark vocabulary and format number: widen `marks-p` to `{:minimised}` or
   generalise; bump `:format` 4→5 or stay 4.
4. Zoom / active precedence: exclude minimised occurrences from
   `active-child`, `zoom-subjects`, `recent-entry-window`.
5. Propose policy: which hidden entries still receive `:propose` (hidden
   overlay tabs do; a minimised client must not get dimensions).
6. Focus fallback and skip list: the one visibility predicate and its call
   sites (cycling, `take-focus`, focus history, `focus-last`).
7. Direction onto a minimised leaf's bar: generalise `bar-destination` from
   folded containers to a strip over any subject.
8. Detach-all-minimised: current cell only (DEC-093); detach only; interaction
   with selection/focus.
9. Adoption of a client request arriving before manage: `minimize-requested-p`
   flag beside `fullscreen-requested-p`, consumed when placed.

### Rotation chrome spike (inq-2, thickness input to inq-1)

Script `.doctrine/state/slice/036/spike/rotation-spike.lisp`, image
`.doctrine/state/slice/036/spike/rotation-spike.png`. Throwaway: loads the real
system, calls the real `orrery.wm::paint-step`, adds only local `cairo_translate`
and `cairo_rotate` bindings and a PNG writer. Bar height 22, font size 18,
family Hasklug Nerd Font Propo (the jail lacks ZedMono; metrics differ slightly
from the user's font, mechanism does not).

1. **Whole-picture rotation works through the existing paint path.** Two cairo
   calls before the steps (`translate` then `rotate(float ±pi/2)`) paint an
   unmodified horizontal picture into a vertical box: -90° reads bottom-to-top,
   +90° reads top-to-bottom. No change to `:text` or `text-steps` /
   `tab-face-steps`; the orientation belongs to the bar/chrome item (or a
   rotate step carrying its box), not the text primitive. The existing clip
   rects rotate with the context; long labels clip at the strip's end without
   spilling.
2. **Fit at bar thickness.** `cairo-font-extents` for Hasklug 18: ascent 18,
   descent 5, sum 23. In the horizontal bar (22 high) label ink spans y 4..21,
   touching the bottom edge (descender); the rotated strip inherits the exact
   same tightness (ink across 18px of a 22px thickness, touching the descender
   side: x 4..21 at -90, x 0..17 at +90). At thickness 20 ink fits 16px and
   touches; at 26 it has 5/2px margins. Rotation introduces no fit penalty:
   strip thickness = style bar height is the natural token, and bar height is
   already the thing that makes labels tight horizontally. Centring along the
   strip's length is unchanged (inset = font-size/2 at each end).
3. **Direction is a pure UX choice** between -90 (bottom-to-top) and +90
   (top-to-bottom); both render correctly and are equally cheap.

Feeds inq-1: collapse thickness = params `:bar-height` else style bar-height
(same override convention as `tab-reserve`), no new token.
Feeds inq-2: recommend whole-picture rotation carried by the bar/chrome item;
no `:text` orientation field, no new step.

### Risks / hazards

- H1: new mark key makes an old binary reject the saved file (shape unchanged
  but `marks-p` refuses the key) — format bump decision.
- H2: a minimised occurrence could become active tab or zoom subject while
  hidden.
- H3: collapse cannot be a post-pass: rules own geometry, and `master-stack`
  ignores master weight, `run-h` has fixed columns + camera, `overlay`/`tabbed`
  have no axis, accordion already folds non-active children above/below.
- H4: "do not propose to hidden client" conflicts with hidden overlay tabs
  which must still be proposed (DEC-034).
- H5: a shaded float's stored fractional box must not move; the placement
  collapses to bar height at the box's x/y so the existing drag works.
- H6: vertical bar touches chrome spans/regions/steps, drop/giving-way edges,
  painter, and needs a cairo rotation binding; text steps are unoriented.
- H7: press regions carry no action; `press-chrome` must look up the occurrence
  and clear the mark before focusing.
- H8: `folded-container-rects` only admits container bars; direction currently
  cannot reach a folded leaf.
- H9: `showing-cell`/`held-windows` are membership tests; minimising must
  clear or prevent focus on the hidden client (RSK-001).
- H10: batch detach should call `detach-from-context` once over the list, not
  per window; scope is one cell today (DEC-093).
- H11: `move-to-context` carries all marks today — must drop `:minimised` on
  arrival.
- H12: `minimize_requested` can arrive before adoption (no occurrence yet);
  current-occurrence-only means `client-requests` is not reused unchanged.

### Assumptions carried

- Hide/show in the plan and `window-render-operations` needs no new applier
  (verified in research).
- Per-child bars and the title-bar mechanism from SL-024/SL-026 are reusable
  for the minimised handle.
- A context holds one cell today, so "current context" is unambiguous.

### Settled: inq-1 (DEC-316)

Collapse geometry lives in the rules, through one shared fixed-extent split
helper; a minimised child takes a fixed extent equal to the strip thickness
(params `:bar-height` else style bar height) and its placement carries a strip
request with the collapse orientation. Master-stack collapses every child
vertically; master = first non-minimised child; a minimised master joins a
stack as a row at its child-order position; when all children are minimised
there is no master column and all are bar-height rows from the top in one
full-width column. Refusing the last non-minimised child was rejected: closing
the last non-minimised window creates the same master-less state anyway. Overlay
minimised children are hidden placements with no bar (option 2a). Tabbed keeps
the child in the shared tab bar (differentiated; chrome in inq-6). Accordion
reuses its folded strips; all minimised → strips from the top. Axis-less/custom
rules fall back to a bar-height fold over their own placement slot. Run-h
minimised columns narrow to thickness; run-extent sums actual column widths.
User confirmed master-stack amendment + 2a, and offered sole-master refusal only
if simpler; it was not simpler.
