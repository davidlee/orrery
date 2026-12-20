# Notes: SL-043, embeds

Workspace: `.worktrees/sl-043`. Not promoted: before step 4 a restart loses every embed.

## Step 1: an embed is drawn

Nothing makes an embed yet; the tests put one in a tree by hand.

- `embed` is a third kind of item in `src/model/tree.lisp`. `tree-leaves` walks windows and
  embeds, and `tree-windows` and `tree-embeds` are its two halves, so every caller of
  `tree-windows` passes over embeds with no change.
- `shown-tree` is the pure step (`resolve` in the design). An embed with nothing to show is
  removed first and the host normalised, so it leaves no container of one behind. A target
  left with one window keeps its container, which marks the embed's place.
- A scrolling root is laid out by `run-rule`, the rule a run of its children already gets
  below a root, so no new fallback was needed.
- `shown-forest` is what a cell shows, beside `cell-forest`, what it stores. The last shown
  tree is kept on the cell (`remembered-tree`), and `plan-current-p` did not change, as
  `design.md` § 3 expected.
- `showing-cell` did not change and answers the host, as § 2 expected. `owned-windows`,
  `held-windows` and focus history followed.
- The `tree` query lists an embed as an item of kind `embed`, with its home's id.

### The readers of a cell's trees, sorted

| Question | Readers |
|---|---|
| Shown, moved in this step | `cell-tiers`, `cell-layer-windows`, `plan-inputs`, `previewed-forest`, `seat-focus-history`, `suppressed-in-p`, `focusable-windows` |
| Shown, still to move (step 2) | `neighbour-on`'s default windows; `step-resolution`; the bar presses in `seat.lisp` (`folded-away-p`, `occurrence-child`); `restorable-windows` |
| Edited (steps 2 and 3) | `cell-holding-tree`, `edit-holding-tree`, `minimise-item`, `restore-item`, `edit-marks`, `entry-position`, `toggle-floating-in-context`, `detach-from-context`, the moves between contexts |
| Stored, stay as they are | `cell-windows`, `cell-holds-window-p`, `window-cells`, `context-blank-p`, the `tree` and window queries, saving, the state snapshot |
| Drags, refused in an embed (step 3) | `drag.lisp`, and the carried preview in `wm.lisp` |

Checked at `e324ed07`: unit 25,510 checks, integration 1,318 checks, lint with no warnings.
Not yet seen on a screen, and `just perturb` has not run.

## Step 2: it takes the focus

**The run's first question, answered for focus and selection: no command needed a case of
its own.** The stop rule did not fire. Edits are still to be tried (step 3).

- `holding-cell` is the one answer to "which cell stores this item": the home of the embed
  that shows it, else the cell. `cell-holding-tree` and `edit-holding-tree` ask it, and
  moved from `cell.lisp` to `context.lisp`, since finding a home needs the WM.
- `item-place` says where an item's minimised mark is. `shade-item` asks it, so minimise
  and restore act at home, or on the leaf for the whole embed. This was listed for step 3;
  switching to a minimised window needs it.
- Moved to `shown-forest`: `step-resolution`, `press-region-holds-p`, `press-bar-region`,
  `restore-item`, `restorable-windows`.
- The outline is found again by id in the plan's tree (`outlined-items`), because the
  selection is made in the home's tree and the plan may hold a copy.
- `fellow-windows`, what a cell shows of the tree that holds an item, keeps
  `focus-*-sibling` and `group-*` off a home's window that the host holds itself.

Fixed on the way:

- A window in two embedded homes was laid out twice. The first embed now shows it.
- `close-window` with a whole embed selected would have closed every window of the home. It
  now does nothing, as with a context's root (R5 in `rfc-003-command-targets.md`).

Deliberate, until step 3:

- No drag starts on a window in an embed (`install-drag`). The press still focuses it. A
  drag would have written the host's tree over the home's.
- A new window opened with the focus in an embed joins the host's tiles.
- `detach-minimised` passes over a window minimised in an embed.

Known gap: where the host holds all but one window of a home's nested container, the shown
tree has no such container, so selecting it draws no outline. The selection is still made.

To try in step 3: `group-partner` compares a folded container by `eq`, and in an embed it
is given the plan's copy with the home's tree.

Checked: unit (25,552 checks) and the Luau tests pass; lint has no warnings. Most of the new
tests were also seen to fail on step 1's code. Not run: `just perturb`. Not seen on a screen.

**Integration is not steady on this host, on step 1's code as well.** It passed twice on
step 2's code (1,318 checks), then failed in each later run. The failure is always in
`spawn-windows`: fewer `foot` windows arrive in time than were started, before any layout
command runs.

| Test | Step 2's code, last 5 full runs | Step 1's code, 3 full runs | Alone, 5 times on each |
|---|---|---|---|
| `move-right-takes-the-window-out-of-its-column` | failed 5 | failed 2 | passed |
| `timing-rejects-a-no-op-switch` | failed 2 | failed 0 | passed |

So the first is not from step 2. The second fails at the same place and is probably the same
fault, but step 1's code was not seen to fail it. Cause not looked for.

## Harvest

fresh-as-of: step 2 done, code at `0abf5a66` (2026-12-20)

- **Produced:** the embed item, the shown tree, the sorting of readers, and `holding-cell`.
  `RFC-003` §2.7 carries the amended ruling (a whole context is named by its id).
- **Learned:** the bets of `design.md` § 2 and § 3 held for drawing, focus and selection.
  No decision record yet; they wait for step 3, which tries the edits.
- **Open:** whether edits work in an embed with no case of their own (step 3); the look of
  its edges (step 4); whether a container target comes before the trial (step 5); whether
  the first embed is the right one to show a window that two hold.
