Decided in SL-027 (user ruling 2026-12-11, after a prototype run on the live
layout): **a direction onto a strip does what a press on the strip does.**

`bar-activation` already answers that question for a press — a bar whose subject
is a container resolves to `(active-window subject plan)`, "a container's active
window through PLAN's own actives". So the change was to the picker's inventory,
not to any decision about which descendant to activate: `plan-item-rects` gains,
after the window entries, one entry per placed bar that is a `:strip` whose
subject is a container, addressed by the window `bar-activation` would focus.
The two readers share one function (`bar-window`, beside `window-bar`), so the
press and the key cannot drift apart.

Three cuts were deliberate:

- **Destination only.** The direction is still measured from the origin window's
  placement, whatever that placement is. Expressed structurally rather than by
  care: the fold entries never enter `plan-item-rects`, so
  `plan-neighbour`'s origin lookup is the same expression as before. A plan is
  evaluated from the primary seat (IMP-075), so an invoking seat can start from
  a window folded in that plan.
- **`:into-folds` is a keyword at the caller, not a change to the pool.**
  `focused-neighbour` serves both `focus` and `group`. Focus passes the flag;
  group does not, and keeps stepping over the fold. The right answer for group
  is to move the container as a unit, which `tree-group` cannot express because
  it takes windows — IMP-138. Until then the two answers are pinned side by
  side, and the asymmetry is one keyword at two call sites.
- **`:strip` only.** A `:tab` entry is one entry per child, and a press on a tab
  does nothing (IMP-067), so a direction onto it would make focus do more than a
  press. Hidden tabs keep needing tree-order focus (IMP-032).

Two edges the model enforces, tested rather than assumed: an accordion inside a
hidden tab publishes no bars at all (`bar-shown-p` gates every bar on its
container entry's visibility), so a fold inside a hidden tab offers nothing; and
a strip too narrow to draw draws nothing, so it stays unreachable by direction.

The diagonal fallback in `plan-neighbour` (`(or strict beyond)`) is untouched and
still applies: when the direction has nothing in it, the nearest centre past the
origin wins, even in another column. That is the deliberate reach-across; it is
what makes a direction out of the last child of a container land on a stranger
rather than do nothing. Ruled on in the same session: kept.

## Note, 2026-12-18 (SL-036 reconcile, RV-246 F-3)

Two functions named here were renamed: `bar-activation` is `strip-focus-window` (`src/model/tree.lisp`), and `bar-window` is `bar-destination` (`src/model/chrome.lisp`). The choice stands.

Amended 2026-12-24 (SL-054 design, user agreed; DEC-474): one exception. When a higher
layer, a pad or the pins, covers every open window under the strip, a press takes the
keyboard there and a direction does not. Directional focus stays within its layer
(DEC-264).



Note 2026-12-24 (SL-054 reconcile, RV-306 F-8; user agreed): `strip-focus-window` is retired. A direction and a press now share `subject-window` (`src/model/neighbour.lisp`), by the history of the seat that acts (DEC-474).
