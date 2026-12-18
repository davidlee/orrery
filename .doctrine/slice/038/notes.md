# Notes: SL-038, floating containers

2026-12-18: the user agreed the sketch, ruled that a selected root floats as one container,
and put the run in the main workspace. Until persistence is done, `just promote` must not
take these commits.

## Step 1: the floating list may hold containers

- `holding-entry` and `holding-tree` in the model answer "which float holds this item" and
  "which tree does it live in"; `floating-entry` still answers "which entry *is* it".
- R7 is `settled-entry`, run on every entry by `edit-floating`. It shares
  `only-child-in-place` with `normalise-child`, which no longer loses a box.
- `folded-away-p` takes the floating list as well as the tree, not the holding tree: the
  mark of a whole float is on its entry, which the holding tree does not show.
- `cell-holds-window-p` is now membership in `cell-windows`, which does not recurse.
- `edit-holding-tree` is the one writer for an edited tree, named as the plan proposed.
- The unit suite takes 9.7 s against a budget of 5 s, with and without this change.

## Step 2: the tree commands act in it

The first question of the run is answered: **selection works across the boundary**, and it
needs no lineage that spans two trees. Every command below `call-with-selection` got the
right tree from `cell-holding-tree`, with no case of its own.

- `grow-*` and `shrink-*` ask no "is this an outer edge": they try the edge inside the
  float, and where no container moves it they stretch the box. A whole float, plain or not,
  has no container, so it is the same rule. One consequence: an inner edge that is at its
  limit moves the box too.
- `selection-in-tree` did change, against `design.md` § 1: a tabbed float with one container
  in it, given a transparent rule, sheds its root, and the selected root is then the new one.
- `group-*` in a float takes neighbours from that float only, so another float that lies
  nearer does not stop it.
- One window of a floating container moved to another context arrives as a tile. Nothing
  rules on it; a container or a run is refused, as agreed.
- `unwrap` gives the children weight 1 at a root, as in the tiles.

## Step 3: float and unfloat

- `toggle-floating` takes the selected items. A moved container stays selected, so a second
  press undoes the first; without that it would pull out the focused window alone (R3).
- The root floats as a copy with a new id; the empty root left behind keeps the old id, its
  rule and its params.
- A container's box is lifted from its own tile (`lifted-item-box`), and a folded one's from
  the window shown beside it, as for a folded window. A container remembers no box.
- `float-window` and `unfloat-window` are now `float-item` and `unfloat-item`.
- Tests whose meaning changed: the three that floated a selected container's windows apart
  now select a run, or check the one container.

## Step 4: draw it (`90dfc5b1`)

The second question has a first answer: **drawing each floating container as a picture of
its own works in the model**. `plan-pictures` splits the plan, and `desired-chrome` and
`stack-operations` go through it. The functions that ask "tiled or floating?" were left
alone, except `frame-bar`'s shared-tab case, which no longer asks for the layer.
A plan that floats no container is one picture, the plan itself, so it goes the old way.

- A test holds a floating container's chrome equal to that of the same container tiled in
  the same rectangle, its shadow apart, over five trees and two styles. Others cover the
  one shadow, the stacking of two containers and a plain float, a folded float, a zoomed
  window of a float, and focus and group across floats.
- `stack-operations` gets its chrome as a flat list, so `pictures-chrome` parts it again by
  reading the keys. A refactoring for promotion: hand the chrome over already parted.
- The one shadow is carried by the first shown window of the float, since a shadow item is
  anchored to a window. None is drawn for a folded float or while a window is zoomed.
- The gap switch of the first version is gone: see "Floats have no gaps" below.
- The selection outline now goes to whichever tier has the focus, read in the tree that
  holds it.
- Pressing a bar inside a float, or a whole float's folded bar, now finds its container
  (`press-region-holds-p`). No test covers it.
- From reading, not run: a whole float's folded bar can be clicked but not dragged.
  `grab-site` compares the subject with the window under the pointer, and a container never
  matches. A folded plain float can be dragged by its bar.

### The captures

Taken from a headless river in the default style with plain foot windows, and judged by the
agent from the images. They needed no change to the code.

- Seams, rings, titles and the shared tab bar look as they do in the tiles. Of two
  overlapping floats the one with the focus lies whole on top, chrome included, both ways
  round. The selection outline goes round the whole box, and a folded float is one bar
  labelled with its window used last and a count ("b +1").
- The shadow is one shape round the box.
- Not captured: nested containers, accordions, a zoomed window of a float, the user's
  own style.

## Floats have no gaps (user, 2026-12-18)

