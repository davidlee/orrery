# SL-058: tests that existed before the slice and whose assertion changed (PHASE-17/EX-7)

Base 5c255043, compared form by form with 72a2fc90.

5395 tests existed at 5c255043. At HEAD 4988 are identical after normalising; 348 changed mechanically (names, arguments, `+1` on minted ids); 33 kept their name and changed in assertion or in the shape they are given; 16 are renamed and nothing else; 9 are renamed and changed; 1 is merged into another (its content is kept). None was removed without a successor.

A further 47 tests (at least) read as before, but for names, and assert through a table or helper that changed: "Through a shared table or helper" below.

Classes: **shape** the same fact in a new data shape; **design** the slice means to change it; **ruling** a user ruling; **stronger**; **LOOSENED**.

## Changed in the test itself

### t/events.lisp, t/events-headless.lisp

| Test | Before, after | Why | Class |
|---|---|---|---|
| `each-change-in-one-fact-sends-its-one-event`, now `…-sends-its-events-and-no-other` | exactly the one event; now exactly the listed events, an `outputs` event before the row's own where the display shows another context or pad | design, "The state feed"; PHASE-16 note | design |
| `every-event-in-the-table-has-a-pair`, `the-facts-of-an-event-are-the-tables` | read one expected event for each row; now all of them | the same rows | shape |
| `the-first-change-is-one-snapshot-event` | the whole snapshot event; now with `:outputs` | PHASE-16 | design |
| `the-order-within-one-change` | the whole ordered list; now with an `outputs` event, and `:output` in three events | PHASE-16 | design |
| `switching-to-a-context-with-its-floats-hidden-tells-the-floats-tier` | two events; now an `outputs` event first | PHASE-16 | design |
| `a-window-minimised-on-arriving-on-the-other-monitor-gives-no-mark-event` (the slice's own, PHASE-16's; not one of the 5395) | two `layout_changed`; now a `window_changed` before them | user ruling 12 | ruling |
| `event-line-for-each-event` | the exact JSON of each row's first event; now of its last, with `output`; 8 rows more. That nothing else is sent is asserted by `each-change-…` | PHASE-16 | design |
| `event-line-of-a-snapshot`, `each-time-in-a-line-has-its-own-offset` | the exact JSON; now with the `outputs` field | PHASE-16 | design |
| `the-first-unknown-event-name` | the exact list of names; now with `outputs` | PHASE-16 | design |
| `focus-is-the-keyboard-not-the-history` | focus entry `(context . window)`; now `(context monitor window)` | PHASE-18 note | shape |
| `the-stream-matches-the-commands` | every event of a script in order, and events for each context: alpha 23, beta 13, blank 6; now four `outputs` events more, and 25, 14, 7. It waits first until the display is matched | PHASE-16 note | design |

### t/zoom.lisp, t/plan.lisp

| Test | Before, after | Why | Class |
|---|---|---|---|
| `arrange-records-the-zoom-it-told-each-window`, `a-second-arrange-with-nothing-changed-sends-no-zoom-operation`, `arrange-ends-a-maximised-zoom-before-it-starts-a-fullscreen-one`, `a-window-that-leaves-the-shown-plan-is-sent-nothing-and-keeps-its-informed-zoom` | the informed zoom is `:fullscreen`; now `(:fullscreen . output)` with the right output | PHASE-04/EX-6 | stronger |
| `a-window-informed-what-the-plan-shows-gets-no-operation`, `every-window-of-the-plan-is-brought-to-its-own-zoom`, `a-window-the-plan-does-not-hold-gets-no-operation`, `ending-a-fullscreen-float-that-has-no-area-exits-and-hides-it-without-proposing-or-positioning` | the input is that pair; expected values as they were | PHASE-04/EX-6 | shape |
| `removing-the-laid-out-output-records-fullscreen-lost-and-sends-no-zoom`, now `removing-an-output-records-fullscreen-lost-for-what-was-told-of-it-alone` | the same three checks, now for the removal of either of two displays, each with a fullscreen window; the other window's zoom stands | design, "Tests"; PHASE-04/EX-9 | design, stronger |
| `removing-another-output-changes-no-informed-zoom` (merged into the one above) | removing an output that showed nothing: no request, zoom as it was, and no zoom call at all in the next arrange. Now the other display shows a window, which does get calls; no call is about the window that stays | PHASE-04/EX-9, VT-6 | design |
| `removing-the-laid-out-output-records-fullscreen-lost-for-a-window-in-a-hidden-context`, now `removing-an-output-…` | the same; and the window told of the other output keeps its zoom | PHASE-04/EX-9 | stronger |
| `a-lost-fullscreen-the-client-still-asks-for-starts-again-on-the-surviving-output`, now `…-display` | the same calls; the window is in both displays' cells and the displays are settled first; its rect is checked too. `a-fullscreen-moves-to-the-surviving-output-with-its-window` has a window that was on the lost display alone | PHASE-04/EX-9; PHASE-13 note | design |
| `a-lost-fullscreen-ends-with-inform-not-fullscreen-alone-when-the-client-stops-asking` | assertions as they were; premise as in the row above | the same | design |

