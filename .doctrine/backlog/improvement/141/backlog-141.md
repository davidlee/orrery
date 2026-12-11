# IMP-141: Every command that can act on the selection does, and is in the default keymap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user on 2026-12-11, after SL-028: "ensure anything that could,
can and does act on a selection, and is represented in the default keymap".

## Inventory (read from the code at 5d4d77e0, not probed)

| acts on | commands |
|---|---|
| the selected item: outlined container, else focused window | `move-*`, `swap-next/previous`, `promote`, `demote`, `grow-*`, `shrink-*`, `move-to-*-context`, `carry-to-*-context`, `focus-*-sibling`; `start-span` anchors there |
| the selection's container | `cycle-rule`, `set-rule`, `rotate-*`, `mirror`, `equalise`, `adjust-left-max`, `unwrap` (outlined only) |
| the span's run | `group-span`, and nothing else |
| the focused window only | `group-*`, `split-*`, `swap-last`, `detach-window`, `attach-to-*-context`, `toggle-fullscreen`, `toggle-maximized`, `toggle-floating`, `close-window`, `focus-*` |

The last two rows are the work. Some rows may rightly stay: that is the user's
ruling, command by command. Existing items cover part of it: IMP-138 (`group-*`
with a container), IMP-076's remainder (directional container swap), IDE-008
(directional focus between containers), IDE-011 (where a new window lands),
IMP-093 (floating containers).

## Keys

Every selection verb that is a command is bound somewhere; `set-rule` is a
function with no key of its own. The gaps are of reach:

- in `selection-mode` no other verb is reachable: it is sticky, eats unbound
  keys, and binds only the span arrows, the rule letters and `space` (IMP-044
  is the general fix);
- the rule letters group a run but cannot re-rule an outlined container, which
  has only `cycle-rule`;
- the README's shape-mode list omits `u`, `unwrap`.

IMP-142 decides what a selection is, so the run's row waits on it.

## Ruling (user, 2026-12-11)

An item command acts on a run as a unit and leaves no container behind
(IMP-142, ruling 3). Untested idea: group, act, unwrap, so that each verb needs
no run logic of its own; grow and shrink are the likeliest to need care.

`detach-window`, `toggle-floating` and `close-window` are included: each acts
on every window selected. "Just 'do all the things' to the windows" (user).

## Ruling: `unwrap` with a run (user, 2026-12-11)

