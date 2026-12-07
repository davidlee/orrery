# Implementation Plan SL-016: Floating core: per-window fractional boxes above the tiles, published in the plan

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Nine phases, built from the bottom up. Each phase ends green. The design
estimated six to eight phases. The plan uses nine so that no phase mixes a
pure refactor with new behaviour, and so that the toggle phase stays small
enough for one session. PHASE-09 was split out of PHASE-05 in plan review
(RV-073 F-4). It runs between PHASE-04 and PHASE-05, so ids do not follow
execution order.

```text
01 pure foundations ─► 02 state + membership ─► 03 rule plan ─► 04 zoom
                                                                     │
                                       09 entry position, moves ◄────┘
                                                  │
                                            05 the toggle
                                             │         │
                                  06 focus layers   07 stacking, render, pointer
                                                       │
                                                  08 shadow
```

`commitment-ledger.toml` maps each design commitment to the exit criteria
that satisfy it.

## Sequencing & Rationale

**Pure first, with no behaviour change (01).** The geometry helpers,
`padded-area`, the plan's `tree` and `floating` slots, the `item-entries`
refactor and the style values change nothing a user sees. Two regressions
guard this phase: every plan fixture gives the same entries, and existing
`plan-current-p` callers pass the empty floating input. Landing these first
keeps the later phase diffs about floats only. RV-071 F-9's control
criterion goes here because this phase adds the three style values.

**State before plan (02 → 03).** `show-floating` consumes `floating-input`,
so the cell's list and the window's box must exist first. Membership readers
switch to `cell-windows` in 02, with the state. Phase 05 is the first that
can make a float through a command, and a float that `cell-holds-p` did not
see would break focus and reap.

**Floats without the toggle.** WM-tier tests build floats directly with
`make-test-wm :floating`, a shared helper that 02 adds. So zoom (04) and
the stacking and pointer work (07) do not wait for the toggle. Only tests
that exercise the toggle itself wait for 05. They are named in 05's exits:
the five-step one-window zoom path, and the `focus-window` recovery from
`unsendable-float`.

**Zoom before the toggle (04 → 05).** Two toggle tests need zoom of floats.
One checks that a maximised tile floated stays maximised. The other checks
that a fullscreen tile with no room does not float.

**Entry position before the toggle (09 → 05).** Unfloating goes through
`entry-position`, and so do adoption, attach and context moves. None of them
needs the toggle, so they form their own phase. WM-tier move tests build
floats with `make-test-wm :floating`.

**Focus layers after the toggle (05 → 06).** The layer commands are only
reachable once floats can be made. 06 is placed straight after 05 so that
tree-edit commands are guarded early. Before 06, a tree edit run while a
float has the focus is unguarded. From 03 until 06 and 07, `plan-neighbour`
and `hit-tile` treat floats as tiles: directional focus can land on a float,
and a drag can start on one. A build between those phases behaves wrongly
there, and nothing is corrupted (RV-073 F-6). Nothing ships between phases.

**Stacking, render and the pointer together (07).** All three read the
float order of the shown plan. Stacking raises floats in plan order. The hit
test takes floats in reverse plan order. Doing them in one phase gives one
place where that agreement is made and tested. 07 depends on 05 only for its
WM-tier tests that use the toggle and `focus-last`.

**Shadow last (08).** Nothing depends on it, and the design names it as the
part to cut if the slice must shed work. It is also the only part that sends
a request orrery has never sent (`get_decoration_below`). Its integration
witness follows RV-071 F-6.

**Integration tests** go in the phase that first makes their behaviour
possible: the toggle, area-change, overhang and fullscreen tests in 05;
the click over a float in 07, which needs the raise list; the shadow tests
in 08. Per the design, the integration tier covers only what river alone
can show.

**Criterion 4's integration test changes the layout area by a live
`set-style` of the padding, not by resizing an output.** The suite has no
way to resize a headless output. A box is a fraction of the padded area, so
a padding change runs the same path. The user chose this on 2026-12-07
(RV-073 F-1). The commitment ledger records it as a variance.

## Notes

- **Name clashes found at planning.** The test package uses `orrery.wm` and
  `orrery.model`, so a test helper with the name of an exported model
  function would redefine that function. Two clashes exist:
  - `padded-area` in `t/properties.lisp` is the same idea as the new model
    function. 01 deletes the test copy (STD-003, one helper per idea).
  - `entry-position` in `t/chrome-headless.lisp` is a different idea. 05
    renames the test helper.
- **Shipped bindings.** `Super+v` (05) and `Super+Shift+v` (06) are
  verified by reading (VA), not by test. STD-001 and the perturbation run
  forbid a test that pins a default.
- **Foreign edit in flight.** Another session has uncommitted changes to
  `src/commands/commands.lisp`, including the root keymap. `Super+v` and
  `Super+Shift+v` were free when this plan was written. Check again at 05
  and 06.
- **Hint rule.** 05 makes a split hint apply when its target is the tiled
  anchor (DEC-190). ADR-004 § 4 and DEC-025 are amended at reconcile, not in
  a phase.
