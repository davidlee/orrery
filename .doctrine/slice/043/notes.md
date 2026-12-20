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

## Harvest

fresh-as-of: step 1 done, code at `e324ed07` (2026-12-20)

- **Produced:** the embed item, the shown tree, and the sorting of readers above.
  `RFC-003` §2.7 carries the amended ruling (a whole context is named by its id).
- **Learned:** the two bets of `design.md` § 2 and § 3 held for drawing: `showing-cell` and
  `plan-current-p` did not change. No decision record yet; they wait for step 2's answer.
- **Open:** whether commands work in an embed with no case of their own (step 2); the look
  of its edges (step 4); whether a container target comes before the trial (step 5).
