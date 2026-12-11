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

## Second review, before code (2026-12-11)

Four findings from an SBCL probe of the sketch, all folded in before any source
edit. The first two changed the design; the last two changed the plan.

1. **Grouping shares the picker, and must not inherit the fold.**
   `focused-neighbour` (`commands.lisp:527`) serves `focus` (:538) and `group`
   (:580). With the extra entry, `group-down` from `a` pulled `c` out of the
   folded tab group. The user's ruling: the *right* answer is to group with
   `(tabbed () b c)` as a unit, which `tree-group` cannot express because it
   takes windows. So the extension is out of this run, the fold stays stepped
   over for grouping, and the two answers are pinned in one place
   (`t/commands.lisp`, focus and group sections). `design.md` § 6.
2. **The strip is a destination, not an origin.** The sketch's § 6 moved where
   a direction is *measured from* when the starting window is folded. Dropped:
   the plan is evaluated from the primary seat only (IMP-075), so an invoking
   seat can start from a window folded in that plan, and IMP-135 asks only to
   reach the strip. Expressed structurally rather than by care — the fold
   entries never enter `plan-item-rects`, so the origin lookup is the same
   expression as before. `design.md` § 7, pinned by the fixture that
   discriminates (right from a hidden `b` answers `d`).
3. **`placed-bar-box` is a box, the inventory's `cdr` is a rect.** The sketch
   passed the list straight through. Fixed at the boundary with `box-rect`,
   beside `rect-box` (`chrome.lisp:99`).
4. **The witnesses chose the first descendant.** Every case at history `(a)`
   would have passed an implementation that took the fold's first window. The
   steering witness is now the discriminating one: history `(a c)`, where the
   accordion's open child is `a` and the folded tab group's active tab is `c`,
   so `focus-down` from `a` must land on `c` — the window a press on the strip
   focuses. Three shapes (tabbed, nested accordion, share-v) and both directions.

The probes also corrected a detail of my own reading: at history `(c a)` the
tabbed container becomes the accordion's *open* child and `a` folds, so the
discriminating history is `(a c)`, not `(c a)`.

## Progress

- Slice minted, scope/design/plan written by hand (prototype rung).
- Red: `focus-down` from `a` answered `d` in all three shapes; `focus-up` from
  `d` answered `a`. The gap, named by the suite rather than asserted by me.
- Green: `box-rect`, `bar-window` (out of `bar-activation`, next to
  `window-bar`), `folded-container-rects`, `plan-neighbour`'s `:into-folds`,
  the flag through `focused-neighbour`, `focus` opting in, `group` not.
- Gate: 12744 checks pass, `lint: 0 warnings`; `just perturb` — `all: pass`.
- Boundary pins green from the first run (they are today's answers): the
  no-opt-in pool still answers `d`/`a`, grouping still steps over the fold and
  keeps both tabs, a direction from a window folded in the plan still measures
  from its placement, and a fold inside a hidden tab offers nothing.
- `command-wm` now takes a focus order list as well as a window, so a witness
  can set the seat's history (the plan's own actives read it).

## Refactor notes

`bar-window` sits beside `window-bar` — one reads a window's bar, the other
reads a bar's window — rather than beside `bar-activation`, because
`folded-container-rects` (earlier in the file) needs it and a forward reference
is a style warning. `bar-activation` keeps the `cell` gate and loses the inline
resolution; its behaviour is unchanged, and its existing tests are untouched.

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

## Harvest (2026-12-11)

The user's live verdict came in two parts, and the second one reshaped the item
rather than the code.

**It works.** Entering a fold reads as entering, and the window reached is the
one the strip's label names. Nothing was corrected.

**The "wrinkle" was a false alarm, and it was worth chasing.** Down from the tab
group inside the accordion answered a window in another column. The probe
reproduced it exactly, and it was not this run's change: `:bottom` from the tab
group's page had no strict candidate (nothing starts at or below the page's bottom
edge), so `plan-neighbour`'s documented diagonal fallback chose the nearest
centre past it. Same answer with and without `:into-folds`. The live tree had the
tab group as the accordion's **last** child; with a window under it, the key
moves there, as it should. The user confirmed against their own layout and chose
to keep the fallback — the back to where focus was is one chord away
(`Super+Tab`, `switch-window`, which starts the switch at the cell's previous
window and commits on Super's release). Recorded rather than "fixed": a guard
would have cost the reach-across that made the fallback deliberate, and the
figure's `c`-from-`a` assertion and the property that demands a fallback both
pin it.

Harvested to:

- **DEC-250** — the strip is a plan entry standing for the window its press
  focuses; destination only; opt-in per caller. With a reconcile note on DEC-027
  (the candidate set gained one kind of entry).
- **IMP-135** — resolved, done, with the outcome and the three things kept out.
- **IMP-138** — grouping with a container target: `a` should group with
  `(tabbed () b c)`, not pull `c` out of it. Its prose names the question to
  settle (`tree-group` takes windows today) and the pin that makes the flip
  safe (focus and group answers sit in one fixture).
- **Memory** — focus and group share `focused-neighbour`; the fold entry is a
  keyword at the call site, and the asymmetry is stated at both.

## Post-close review (2026-12-11)

A delegated reviewer was run over the code commit alone (`19547793a58b`) with
DEC-250 and § 8 as binding context. It had no shell, so every claim was checked
against the tree here; `just lint` and `just test` were run here (that is the
limitation, not a finding). What held: `bar-window` is the single answer to
"which window does this bar name" for press and picker; the origin invariant is
structural (`append` copies, `items` still serves the origin lookup);
`folded-container-rects` sits on the right side of the neighbour → chrome edge;
`command-wm`'s focus-order parameter matches `make-test-wm`'s documented contract.

Six findings, adjudicated rather than applied:

1. **The cut "a `:strip` whose subject is a container" was expressed in two
   functions and unpinned.** § 5 said "a test pins it rather than trusting the
   argument"; none did — no fixture put a container in the accordion's open-child
   slot, the only shape where the trap fires. Accepted as a missing witness,
   rejected as a missing predicate: a named `fold-bar-p` would be used once and
   would duplicate a gate `bar-activation` depends on. Pinned instead by one
   assertion (`a-fold-adds-an-entry-only-for-what-shows-nowhere-else`), proven
   to discriminate by temporarily dropping each half — the `:strip` gate (the
   `:title` bar on a shown container resolves to `active-window`) and
   `container-p` (the folded leaf's own strip becomes a duplicate entry). Both
   red, restored green.
2. **Two false statements** — the file header said a hidden window could only be
   a starting point, and `plan-neighbour`'s docstring said a folded strip is a
   candidate, true only of a folded **leaf**. Both corrected.
3. **`group`'s body sat in a phantom column** — a mechanical edit here, in the
   one function whose *omission* of `:into-folds` a reader is asked to notice.
   Reindented.
4. **`command-wm`'s dead guard** — `(when focus (if (listp focus) ...))`, and
   `NIL` is a `listp`. Removed.
5. **Suite placement** — rejected: bars need an evaluated plan under a style and
   `t/neighbour.lisp`'s `plan-from-literal` cannot make them.
6. **The accordion literal was spelled out three times across two files** —
   accepted: `*fold-beside-an-open-child*` in `t/fixtures/plans.lisp`, read by the
   picker test and by both the focus and the group pins, which is § 6's "in one
   place rather than remembered" made literal (STD-003).

Gate after the cleanup: `lint: 0 warnings`, 12745 checks pass, `just perturb` not
re-run (no behaviour changed; the one new check is a pin on an unchanged cut).