### t/layer-shell.lisp

| Test | Before, after | Why | Class |
|---|---|---|---|
| `one-layer-output-per-output-and-the-laid-out-one-is-default`, now `…-the-focused-monitors-is-default` | expected requests as they were; the default is the output of the focused monitor, no longer the first sized one | PHASE-13/EX-5, VT-5 | design |
| `default-follows-the-laid-out-output`, now `default-follows-the-focused-monitor` | the default moves to the other output when the first is removed; now it moves with the focus, and after a removal once the displays are settled. Before, the **whole** of what was sent was one `set-default`; at 72a2fc90 only the `set-default` requests among it were compared: **loosened** with no reason given, and hiding nothing. 366b76e2 compares the whole again, in every call | PHASE-13/EX-5, VT-5 | design; loosened, repaired |

### Elsewhere

| File | Test | Before, after | Why | Class |
|---|---|---|---|---|
| t/cell.lisp | `render-records-the-cell-it-drew-even-with-an-empty-plan` | record `(cell . :tiled)`; now `(cell :tiled monitor windows…)` | PHASE-04/EX-5 | stronger |
| t/context.lisp | `a-context-switch-leaves-the-rendered-cell-until-render-draws-the-new-one` | the same | PHASE-04/EX-5 | stronger |
| t/tiers.lisp | `render-records-the-layers-it-drew` | the same | PHASE-04/EX-5 | stronger |
| t/drag-session.lisp | `a-drag-starts-only-when-every-tier-it-looks-through-is-as-render-drew-it` | finds the record to leave out by its first two parts; a new check that one was left out | PHASE-04/EX-5 | shape, one check more |
| t/properties.lisp | `invariant-4-sees-a-blank-middle-context-and-a-last-one-that-is-not-blank` | a new check: a blank context that is shared or held is allowed | PHASE-05 note (VA-1) | design |
| t/restart-state.lisp | `the-restart-state-format-is-fourteen`, now `…-fifteen` | 14; now 15 | PHASE-10 note | design |
| t/restart-state.lisp | `the-formats-read-are-eight-to-fourteen`, now `…-fifteen` | 8 to 14 out of 0 to 15; now 8 to 15 out of 0 to 16 | PHASE-10 note | design |
| t/restart-state.lisp | `the-ids-of-a-saved-state-are-every-context-container-and-window-id` | the exact set; now with the monitor `"m"` | PHASE-10 note | design |
| t/restart-state.lisp | `an-embed-round-trips-with-its-place` | `(:embed "ctxb")`; now `(:embed "ctxb" "m")` | design, "An embed names a cell" | stronger |
| t/restart-state.lisp | `a-snapshot-rebuilds-from-its-saved-state-to-an-equal-one` | focus as pairs; now with the monitor | PHASE-18 note | stronger |
| t/restart-state.lisp | `a-nameless-pad-joins-the-sequence-with-a-note` | the pad keeps its tree; now its floats too | no note or criterion; one check more | stronger |
| t/restore.lisp | `the-focus-of-a-snapshot-is-by-context-id-most-recent-first`, now `…-by-context-and-monitor-id-…` | pairs; now with the monitor | PHASE-18 note | stronger |
| t/restore.lisp | `an-occurrence-in-a-cell-of-no-context-is-dropped-from-the-focus` | the same | PHASE-18 note | stronger |
| t/restore.lisp | `hiding-a-pad-publishes-though-nothing-else-changed` | nothing but the snapshot's pad differs; now nothing but its monitors, where the pad is. A change of another fact of the monitor would pass this control; that the pad changed is asserted beside it as before | design, "Shapes in the code" | shape |
| t/seat.lisp | `river-seat-wl-seat-binds-through-the-seam` | the binder is called with 42; now with 42 and `wl:wl-seat` | PHASE-01 note | stronger |
| t/session.lisp | `bind-named-binds-a-wl-seat-by-its-global-name` | seven checks in place; the same facts in `check-bind-named`, which the `wl_output` test shares | user ruling 3 | ruling |

