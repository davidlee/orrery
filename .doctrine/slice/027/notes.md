# Notes — directional focus reaches a folded container's strip

Running log for the prototype run. A fresh agent reads this first; `design.md`
holds the decisions, `plan.md` the steps.

## Prior to any code (2026-12-11)

Research was done against the model, not from memory: three shapes evaluated
through `barred-plan` and their bars and items printed (output in
`slice-027.md` § Context). Two findings reshaped the sketch before it cost
anything:

1. **A folded leaf is already an item.** `d` in `(accordion () a (tabbed () b c)
   d)` has an entry, because its strip's subject is the window and `window-bar`
   finds it (`plan-item-frames` admits a hidden window that publishes its own
   bar). So the gap is not "folded things"; it is "a fold whose subject is a
   container". That narrowed the condition from "a strip" to "a `:strip` whose
   subject is a container", and it is why the card's "items are `a` and `d`
   only" is a precise statement rather than a shorthand.

2. **An accordion inside a hidden tab publishes no bars at all.**
   `bar-shown-p` gates every bar on its container entry's visibility
   (`chrome.lisp:255`), so `(tabbed () a (accordion () b c) d)` has one `:tab`
   bar and nothing else. The tab boundary is enforced by the model, not by our
   restraint.

Also settled with the user before writing: the `:title`-on-a-container trap
(`design.md` § 3), the `:strip`-only cut, appending after the window entries,
and `placed-bar-box` rather than `bar-bounds`.

## Progress

- Slice minted, scope/design/plan written by hand (prototype rung).

## Deliberate rather than missed

See `design.md` § 8. Short form: tab bars untouched; a tile too small for strips
draws nothing and stays unreachable by direction; a non-active window inside a
fold is not named by the strip.

## Reviewer's brief

Blast radius is `plan-item-rects` and its one consumer, `plan-neighbour` — plus
`bar-activation`, which loses inline work to `bar-window` and must keep its
behaviour exactly. `plan-item-frames` is deliberately untouched: `hit-tile`,
ring strips and seam covers read it, and a folded strip must stay a
non-hit-target. Deliberate edges are `design.md` § 8; the open question the
prototype leaves is whether a tab entry should ever take a press or a direction
(IMP-067), which this work does not answer.
