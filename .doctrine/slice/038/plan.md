# Execution plan: floating containers

Written to be worked from without reading the whole of the model first. Each step names
what to read; read that and no more. Code blocks are sketches, not run. Line numbers are
avoided because `IMP-180` moves them: find functions by name.

## Standing rules

- **Where:** the main workspace (user, 2026-12-18; the first plan had a workspace of its
  own). Other sessions share the working copy, so commit by explicit path. The run's commits
  then sit under whatever is committed next: `just promote` must not take them before
  persistence is done (step 7). Not in the live session.
- **Gate:** `nix develop -c just gate` at the end of each step. Red, green, refactor.
- **Commit** each step, code and `.doctrine` apart. Add a few lines to `notes.md`: what
  landed, what the code corrected. A correction goes into `design.md` where it was wrong.
- **Context:** a step is a safe place to hand over. Steps 1 to 3 suit one agent. Step 4 is
  the big one and can start fresh from `notes.md`.
- **Delegate** (quotient pi): updating existing tests after a signature change, and the
  capture script of step 4. Keep the step's own tests and every judgement.
- A name below ending in `?` is proposed. Pick a better one.

## Step 1. The floating list may hold containers

**Read:** `src/model/tree.lisp` from ";;; Floating" to the end; `src/wm/cell.lisp` from
`edit-floating` to `edit-marks`; `design.md` § 2 and § 3.

Two questions, which were one while every item was a window:

| Question | Function |
|---|---|
| which entry *is* this item | `floating-entry`, unchanged |
| which entry *holds* this item, itself included | `holding-entry?`, new |

```lisp
(defun holding-entry (floating item)
  (find-if (lambda (entry)
             (let ((held (child-item entry)))
               (if (container-p held) (lineage held item) (eq held item))))
           floating))

(defun holding-tree (tree floating item)   ; what the selection functions are given
  (let ((entry (holding-entry floating item)))
    (if entry (child-item entry) tree)))
```

Change, in `tree.lisp`:

- `floating-windows`: the windows of every item (`item-windows`).
- `window-layer`: by `holding-entry`. `plan-layer` and its callers then follow.
- `suppressed-windows`: a minimised entry suppresses all its windows; an open container
  entry suppresses those minimised inside it.
- `occurrence-child`, `with-occurrence-marks`, `without-windows`: look inside a container.
- `folded-away-p` and its caller in `seat.lisp` take the holding tree, and count a
  minimised entry.
- `floating-window-box`: the box of the holding entry. `plan-box` and `floating-box` follow.

