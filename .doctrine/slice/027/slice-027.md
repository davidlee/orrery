# Directional focus reaches a folded container's strip

## Path

A **prototype run** (`PROTOTYPE.md`), in service of IMP-135. No managed design
run, no plan phases, no criteria ids: this folder holds `design.md`, `plan.md`
and `notes.md` written by hand, and the change reaches `src/model` so the config
rung does not apply. `doctrine slice status` is moved by hand; the ending — keep
in place or re-slice — is the user's decision, taken against review.

## User Impact

With the focus on an accordion's open child and a container folded below it,
`Super+Down` focuses the folded container's active window, which expands it —
what a press on that strip already does. Today the key steps over the fold to
whatever window lies beyond, or does nothing.

## Context

IMP-135 has the ruling (user, 2026-12-11): direction onto a strip does what a
press on the strip does. The press path is written: `bar-activation`
(`src/model/chrome.lisp:919`) resolves a bar whose subject is a container to
`(active-window subject plan)`, and `press-strip` (`src/wm/seat.lisp:129`)
focuses it. What is missing is only the picker's inventory.

Probed against the model on 2026-12-11 (`history (a)`, the wide area):

    (tabbed () a b c)                  bars: (:tab container)    items: a
    (tabbed () a (accordion () b c) d)  bars: (:tab container)    items: a
    (accordion () a (tabbed () b c) d)  bars: (:title a)
                                             (:strip container)
                                             (:strip d)          items: a d

So `d`, a folded **leaf**, is already an item: its strip's subject is the window
itself, `window-bar` (`chrome.lisp:373`) finds it, and `plan-item-frames` admits
a hidden window that publishes its own bar. The fold that holds a **container**
is the whole gap, because the strip's subject is the container and no window
inside owns that bar.

## Scope & Objectives

One entry added to the picker's inventory: a folded container's strip stands for
its active window, the window its press would focus. `plan-neighbour` needs no
edit. See `design.md` § 2.

## Non-Goals

- **Movement within a tab bar.** An unfolded container's `:tab` bar has one
  entry rect per child; its active tab is already the full pane's item and a
  press on a tab does nothing (`bar-activation` accepts `:strip` only, IMP-067).
  Direction onto tab entries would make focus do more than a press; hidden tabs
  keep needing `focus-next` and IMP-032/IMP-067.
- Reworking the item inventory itself, or the bar model (SL-024's ground).
- The label, the press and the drawing of a strip: all unchanged.

## Summary

`bar-activation`'s container resolution becomes a function with two readers; the
second reader is `plan-item-rects`. Tests first, in `t/chrome.lisp` beside the
accordion neighbour cases; gate and perturbation green; a live check with the
user's own layout; the outcome harvested onto IMP-135.

## Follow-Ups

- **IMP-067** (a tab entry takes a press) is the prerequisite for direction onto
  tab entries, if that is ever wanted.
- DEC-027's "visible plan entries only" gains a reconcile note: the strip is the
  visible entry, standing for the window it names.
