# Design — directional focus reaches a folded container's strip

**Abbreviated, informal.** Prototype run: the decisions and the mechanism, not a
managed design. Revise in place as the work teaches; the scope it serves is
`slice-027.md`.

## 1. The gap, in the inventory

`plan-item-rects` (`src/model/chrome.lisp:386`) is the plan's inventory of what
is on screen as a thing: `(window . rect)` pairs, screen coordinates, nothing
drawn. It is the picker's only input — `plan-neighbour`
(`src/model/neighbour.lisp:48`) reads those rects and nothing else.

It is built from `plan-item-frames`, which loops `plan-windows`, so every entry
is a window. A folded **leaf** survives that loop because its strip's subject is
the window itself and `window-bar` finds it. A folded **container** does not: the
strip's subject is the container, so no window in the fold has a bar of its own.
The fold is invisible to the picker, and the key steps over it to whatever lies
beyond, or does nothing. Probe output in `slice-027.md` § Context.

## 2. The decision

The ruling is already the answer: direction onto a strip does what a press on
the strip does (IMP-135, user 2026-12-11), and the press resolves through
`active-window`. So the resolution is factored out and given a second reader.

```lisp
(defun bar-window (plan bar)
  "The window BAR stands for in PLAN: its subject, or a container subject's
active window through PLAN's own actives; nil when a container holds none.")
```

- `bar-activation` (`chrome.lisp:919`) calls it — behaviour unchanged, `cell`
  still gates the press.
- `plan-item-rects` appends, for each placed bar in BARS whose
  `(and (eq :strip (bar-kind bar)) (container-p (bar-subject bar)))`, the entry
  `(cons (bar-window plan bar) (placed-bar-box placed))`.

Nothing new is decided about which descendant a strip means: picker and press
call the same function, so they cannot disagree.

## 3. Why the cut is `:strip` and a container subject

The obvious wrong cut is *any bar whose subject is a container*. It would catch
the `:title` bar a container child carries when it is the accordion's open child
(`builtin-rules.lisp:215-224`): that child is shown *with* its children, all
already items, and the bar adds a second entry for a window already framed, at a
20-pixel row. `plan-neighbour` reads `(assoc window items)` first-wins, so the
bogus entry could win and measure the window from its parent's title row — an
error of a whole tile. A `:strip` is by definition the case where the child's
own content is invisible (`rule.lisp:19-23`), which is exactly the case where
something is on screen that the inventory lacks.

`:tab` is excluded for a different reason, and it is the same reason the scope
excludes tab bars: per-child entry rects, an active tab already an item as the
full pane, and no press to copy (`bar-activation` accepts `:strip` only). The
probe shows the boundary is real, not cautious: an accordion *inside* a hidden
tab publishes no bars at all, because `bar-shown-p` (`chrome.lisp:255`) gates
every bar on its container entry's visibility. Nothing is drawn, nothing is
picked — the change cannot reach into a tab.

## 4. Why not `plan-item-frames`

`plan-item-frames` (`chrome.lisp:426`) is load-bearing elsewhere: `hit-tile`
(`plan.lisp:1087`) — whose docstring says "a folded strip has its own activation
path", deliberately — plus `ring-strips` and the seam covers. An entry added
there would make a folded container a hit target with no activation and perturb
ring and seam arithmetic. `plan-item-rects` has exactly one consumer, the
picker (`neighbour.lisp:61`), so the blast radius is the picker and its tests.

## 5. Geometry and order

- **Rect: `placed-bar-box`**, the box the chrome paints and the press lands on,
  not `bar-bounds`, the pre-drop bounds. They differ only when a bar above makes
  the strip give way; where they differ, the painted box is the truth.
- **Order: appended after the window entries.** A centre tie between a window's
  frame and a strip goes to the window, which reads right: the window is the
  item, a strip is how a fold shows.
- **No duplicates.** The named window's placement is hidden, and a hidden window
  without its own bar shows nothing, so it cannot already be an item. A test
  pins it rather than trusting the argument.

## 6. What the entry changes about `from`

`plan-neighbour` looks the starting window up in the inventory before falling
back to its placement rect, so direction *from* a window inside a fold now
measures from the strip instead of the container's interior. That is the truer
geometry and it is wanted: the strip is where that window shows. A **non-active**
window inside a fold is not named by the strip (the strip names one window, the
one its label shows and its press focuses), so it keeps today's behaviour. It is
reachable by `focus-next`.

## 7. Corrections to the record

DEC-027 says candidates are "plan entries that are visible". A folded
container's window is not a visible plan entry; the *strip* is the visible entry
and stands for it. That is a reconcile note on DEC-027, not a new decision, and
it is what § 2 implements.

## 8. Deliberate rather than missed

- Tab bars: § 3. Movement within a tab bar keeps skipping up and over.
- A tile too small for strips (`accordion-whole`, `builtin-rules.lisp:238`)
  places siblings hidden with no bar at all. Nothing is drawn, so direction
  cannot reach them, and that is correct; tree-order focus still can.
- A `:strip` whose container holds no window (`bar-window` → nil) contributes no
  entry, as `bar-activation` publishes no activation for it.
- The picker stays a pure function of the plan: no seat state, no cell.

## 9. What the prototype cannot answer

Whether the fold *reads* right on screen — that the key lands where the eye
expects, and that the expansion is not startling. That is the VH step, on the
user's real layout, with the change hot-loaded.