"Floats should always render without gaps, irrespective of tile layer style." This covers
every float, plain ones too, and a nested gap.

- `floating-style` (`src/model/style.lisp`) is the one statement of it. `show-floating`,
  `item-style`, `float-picture`, `lifted-item-box` and `write-float-box` go through it.
- A tile that floats keeps its size and leaves its gap behind. A float whose box was made
  before this shows half the old gap larger on each side.
- With no gap the focused window's ring covers its neighbour's edge in the float, as it
  does between tiles without a gap.
- A maximised window of a float still takes the tiles' gap, as a maximised tile does. The
  ruling was not taken to reach it: it is no longer drawn as a float.
- `worked-float-style` in the tests gets its inset of 7 from a ring, since a float has no
  gap to inset it.

## Step 6: new windows follow the focus (R2)

- `place-in-context` takes `:follow`, which only adoption passes: with the focus in a
  floating container the window enters that container, by the same policy and hint. Attaching
  and `toggle-floating` still enter the tiles. A window claim still wins over both.
- "The focus" is the seat's in the current context's cell, as it always was for tiles. With
  the keyboard in a pad or on a pin, a new window therefore joins the float last focused in
  the context beneath. R2 does not speak of this case.
- Not done, since it cannot arise yet: R2 has a window opened in a pad's floating container
  join that pad. No floating container can be in a pad, and adoption places only in the
  current context. Owed with the first way to put one there.

## Saved across a restart (`16790a8b`)

- A floating entry is saved as `(weight marks box item)`, the item an identifier or a
  container, as a tree child's is. Tree children and floats now share the encoder
  (`encode-children`), the checks (`item-problem`) and the rebuild (`children-from-saved`).
  The stopgap of `66f99d05`, which saved the windows as separate floats, is gone.
- A float that lost windows over the restart is settled by `edit-floating`, so one window
  left is a plain float in the box (R7).
- The format is 9, and **a file of format 8 is still read** (`restart-format-readable-p`):
  each body of 8 is one of 9 that floats no container. So the live file needs no conversion
  and no cutover script as in CHR-046. DEC-194 allows a migration when a change warrants it;
  this one is empty. The agent chose this and the user has not ruled on it. SPEC-004 still says "No
  migration exists" and format 8.
- Going back to code of format 8 starts fresh, as with every format before.
- A group that the stopgap already split in a format 8 file stays split.
- From reading, not run: a float whose saved rule no longer resolves takes the default rule,
  the first of `*rules*`, even a root-only one. A nested container in the tiles does the same.
- `t/restart-headless.lisp` restarts orrery on a headless river with a container of two floating.

## Reached by split and by selection (user, 2026-12-18)

The user tried the promoted code and found it "works exactly the same as it did before":
a split on a plain float was ignored, and two selected windows did not float as one. Three
rulings followed, then a report that `toggle-floating` did nothing on a whole float.

- **A split plain float takes the next window into its box.** `followed-tree` answers the
  tree a new window follows the focus into. For a plain float with the cell's hint on it,
  that is a container of the window alone, carrying its marks, so the hint places the new
  window as in any tree. Without a split the new window is still tiled. On a pin or a pad
  `split` does nothing.
- **A run floats as one container** (`floated`, `run-container`), in a box round its tiles
  and no larger than the screen. It keeps its container's rule and params, except:
  a scrolling strip's becomes side by side, and a master-stack's stack without its master
  becomes a column (`run-rule`, and a new rule trait of that name). Tiling it again brings
  it back as a group, not as loose siblings. `lift-boxes` became `lift-box`.
- **`toggle-floating` works in selection-mode, which it ends, and in shape-mode, which
  stays.** Both swallowed it, since a mode's keys are not looked up at root (IMP-044 is the
  general answer). The defaults bind Super+v there; the user's `init.lisp`, Super+l.
- **The whole float that did not tile** was not reproduced. In the model it tiled in all 20
  combinations of five shapes and four policies. The inferred cause is the same: shape-mode
  has Super+i, so the float can be selected there, and it swallowed Super+l. If it still
  happens at root after a restart, this inference is wrong.
- Seen on the way, not changed: a root floated and tiled again comes back nested, as
  `(master-stack (master-stack a b))`.
- After promotion the user tried a split float, a floated run and Super+l on a whole float:
  "that all works". The inferred cause of the earlier Super+l report stands.

## A resize drag inside a floating container (user, 2026-12-18)

The user found that a mouse resize anywhere in a floating container moved the box only;
the keys were fine. RFC-003's `drag-resize` row (an inner edge resizes the children, an
outer edge the box) was ruled and never built: `site-drag` gave every float a `:grow`
of the grid's sides.