In `drag.lisp` (the model's; read, not run): `drag-live-p` and `shade-kept-p` find the
float by `holding-entry`. Once `plan-layer` answers `:floating` for a window inside a
container, `site-drag` starts a `:move` on it, and with `floating-entry` the drag would die
at its first step. `design.md` § 7 has any window of the float drag the whole float.

In `cell.lisp`:

- `edit-floating` settles each entry: stamp ids, normalise, drop an empty one, and turn one
  that holds a single window into that window's entry, with the entry's box, and minimised
  when either was (R7). `normalise-child` does the first part but loses the box.
- It remembers a box only for a *window* item that left the list. Do not match containers
  across versions by id: an edit can replace the root (`design.md` § 2).
- `cell-holds-window-p`: start its pending list with the floating containers too. It must
  stay free of recursion; its docstring says why.
- `add-floating` takes a container. `t/cell.lisp`
  `add-floating-refuses-a-container` is reversed.
- `edit-holding-tree?` (cell item function): the one writer that puts an edited tree back,
  through `edit-tree` or `edit-floating`.

**Also an entry's item taken for a window:** `floating-order` (rank by its most recent
window, which `held-position` finds, or a container always lies at the bottom); `restore-item` in `context.lisp` (walks
the cell's tree; give it the holding tree). Leave `encode-floating`, `summonable-p` and
`front-float`: a container is not saved and cannot reach a pad in this run.

**Done when** each has a test with a container entry, and no plain-float test changed
except the one named.

## Step 2. The tree commands act in it

**Read:** `call-with-selection` in `src/wm/seat.lisp`; `src/commands/commands.lisp` from
`float-focused-p` to `edit-focused-window`, from `change-selection` to
`edit-target-container`, and `edit-float-box`, `move-edge`, `move`, `split`, `group`;
`design.md` § 1. `src/model/selection.lisp` needs its header only: nothing there changes.

- `call-with-selection` gives the tree that holds the seat's focus in the cell, the cell's
  own without a focus. `take-focus` has to change nothing.
- `edit-through-seat-selection` and `edit-focused-window` write by `edit-holding-tree`.
  `focus-sibling` and `group` read the holding tree where they read `cell-tree`.
- Keep the eight guards (`design.md` § 1).
- `whole-float-selected-p?`: the selected unit is an entry's item. `move` then nudges the
  box and `move-edge` stretches it, as for a plain float. `edit-float-box` and
  `(setf floating-box)` find the entry by a window it holds. A container has no client
  minimum, so its floor is `+no-least+`.
- `selection-in-tree` carries the selection by its position on the lineage. When settling
  (R7) shortens the lineage, the selection must become void and not hold a nil item.
- Leave every `(cell-tree …)` that asks "is this the cell's root?": `root-only-refused-p`'s
  callers, `close-window`, `minimise`, `run-to-adjacent`.
- `move-items` refuses a container or a run that comes from a float.

**Done when** these pass, which answers the first question of the run:

1. In a floating side-by-side `a b`, focus `b`: `select-parent` selects the container, again
   changes nothing, `select-child` returns to `b`.
2. Container selected: `cycle-rule` changes its rule, `move-left` moves the box and leaves
   the container EQ.
3. `b` selected: `move-left` reorders, the box stays.
4. `move-up` on `b` wraps the root; the float keeps its box and the focus.
5. Closing `a` leaves `b` a plain float in the same box.
6. `unwrap` on the float's root is refused; `cycle-root-rule` changes the tiled root.
7. The outer edge: `grow-right` on the rightmost window widens the box; on the inner edge
   it moves the weights.

The "does nothing while a float has the focus" tests in `t/commands.lisp` and
`t/span-commands.lisp` stay as they are. They are the check that plain floats kept their
behaviour. Build the floats with `add-floating` for now.

## Step 3. Float and unfloat

**Read:** `lift-boxes` and `toggle-floating-in-context` in `src/wm/context.lisp`;
`toggle-selection-floating` in `commands.lisp`; `floated`, `unfloated` in `tree.lisp`;
`lifted-box`, `lift-placement` in `plan.lisp`; `design.md` § 4.

- The toggle takes items (`selected-run`), not windows. Other callers pass a list of one
  window, which is an item.
- A container lifts its box from its container entry's rect, or from a shown window's as
  `lift-placement` does now for a folded one.
- `floated` and `unfloated` take an item. `unfloated` also takes one out of a container
  entry (R3). The entry point is `entry-position`, unchanged.
- The cell's root selected: its children float as one, with the root's
  rule; a scrolling root is refused (`design.md`, "Settled by the user").
- Tests whose meaning changes: `t/span-commands.lisp`
  `toggle-floating-floats-the-hidden-windows-of-a-selection-too`, and maybe `t/commands.lisp`
  `floating-a-run-leaves-its-minimised-members-in-the-tiles`. A run of sibling windows still
  floats each alone.

**Done when** there and back keeps the group, its rule, weights and marks; and R3 holds.

## Step 4. Draw it

**Read:** `show-floating` and the docstring of `item-entries` in `plan.lisp`;
`desired-chrome` and the whole of ";;; The stack" in `chrome.lisp`; `shadow-strips` there;
`layer-plan` in `display.lisp`; `design.md` § 5. Memories, by
`doctrine memory show <uid>`: `mem_01a25cd0aa5879b2b07238c189e5044c` (a green model is no
proof of the picture), `mem_01a2769ac70476d3abc17eb73be44563` (pixel capture).

1. `show-floating`: keep the container entries, pass the plan's history and the suppressed
   windows, place by the entry's box. A minimised container entry is one folded bar.
   `unsendable-float` names the first window.
2. Container entries now have a layer. `layer-plan`, `show-subject-zoom` and
   `active-occurrence` assume that all are tiled, and that a float's child is an entry.
3. The pictures of `design.md` § 5. Try it on two windows side by side before going on; if
   it fights back, write down why and change the sites one by one.
4. One shadow round the box.
5. The inner gap: the ordinary one, and none, by a switch that only the prototype has.

**Done when** there are captures from a headless river, on a mid-grey background, of: side by
side; tabbed; titles on; two overlapping floats with the focus in the rear one and then the
front one; whole float selected; folded; and the first two without the inner gap.
`t/headless.lisp` `with-headless-river` starts the river; the host has `grim`.

## Step 5. The user looks

In `just nested`. Traps, in `mem_01a2591215bf7353b69cc6fa40452ef8`: set
a mid-tone background, and serve slynk on a port the live session does not hold. Expect one
rework. **This is the gate:** go no further until the user has looked.

## Step 6. New windows follow the focus (R2)

**Read:** `entry-position` and `place-in-context` in `context.lisp`.

With the focus in a floating container a new window enters that tree, beside the focus, by
the same policy and hint; from a plain float it joins the tiles, as now. `attach` and the
unfloat of step 3 keep entering the tiles, so the choice is the adopter's and not
`entry-position`'s. `split-*` already sets its hint on the focused window.

## Step 7. Close

`just integration` and `just perturb`. Finish `notes.md` with the deliberate
edges and a reviewer's brief. `/harvest`, then the outcome on `IMP-093`. The user chooses:
promote in place, or re-slice. Promotion owes the revisions of ADR-004, ADR-005 and SPEC-004.
(2026-12-18: steps 1 to 5 reached `main` before persistence did, by the user's choice.
Persistence is done since: format 9, which reads a file of format 8, so no conversion.)