## Renamed, nothing else

- t/cell.lisp: the eight `place-in-context-…`, now `place-in-cell-…`
- t/pads.lisp: the five `wm-pad-summoner-…`, now `pad-summoner-…`
- t/zoom.lisp: `move-window-to-context-carries-the-marks-to-a-new-occurrence` and `move-window-to-context-leaves-an-existing-destination-occurrence-its-own-marks`, now `move-window-to-cell-…`
- t/commands.lisp: `toggle-floating-in-context-answers-whether-it-changed-the-cell`, now `toggle-floating-in-cell-…`

## Through a shared table or helper

| Table or helper | Before, after | Base tests | Why | Class |
|---|---|---|---|---|
| `silent-changes` (t/fixtures/events.lisp) | the row "another pad, shown" sent nothing; it now sends `outputs` and is a row of `event-changes`. New rows: a window goes out of sight, or comes into it | `changes-that-send-no-event` | PHASE-16 note | design |
| `layout-changed` (t/events.lisp) | the whole event; now with `:output "DP-1"` | `the-order-within-one-kind-of-containers`, `a-change-deep-in-a-tree-lists-one-container`, `each-part-of-a-container-counts`, `a-window-opened-in-a-known-context`, `a-container-that-left-is-shown-only-by-its-parent`, `a-window-river-has-not-identified-has-no-event`, `changes-in-two-contexts-give-two-layout-changed-events` | PHASE-16 | design |
| `item-holds-p` (t/fixtures/events.lisp) | every id must be there; `:pad` may be NIL. Only the items of `outputs` have that key, so nothing older is accepted more easily | `the-facts-of-an-event-are-the-tables` | PHASE-16 | design |
| `*zoom-transitions*` (t/plan.lisp) | `:fullscreen` informed; now with its output, and a row for another output | `each-transition-ends-the-informed-zoom-then-starts-the-desired-one` | PHASE-04/EX-6 | stronger |
| `*facade-exports*` (t/layers.lisp) | `wm-area` is exported; now it must not be | `facade-exports-public-api` | design, "The area of a cell"; PHASE-04 note | design |
| `*participating-types*` (t/scope.lisp) | the types whose slots must be classified; now with `monitor` | `every-writable-slot-of-a-participating-type-is-classified`, `a-classification-names-only-slots-its-type-has` | design, "What a rollback puts back" | stronger |
| `sequence-defect` (t/properties.lisp) | a blank context in the middle must be the current one; it may also be the shared one, or held. With one display and no hold, all that the older property makes, the shared context is the current one: the rule is as strict as before | `the-context-invariants-hold-after-every-step`, `the-checkers-accept-a-good-observation` | PHASE-05 note (VA-1) | design |
| `is-refused-unchanged` (t/fixtures/command-table.lisp) | `context-state` is equal after a refusal; now every owned slot too | 27 | PHASE-06/EX-12, VT-8 | stronger |
| `unsaved-changes` (t/fixtures/restart-state.lisp) | one row more: the output that shows a window | `snapshots-differing-in-an-unsaved-fact-are-unequal-but-encode-the-same`, `a-change-to-nothing-saved-is-not-written`, `a-saved-change-then-an-unsaved-one-writes-the-saved-change` | PHASE-16 | stronger |
| `live-pad-dim-surface`, `live-bar-key` (river tests) | the chrome keys `(:pad-dim)` and `(:bar id)`; now a pad dim of any monitor, and a bar on the focused one | `toggle-show-pad-launches-hides-and-shows-a-real-terminal`, `chrome-failures-are-contained`, `a-bar-keeps-its-surface-when-a-container-is-made-before-it` (and two with changed text) | design, "Keys of chrome" | shape |

