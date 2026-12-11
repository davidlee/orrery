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
`active-window`. So the resolution is factored out and kept as the single answer
to "which window is this strip":

```lisp
(defun bar-window (plan bar)
  "The window BAR stands for in PLAN: its subject, or a container subject's
active window through PLAN's own actives; nil when a container holds none.")
```

Then, one new reader of the fold, and one opt-in:

- `bar-activation` (`chrome.lisp:919`) calls `bar-window`; behaviour unchanged,
  `cell` still gates the press.
- New `folded-container-rects (plan bars)`: the extra entries alone, one per
  placed bar that is a `:strip` whose subject is a container,
  `(cons (bar-window plan bar) (box-rect (placed-bar-box placed)))`.
- **`plan-item-rects` is unchanged.** It stays the picture, and it stays the
  origin of navigation (§ 7).
- `plan-neighbour` takes `&key into-folds`: the pool is the items, or the items
  plus the fold entries. The ranking — strict past the far edge, else all those
  beyond, nearest centre, tie to the earlier entry — is untouched.
- `focused-neighbour` (`src/commands/commands.lisp:527`) passes the flag on;
  `focus` opts in, `group` does not (§ 6).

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
ring and seam arithmetic. The `folded-container-rects` entries never reach it,
and never reach `plan-item-rects` either, so drawing, hit testing and the drag
targets are all out of the change.

## 5. Geometry and order

- **Rect: `placed-bar-box`**, the box the chrome paints and the press lands on,
  not `bar-bounds`, the pre-drop bounds. They differ only when a bar above makes
  the strip give way; where they differ, the painted box is the truth.
- **A rect, not a box.** `placed-bar-box` is an `(x y width height)` list and the
  inventory's `cdr` is a rect, so the conversion happens once, at the boundary,
  through a new `box-rect` beside `rect-box` (`chrome.lisp:99`) — the mirror of
  the one that already exists.
- **Order: fold entries after the window entries.** A centre tie between a
  window's frame and a strip goes to the window, which reads right: the window is
  the item, a strip is how a fold shows.
- **No duplicates.** The named window's placement is hidden, and a hidden window
  without its own bar shows nothing, so it cannot already be an item; it is also
  filtered as "the window itself" if it is the origin. A test pins it rather than
  trusting the argument.

## 6. The grouping boundary

`focused-neighbour` serves both `focus` (`commands.lisp:538`) and `group`
(`commands.lisp:580`), so the extra candidate would have reached both. Probed
before building: with the new entry, `group-down` from `a` in
`(accordion () a (tabbed () b c) d)` pulled `c` out of the folded tab group, with
history `(c a)`.

That answer is wrong, and the user's ruling names the right one: a strip
represents its container *as a unit*, so grouping should put `(tabbed () b c)`
into the new group beside `a` and leave both tabs inside it. `tree-group` takes
windows, so reaching that needs an explicit extension to grouping. It is a
different subject from reaching the strip, so it is **out of this run** and goes
on a card.

Meanwhile `group` keeps today's pool and today's answer — it steps over the
fold, exactly as it does now — and a test pins it in the same fixture as the
focus witness, so the boundary is visible in one place rather than remembered.

`focus` is admissible because focusing the fold's active window is *how* a fold
opens: the same act a press performs.

## 7. Origins are unchanged

The origin lookup in `plan-neighbour` — `(assoc window items)`, else the
placement's own rect — reads `plan-item-rects`, which this run does not touch.
So "where navigation starts" is unchanged by construction rather than by care.

That matters because the plan is evaluated from the primary seat only (IMP-075):
an invoking seat can start from a window that is folded in that plan, and
measuring it from the strip would move the geometry under a seat that is not even
looking at the fold. IMP-135 asks to reach the strip, not to relocate the origin.

Pinned by the fixture that discriminates, reproduced before the change: right
from a hidden `b` in `(accordion () a (share-h () b c) d)` answers `d`. Measuring
from the strip instead answers nothing.

## 8. Corrections to the record

DEC-027 says candidates are "plan entries that are visible". A folded
container's window is not a visible plan entry; the *strip* is the visible entry
and stands for it. That is a reconcile note on DEC-027, and it is scoped: the
strip is a candidate for directional focus alone (§ 6).

## 9. Deliberate rather than missed

- Grouping steps over the fold (§ 6). Extension is its own card.
- Tab bars: § 3. Movement within a tab bar keeps skipping up and over.
- A tile too small for strips (`accordion-whole`, `builtin-rules.lisp:238`)
  places siblings hidden with no bar at all. Nothing is drawn, so direction
  cannot reach them, and that is correct; tree-order focus still can.
- A `:strip` whose container holds no window (`bar-window` → nil) contributes no
  entry, as `bar-activation` publishes no activation for it.
- A non-active window inside a fold is not named by the strip — the strip names
  one window, the one its label shows and its press focuses.
- The picker stays a pure function of the plan: no seat state, no cell.

## 10. What the prototype cannot answer

Whether the fold *reads* right on screen — that the key lands where the eye
expects, and that the expansion is not startling. That is the VH step, on the
user's real layout, with the change hot-loaded.