- `grow-edges` (`src/model/drag.lisp`) takes, for each edge the grid picks over the
  pressed window, the `drag-edge` of the container in its float that owns that exact
  edge, else the box's side. No opposite-edge fallback: an outer edge moves the box.
- One `:grow` carries both. A step writes the box's sides from the grab's box, then
  `resize-tree` from the grab's float tree through `edit-holding-tree`. A tile's
  `:resize` now writes through `edit-holding-tree` too, which for a tile is `edit-tree`.
- `resize-tree`, `owner-extent` and `make-drag`'s `last-tree` read the tree that holds
  the window (`plan-holding-tree`); `owner-style` gives a float's containers the
  floating style.
- Liveness: a `:grow` with inner edges also needs its float's tree `eq` the one it
  last wrote, so a window closing in the float ends the drag rather than being
  written back.
- Decided by the agent: a corner with one inner edge and one outer edge moves both; an
  inner edge at its limit stops, where `grow-*` would then stretch the box. The user
  tried it after promotion: "works good".
- Tests: `grow-edges` over a pair (inner, outer, both corners, plain float), liveness,
  and two session tests (inner edge; corner over two steps). Gate 22890, integration
  1249, perturb passed, lint 0.

## Reviewer's brief

The code is the eight `feat`/`fix` commits from `fc6d602d` to `16790a8b`, then `44092890`
(split and runs) and `28dbd7c9` (the resize drag), which the two sections above describe. Read `design.md`
for the shape; the rulings are R1 to R7 in RFC-003's command targets. The question for the
review is whether to keep this code in place or re-slice.

Where a mistake would do most harm, worst first:

1. **The saved file** (`src/model/restart-state.lisp`). Tree children and floats share one
   encoder, one set of checks and one rebuild, and a file of format 8 is read by the code
   for 9. Is every body of 8 really a valid body of 9? Can a damaged floating container
   cost more than itself?
2. **The two writers** (`edit-floating`, `edit-holding-tree` in `src/wm/cell.lisp`). Every
   edit of every float goes through `settled-entry`. Look for an edit that loses a box, a
   mark or a window, and for a caller that keeps a container across an edit: containers are
   immutable, and an edit can replace the root.
3. **`cell-holds-window-p`** runs in the cleanup of `manage`, where recursion is not allowed.
   It is now membership in `cell-windows`. From reading, nothing under it recurses.
4. **The picture** (`plan-pictures`, `float-picture`, `pictures-chrome`, `stack-operations`
   in `src/model/chrome.lisp`). The plain path is unchanged when no container floats. With
   one, every plain float becomes a picture of its own too, so plain floats beside a
   floating container take a path they did not take before.
5. **Commands** (`src/commands/commands.lisp`). The `float-focused-p` guards stay, and mean
   a plain float only. Look for a command that still reads `cell-tree` where it should read
   the holding tree.
6. **The resize drag** (`grow-edges`, `drag-live-p` in `src/model/drag.lisp`;
   `drag-step-live` in `src/wm/drag.lisp`). A `:grow` writes its box, then its float's tree,
   and stays live only while that tree is `eq` the one it wrote. Look for an edit by the
   box writer that replaces the tree, and for a tile `:resize` that behaves differently now
   that it writes through `edit-holding-tree`.

Deliberate, so not findings:

- R1 (`group-*` between two floats) and R6 (drag to swap inside a float) are ruled and not
  built. Dragging any window of a float moves the whole float.
- A run takes a box, not the ones its windows remember; tiled again, it is a group.
- A container or a run in a float is refused a move to another context; one window goes,
  and arrives as a tile.
- An inner edge at its limit moves the box under `grow-*`; a drag stops there.
- A whole float's folded bar can be clicked but not dragged.
- A floating container cannot reach a pad or a pin.

Chosen by the agent, for the user to confirm or overturn: reading format 8 without a
conversion; a new window joining the float beneath while a pad or a pin has the keyboard; a
maximised window of a float keeping the tiles' gap.

Checks: on the code of `16790a8b`, the gate 22849 checks and integration 1249, none failing,
lint 0. On `b8b829e2`, the same code, `just perturb` passed whole (POL-002). On `44092890`,
which adds the split and the run: gate 22866, integration 1249, perturb, all passing. On
`28dbd7c9`: gate 22890, integration 1249, lint 0; perturb passed on its first version, not
rerun after a refactor of names.

Not tested: pressing a bar inside a float. Not captured: nested containers, accordions, a
zoomed window of a float, the user's own style.

## The review, RV-245 (user, 2026-12-18)