Helpers that changed what a test is given, not what it asserts:

- `exit-session-sent` and `exit-session-outcome` (t/commands.lisp, four tests) bind `*wm*` round `manage`, since 2e9d6fe6. PHASE-13's note gives the reason: with `*wm*` unbound a failed settling is contained and unseen.
- `header-literal` writes format 14, no longer the current one, since `body-literal` names no monitor. So the older tests of what the reader refuses now show it for an old file; PHASE-10 and PHASE-11 have their own for format 15 (`each-monitor-check-is-made` and those after it).
- `saved-state-form` leaves the monitor out of what it compares. The older facts are all still compared; `a-decoded-file-keeps-its-monitor-…`, `the-file-holds-the-pad-of-each-monitor` and `a-snapshot-of-two-monitors-comes-back-through-the-body` check the new ones.
- `*render-requests*` records `set_clip_box` too, so a test that compares everything sent at a render also refuses one with a single display (stronger).
- `context-attribute-changes-reach-the-event-stream` and `context-attribute-lifecycle-events-through-socket` wait for the display before they subscribe, as `the-stream-matches-the-commands` does.

## As they were

The seed, the 300 trials and the generators of the property tests (some moved to t/fixtures/random-trees.lisp, unchanged); every other invariant; every time limit, and the budget of the river suite. No `signals` was narrowed or widened. The only surviving test with fewer checks in its own text is the one of user ruling 3, whose checks are in its helper.

## Changed by the audit's repairs (RV-329)

Against 672551ef, head a0e3c1d9. Older than the audit means written before it, most by the slice itself.

| Test | Change | Finding |
|---|---|---|
| `what-nothing-is-owed-to-is-dropped` | DP-2 is known in every row; it was known only while something was owed | F-2, ruling 2027-01-02 |
| `settling-fault` (t/display-properties.lisp) | the order of use must be exactly as it was; monitors could disappear from it | F-2 |
| `displays-that-go-and-return-in-any-order-end-as-they-began` | a root's rule and params are compared only where the cell has tiles; ids, floats and guests everywhere. **Looser**: the audit's choice, with the reset to the default rule; not put to the user | F-3 |
| `a-blank-host-shows-the-group-alone-and-is-blank-again` | replaced by `what-enters-a-blank-host-enters-whole` | F-3 |
| `a-reference-that-leads-nowhere-costs-only-itself-and-the-pads-note-is-said-once` | the displays are settled before the assertion on the guest; the assertion is unchanged | F-12 |
| `an-embed-that-would-show-its-own-cell-shows-nothing` | asks the switcher, so that it fails without the guard | F-21 |
| a test of the decoder that calls `upgraded-body` | one dead `(is (null problem))` removed | F-8 |
| the display property test | runs past 120 seeds until it reaches every event, at most 1000 | F-14 |
| `a-monitor-added-while-held…` (t/monitor.lisp) | `*wm*` bound, so a failed settling is seen | F-17 |

Tests gone:

- with forgetting (F-2): `a-display-whose-cell-holds-a-window-is-needed`, `a-display-is-forgotten-once-nothing-needs-it`, `no-display-is-forgotten-while-an-output-may-be-it`, `a-forgotten-display-leaves-nothing-behind`, `paste-embed-of-a-display-that-is-gone-chooses-as-embed-context-does`;
- with the guards (F-13): `what-is-owed-to-some-of-the-returning-is-owed-to-them-alone`, `a-displacement-without-the-ids-that-are-taken-keeps-the-others`, `a-window-of-an-overlay-owed-to-two-displays-comes-back-to-one`, `a-container-that-is-live-elsewhere-comes-back-with-a-new-id`;
- with `settled-references` (F-12): the cases moved from t/restart-state.lisp to seven tests in t/restore.lisp; the two tests about the function itself have no successor;
- `two-displays-are-laid-out-from-the-start` (F-17), the start of two other river tests.

Helpers that several test files use moved to t/fixtures, those of several displays to `t/fixtures/displays.lisp` (F-16): a pure move.
