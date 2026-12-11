# Plan — directional focus reaches a folded container's strip

**Abbreviated, informal.** Prototype-run plan: ordered steps, a verification
each, no phase sheets, no criteria ids. Design is `design.md`; scope is
`slice-027.md`.

Tests live in `t/chrome.lisp`, beside `focus-crosses-the-borders-shared-inside-a-
gapped-layout` (line 3218), because a bar needs an evaluated plan under a style:
`barred-plan` (`t/fixtures/plans.lisp:39`). `t/neighbour.lisp`'s
`plan-from-literal` cannot make bars.

## 1. Red: the inventory names what a fold stands for

Beside the accordion cases in `t/chrome.lisp`, three witnesses from the card,
`history (a)`:

    (accordion () a (tabbed () b c) d)   down from a -> b, up from d -> b
    (accordion () a (accordion () b c) d)  down from a -> b
    (accordion () a (share-v () b c) d)    down from a -> b

and the boundary in one assertion: in the first, `c` is never the answer — the
strip names one window.

*Green when:* the tests fail now, and the failure is "answered `d`" (or nil)
rather than a condition — the step over the fold, named.

## 2. Green: one resolution, two readers

`bar-window` factored out of `bar-activation` (`chrome.lisp:919`), and
`plan-item-rects` (`chrome.lisp:386`) appending the folded container's entry
from the placed bar. Per `design.md` § 2.

*Green when:* step 1 passes, `bar-activation`'s existing tests are untouched,
and the compile has zero warnings (POL-001).

## 3. Guards red then green: what must not move

- **A folded leaf is an item already** — `(accordion () a b c)` keeps answering
  the strip of whatever sits across the gap; the new branch must not double it.
- **A hidden overlay window is never an item** (DEC-027): the existing
  `plan-neighbour-never-answers-a-hidden-entry` and the accordion neighbour test
  stay green unamended.
- **A tab bar gains nothing**: `(share-v () (tabbed () a b c) d)` — direction
  onto the tabbed container lands on its active pane, the hidden tabs stay
  unnamed, and no per-entry rect appears. Probe the bars first; if the tabbed
  container has no `:strip`, this step's test should already pass.

*Green when:* every guard is green and no existing test was edited to suit the
change. An edit that has to be made is a behaviour change to justify in
`notes.md`, not a test to nudge quietly.

## 4. Gate: suite, lint, perturbation

`just gate` (unit suite, zero warnings) then `just perturb` (POL-002).

*Green when:* both green; perturbation's style run covers the bar geometry the
new entry reads.

## 5. Human probe (VH)

Hot-load into the running session and use the user's real layout: focus down
from the accordion's open child with the `share-v` folded below it, then down
from the big tab group into the accordion. Then say whether the fold reads the
way the eye expects, and whether reaching the strip is distinguishable from
stepping over it.

*Recorded as:* the answer in `notes.md` and on IMP-135, and — if it needs
reshaping — the design corrected in place, with the reason and the cost.

## 6. Harvest

`/harvest`: the note, a DEC for the `:strip`-only cut and the one-resolution-two-
readers shape, a QUE for anything unprobed (tab entries are IMP-067's), memories
for the traps (an item is an inventory entry, not a bar; `plan-item-frames` is
load-bearing, `plan-item-rects` is the picker's), and IMP-135's outcome.

*Green when:* the code and `.doctrine` are separate commits, each saying what
changed and why, and IMP-135 is left better off than found.