Two pi threads (correctness; maintainability) over `f8051207..feb46c0e`: 12 findings, F-11
withdrawn. Both threads: keep the code in place once F-12 is fixed. The user's rulings:
fix every finding now, in three batches, each batch reviewed by pi for quality and
maintainability. F-12: a window of a floating container sent to an overlay (`pin`,
`send-to-pad`) leaves its container and arrives as a plain float in its geometry, with no
float offset; the container settles as before (R7). Batch 1 landed in `0bffdaed`, batch 2 in `240a7abc`.

Batch 3, E (F-3), `0bc84b13`: pi `implement` (60 requests, $0.13) built ENTRY-SITE and
took the hint once, green; its rewrite of TOGGLE-FLOATING-IN-CONTEXT's moved item (an
ACTED flag, the float found as the last floating entry) was reverted, the sub-point
contested on the ledger. pi `judgement` review: no behaviour change; value order, the
name ANCHOR (clashes with SPEC-003's "anchored"), redundant cond guards and two test gaps
were applied; its "follow as a keyword" was declined (a boolean flag).

Batch 3, D (F-1, F-9), `4b96f092`: two pi `implement` runs. F-1's hit its 60-request
ceiling before answering; its diff was whole and green. F-9's dropped the raises of a tier
that asks for no chrome (NIL parts; a tier above a fullscreen window), caught on reading
and pinned red-first; it also reported two lint warnings that the gate does not show (its
own environment). pi `judgement` review: the first draft gave the tiles picture the plan's
zooms (a whole plan's tiles lost their shadows to a float's zoom), a vacuous pad-dim
assertion, an attribution test that read its expectations from the parts under test, a
wrong SHADOW-STRIPS docstring, three spellings of one flattening: all fixed by hand
(JOINED-CHROME; tests call CHROME-PARTS rather than wrapping DESIRED-CHROME), because the
pi gateway then answered `402 Insufficient Balance`. Not taken: making SHADOW-STRIPS's
ZOOMS a keyword. RV-245 reads done.

## The exit (user, 2026-12-18)

**Promote in place** (PROTOTYPE.md "Ending a run"), chosen during the audit (RV-247 F-6).
The user also confirmed the three agent choices of the reviewer's brief. The run's
decisions are DEC-347 to DEC-355 (RV-247 F-7). Owed by `/reconcile`: RV-247's brief.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-18 · SL-038 done (closed); IMP-093 stays open for what is not built · ce636a8b

### Produced
- Steps 1 to 4: containers in the floating list, tree commands, toggling, drawing
  (commits fc6d602d, aa9431a9, a44abc32, 90dfc5b1); floats without gaps (aadbe2c9)
- Step 6: a new window enters the floating container with the focus (6ee9e027)
- Persistence: format 9, reading 8 (16790a8b)
- A split plain float and a selected run become floating containers (44092890)
- A resize drag inside a floating container moves its inner edges (28dbd7c9), per RFC-003
- The reviewer's brief above, and the outcome on IMP-093
- RV-245, the code review; F-12, F-2, F-13, F-10 fixed (0bffdaed), F-4 to F-8 (240a7abc),
  F-3 (0bc84b13), F-1 and F-9 (4b96f092), all verified; RV-245 done
- RV-247, the audit: ten findings, all verified; its Reconciliation Brief is the reconcile input
- DEC-347 to DEC-355, the run's decisions (`shapes SL-038`)
- REV-044: ADR-004 §7, ADR-005 (and its title), SPEC-004 (format 9) brought to the code
- the exit: promote in place (user, 2026-12-18)

### Learned
- nothing beyond the notes above; a pi worker's own gate run is not evidence here (no
  `nix` in its jail), so the gate is rerun by the orchestrator. Its lint claims too: one
  reported two warnings the gate does not show

### Closure (2026-12-18)
- memories: none recorded. The one lesson (a pi worker's gate or lint claim is not
  evidence; rerun it) is in the handover and the user's own memory; consciously rejected.
  Note: `mem.fact.orrery.pi-sandbox-dev-env` says `just test`/`just lint` run green in
  pi's jail, which batch 3's worker contradicted (no `nix`); left for `/reviewing-memory`.
- IMP-093 stays `started`, not resolved: R1, R6, the folded-bar drag and the bar-press test
  are its remaining work.

### Open
- settled (user, 2026-12-18): a press on a window's own title bar inside a floating
  container starting no drag is R6's, deferred; recorded on IMP-093
- nothing owed by SL-038: RV-247's brief landed (REV-044; slice, design, relations). What is
  not built is listed on IMP-093