It unwraps every container in the run and leaves the run's windows alone. Today
(IMP-142's review, reproduced by pi) it unwraps the anchor alone and drops the
run, or does nothing for a run of windows.

## Sketch (agreed by the user, 2026-12-11)

"Selected" is the run, or the outlined container, or the focused window.

| commands | on a selection |
|---|---|
| `move-*`, `swap-*`, `promote`, `demote`, `grow-*`, `shrink-*` | the run as a unit |
| `move-to-*-context`, `carry-to-*-context`, `attach-to-*-context` | every window selected; containers keep their arrangement when moved |
| `detach-window`, `close-window` | every window selected |
| `toggle-floating` | every window selected: float all if any is tiled, else tile all |
| `group-*` | the selected item or run, with its neighbour as a unit (takes in IMP-138) |
| `unwrap` | every container in the run |
| `focus-*`, `split-*`, `swap-last`, fullscreen, maximised | unchanged: the focused window |

Keys: a rule letter in `selection-mode`, with one container selected, sets that
container's rule. Today it does nothing. Other commands are reached from root
after `space`.

With the root outlined, `close-window` does nothing, since it would close every
window in the context; `detach-window` detaches them all (user). On any smaller
selection both act without asking.

## Notes for the implementation (inferences from reading the code, unless said)

No slice: agreed as a sketch, built test-first, like IMP-142.

- Model: `src/model/selection.lisp`. `selected-items` gives the run;
  `selection-of` takes an end, so a run can be found again after an edit;
  `kept-run` does that for container edits. `tree-group` then `tree-unwrap` is
  the untested idea for item edits on a run: check weights, and a `normalise`
  that dissolves the temporary container.
- Commands: `src/commands/commands.lisp`. `edit-selected-item` is the seam for
  move, swap, promote and demote; `item-to-adjacent`, `move-item` and
  `carry-item` for contexts; `window-to-adjacent` for attach; `move-edge` for
  grow and shrink. Close, detach, float and zoom read `focused-window`.
  `edit-selected-item`'s `selection-of` is what drops the run today.
- `detach-window`, `move-window` and `attach-window` take an optional window
  argument (socket, REPL): given one, they act on it alone.
- A float with the focus has no selection: every command then acts on it alone.
- The run may hold containers: "every window selected" is their `tree-windows`.
- DEC-255: `move-to-context` stays detach-only where the destination already
  holds the window, and says so. Not built yet when this was written.
- `group-*`: `focused-neighbour` takes `:into-folds`, which the group caller
  does not pass; `t/commands.lisp` pins today's answer (IMP-138). Close IMP-138
  with this item.
- Rule letters: `group-span` in `selection-mode`; a run of one container is to
  go to `set-rule` instead.
- Tests may not read the default keymap (STD-001). `t/span-commands.lisp` has
  `wm-run`, `run-anchor` and `started`.

How IMP-142 went: pi wrote it from a brief that fixed every function's
signature; the bug it left (a run grown backwards) was found by reading. pi's
reviewer ran out of its 60 requests; continuing its session got the report.
Run integration and perturbation in the background, and do not edit meanwhile.
Other sessions commit in this working copy: commit by explicit path, and leave
IMP-139's and IMP-127's files.

## Done (2026-12-12)

`edit-run` (`src/model/selection.lisp`) groups a run in a temporary `overlay`
container, edits it and unwraps it, so no verb has run logic of its own. Choices
made while building:

- A run of all its container's children acts as that container. Grouping it
  would leave the container with one child, which `normalise` collapses.
  So `close-window` on a run of all the root's children does nothing, as with
  the root outlined.
- A resize shares the change between the run's windows by weight
  (`tree-unwrap-spread`). Other edits keep the windows' own weights.
- Moved to another context, each item arrives at weight 1, in order, and a
  carried run stays selected.
- Grouping keeps the selection; it used to void it.
- A folded container that holds the selection is not a neighbour for `group-*`.
- Unwrapping a run selects the parent, as unwrapping one container does.
- Refusal is all or nothing: one unattachable window and nothing attaches,
  moves or detaches. Detaching several warns once, with the number.

Known limit (inferred, not probed): in a `master-stack` with a numeric left count
(`adjust-left-max`), a run counts as one window while the edit runs, so a move
or a resize may read the columns differently from the screen.

Verified: gate (13224 checks, no warnings), integration, perturbation.

## Rulings after the code review, RV-121 (user, 2026-12-12)

1. Should `group-*` take a visible container neighbour whole? "like a tabbed
   container / monocle? yeah." So tabbed and overlay containers, yes. Whether
   split containers (`share-h`, `share-v`) too is not yet settled.
2. A run entering another container weighs 1 in total, as a lone window does:
   "let's start there and see if the select-and-resize flow is good enough".
3. A run moved across its container's axis stays side by side, as one container
   would. In `(share-h a b c)`, moving `a b` up gives
   `(share-v (share-h a b) c)`, not one column of three. This amends IMP-142's
   ruling 3 (an item command leaves no container behind).

Agreed with the sketch that followed (user, 2026-12-12): a split neighbour is
still taken as a window ("keep that for now, it seems more useful that way"),
which settles ruling 1. Extending the selection's tail to a group was raised
and left (YAGNI).

## Done after the review (3dac3b11)

RV-121's findings and the three rulings. This replaces parts of "Done" above:
the known limit in a master-stack is gone; a run weighs 1 in total on entering a
container; a run that leaves its container keeps that container's rule
(move-selection), dissolving where the rule is the same, or root-only.
Unchanged: moved to another context, each item still arrives loose, at weight 1.
A run that already lies across both columns of a master-stack counts as in the
left one when it moves.

Verified: gate (13270 checks, no warnings), integration, perturbation, and a
fuzz of 20000 edits of runs.
