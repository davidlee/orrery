# Plan — directional focus reaches a folded container's strip

**Abbreviated, informal.** Prototype-run plan: ordered steps, a verification
each, no phase sheets, no criteria ids. Design is `design.md`; scope is
`slice-027.md`.

Unit witnesses live in `t/chrome.lisp`, beside
`focus-crosses-the-borders-shared-inside-a-gapped-layout` (line 3218), because a
bar needs an evaluated plan under a style: `barred-plan`
(`t/fixtures/plans.lisp:39`). `t/neighbour.lisp`'s `plan-from-literal` cannot
make bars. Command witnesses live in `t/commands.lisp`, under the existing
focus/group tests.

## 1. Red: the picker reaches a fold when asked

`t/chrome.lisp`, the card's witnesses at `history (a)`:

    (accordion () a (tabbed () b c) d)     down from a -> b, up from d -> b
    (accordion () a (accordion () b c) d)  down from a -> b
    (accordion () a (share-v () b c) d)    down from a -> b

and the discriminating one: at `history (c a)` down from `a` is **`c`**, the
window the strip's press would focus — not `b`, which is what picking the first
descendant would give.

*Green when:* they fail now, and the failure is "answered `d`" (or nil) rather
than a condition — the step over the fold, named.

## 2. Red: the boundary, in the same fixtures

- **Without the opt-in**, the same plan answers `d` from `a` — the picker is
  unchanged for every other caller.
- **`group-down` keeps today's answer** at `history (c a)`: `a` groups with `d`
  and the tab group keeps both tabs. Pinned against the literal the run prints.
- **Origins are unchanged**: right from a hidden `b` in
  `(accordion () a (share-h () b c) d)` is `d`.
- **A tab bar gains nothing**: `(tabbed () a b c)` has no `:strip` bar, so no
  entry appears and direction onto it lands on the active pane as today. Probe
  the bars first; if there is nothing to add, say so rather than write a test
  that cannot fail.

`t/commands.lisp`'s `command-wm` takes one focused window; the command witnesses
need a focus history, so extend it to accept a list, as it already accepts a
symbol. One line, backward-compatible.

*Green when:* every guard is green and no existing test was edited to suit the
change. An edit that has to be made is a behaviour change to justify in
`notes.md`, not a test to nudge quietly.

## 3. Green: one resolution, one opt-in

`box-rect` beside `rect-box`, `bar-window` out of `bar-activation`,
`folded-container-rects`, `plan-neighbour`'s `:into-folds`, the flag through
`focused-neighbour`, `focus` opting in. Per `design.md` § 2, § 5, § 6.

*Green when:* steps 1 and 2 pass, `bar-activation`'s existing tests are
untouched, and the compile has zero warnings (POL-001).

## 4. Gate: suite, lint, perturbation

`just gate` (unit suite, zero warnings) then `just perturb` (POL-002).

*Green when:* both green; the perturbation's style run covers the bar geometry
the new entry reads.

## 5. Human probe (VH)

Hot-load into the running session and use the user's real layout: focus down
from the accordion's open child with the `share-v` folded below it, then down
from the big tab group into the accordion. Say whether the fold reads the way
the eye expects, and whether reaching the strip is distinguishable from stepping
over it.

*Recorded as:* the answer in `notes.md` and on IMP-135, and — if it needs
reshaping — the design corrected in place, with the reason and the cost.

## 6. Harvest

`/harvest`: the note, a DEC for the `:strip`-only cut, the destination-only
boundary and the one-resolution seam; a card for grouping with a container
target (`tree-group` takes windows); a QUE for anything unprobed (tab entries are
IMP-067's); memories for the traps (an item is an inventory entry, not a bar;
`plan-item-frames` is load-bearing, `plan-item-rects` is the picker's and the
origin's); and IMP-135's outcome.

*Green when:* the code and `.doctrine` are separate commits, each saying what
changed and why, and IMP-135 is left better off than found.
