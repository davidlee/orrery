# Notes: SL-043, embeds

Workspace: `.worktrees/sl-043`. Promoted at step 4b, at `8803cd93` (2026-12-20).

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

**Integration failed here in five full runs, and in two of three on step 1's code.** The
cause was neither step, and is fixed: see "Why integration failed" below.

## Why integration failed (found and fixed before step 3)

The suite's `foot` windows read the user's own fonts (`~/.local/share/fonts`, 2,202 files),
because fontconfig's `fonts.conf` in the dev shell includes `$XDG_DATA_HOME/fonts`.

1. `nix develop` sets `SOURCE_DATE_EPOCH` to 1980. Fontconfig stamps its cache with that,
   so the cache of a directory with a real date is never accepted.
2. Every process then scans all the fonts and rewrites the cache, one at a time. Twelve
   started at once ended at 0.8, 1.5, ... 8.9 s. The suite starts up to 18.
3. `spawn-windows` waits 10 s.

It showed only with an `XDG_CACHE_HOME` of its own, which the last handover advised: the
user's normal cache was written outside `nix develop`, with the right dates.

| Suite, same code | Time | Result |
|---|---|---|
| normal cache | 11.6 s | passed |
| private cache | 53 to 60 s | 1 passed, 5 failed at step 2 |
| private, `SOURCE_DATE_EPOCH` unset, stale cache | 17.7 s | failed |
| private, no user fonts, stale cache (twice) | 12.1, 11.5 s | passed |
| private, no user fonts, empty cache | 12.0 s | passed |

Fix: `suite-env` in the `justfile` sets `XDG_DATA_HOME=/var/empty`. Store fonts keep a date
of 1, which the stamp matches.

## Step 3: it is edited

**The run's first question, answered for edits: a command that acts inside an embed needs
no case of its own.** Those go through `edit-holding-tree`, and passed their tests at once.
What needed code is the other side: an item placed in the host, and the edge between.

Three questions carry it, in `src/commands/commands.lisp`:

| Function | Answers | Used by |
|---|---|---|
| `focused-embed` | which embed shows the focused window | `move`, `grow-*`, `cycle-column-width`, `toggle-floating` |
| `selected-embed` | which embed is selected as a whole | `swap-*`, `promote`, `demote`, `move`, `group`, `detach-window` |
| `holding-context` | which context a window is taken from | detach, move, carry, pin, pads |

`showing-embed` (`src/wm/context.lisp`) is beneath them, and `holding-cell` now asks it.
`holding-context` was `showing-context`.

What each does in an embed, beyond the table in `rfc-003-command-targets.md`:

- `move-*` at the edge attaches the window beside the embed, on that side. Across the
  host's axis the two are grouped there, so the host's root is not wrapped. A container
  or run arrives as loose windows, since its ids belong to the home.
- A new window, and `split-*`, act in the home. The home's own policy says where.
- `detach-minimised` takes each window from the context that holds it.
- `paste-embed` follows `copy-windows` with a context's root, or a whole embed, selected.
  `cut-windows` then `paste-embed` moves an embed. It has no key: the user's to choose.

Fixed on the way:

- `tree-move` would not move an embed round another when the host held no window.
- `group` compared a folded container by `eq` (listed under step 2).
- A drop on an embed's window was proposed and drawn, then not applied. Now not proposed.

Deliberate, or not done:

| Case | Now | Why |
|---|---|---|
| A host's tile moved onto an embed | steps past it | §2.7 rules that it enters; the plan for this step does not have it |
| Drags that touch an embed | refused | as planned |
| A whole embed moved to another context | nothing, as with a root | `cut-windows`, `paste-embed` |
| A whole embed, or a container with one, floated | refused | a float shows no embed |
| Several windows of an embed floated | refused | R4 is about one window |
| A container moved to another context | leaves its embeds behind | the target may hold or be the home |
| `focus-*-sibling` to or from a whole embed | passes over it | not tried |

Checked: every "In an embed" row in scope has a test in `t/embeds.lisp`, but for the sibling
row above. Unit (25,681 checks), integration (1,318 checks), the Luau tests and lint pass,
and so does `just perturb`, its first run on this slice. Not seen on a screen.

## Step 4: it lasts

- **Saving.** Restart-state format 11, reading 8 to 10. A saved embed is `(:embed
  context-id)`, with the weight, width and mark of any child. The id is a reference, so a
  missing home does not condemn the file; an embed inside a float does, since no command
  makes one.
- **A home that goes takes its embeds.** `drop-homeless-embeds` does it for both cases: in
  `tidy-contexts` while running, and in `build-restore` for a saved embed whose home is gone.
  `tidy-contexts` repeats until nothing more goes, since a host left blank goes too. This
  also covers the home that lost its name and then emptied, which step 3 left open.
- **The look.** The style has `:embed-border`, `(focused unfocused)` colours for the line
  `:container-border` draws. An embed's container in a shown tree is an `embedded`, a kind
  of container, which is how the chrome knows it. Default `nil`: the same colours as any
  nested container. With no `:container-border` there is no line at all.

Fixed on the way, both from step 3, the first seen in a screenshot:

- Closing a home whose window had the focus left the keyboard on that window, now in no
  context and not drawn. `forget-departed` drops such a window from every cell's history.
- `detach-window` on a window of an embed did the same.

Deliberate, or not done:

| Case | Now |
|---|---|
| The user's config | not touched: `:embed-border` is theirs to set |
| `SPEC-002`, `SPEC-004`, `SPEC-005` | do not mention `:embed-border` or format 11; for the harvest |
| Going back to an older orrery after promotion | it refuses a format 11 file and starts fresh, without the arrangement |

Checked: unit (25,717 checks), integration (1,318 checks), the Luau tests, lint and `just
perturb` pass. `the-arrangement-survives-a-restart` now has an embed in it. A host and its
home were also restarted on a headless river in a copy of the user's style: the pictures
before and after look the same. Not tried in a nested session by hand.

### Promotion

The user said yes on 2026-12-20. `main` had gained IMP-200 (`restore-last` over every shown
layer), so it was merged first. `restorable-windows` conflicted: it keeps IMP-200's cell
argument and reads `shown-suppressed-windows`, so an embed's windows count. All suites and
`just perturb` passed on the merge, `a886be70`, which is `main` and `stable`. The running
orrery loads it at its next restart.

## The trial, first day (2026-12-20)

What the user met, and what it says:

| Met | Cause | State |
|---|---|---|
| `paste-embed` from the picker did nothing | `Super+c` copies the focused window unless the root is selected, so no context was copied. The refusal says so, but `pick-command` drops what the CLI prints | open |
| An embed of `agents` in `orrery` would show nothing | the host holds all the home's windows itself, so the embed is stored and takes no space, without a word | open; seen in the saved state, not tried |
| Nothing marks an embed | `:embed-border` was not set | step 4b |
| With it set, too faint and in the wrong place | a 1px line inside the windows' outer borders | step 4b |

Proposed, not agreed: a picker that embeds a named context in the current one, with no copy
step.

## Step 4b: an embed is told at a glance

- **The frame.** `:embed-border` is now a border, as `:inner-border` is, and no longer a pair
  of colours. `framed-tile` lays out what the embed shows clear of it, and of the outer
  border drawn outside a box. It does not need `:container-border`.
- **The bar.** `ordinary-title-request` gives an embed a title whatever `:title-bars` says. A
  tab or strip from the host wins, and carries the name instead. `embedded` holds its
  context's id, and `item-caption` finds the name when drawing, so a rename shows at once.
- **After the user saw it** ("pretty good"): room for the glow too, 9px in their style, was too
  much, so only the outer border's 3px is left; and the outline of a whole embed selected lies
  round the frame (`outlined-rect`).
- `nested-line` replaces `container-border-width` and `container-border-colour`.

Deliberate:

| Case | Now |
|---|---|
| A minimised embed's bar | the style's minimised colours, as any other |
| A tab of an embed | the tab colours, not the frame's |
| The focused window's glow | falls on the frame beside it, and tints it |
| The user's config | changed to the new form on promotion, at `8803cd93` |

Checked: unit, Luau, lint, integration and `just perturb` pass. Seen in screenshots of a
headless river in the user's style: unfocused, focused, selected, and in a tabbed host. The
unit suite is over its 5 s budget (10.9 s), and was before this step (10.8 s).

## The trial, the user's reports (from 2026-12-20, 21:06)

1. **A context that shows only an embed has no focus, and no key gives it one.** Reproduced
   on the fixtures. A seat's focus in a cell is the first window it remembers *there*
   (`seat-focus-history`), and nothing makes a host remember its embed's windows until one
   is focused in it. `focus-*` all start from the focused window, so they do nothing, and
   the switcher offers nothing. A click, or a new window, does give it the focus.
   A host whose own last window left lost its focus the same way.
   **Fixed, agreed by the user, promoted 2026-12-20.** With no window of its own to focus, a host
   takes its embeds', by each home's own order (`embeds-focus-order`). One place,
   `seat-focus-history`, so it holds after a paste, a switch, a restart and a departure.
   It follows that a new window opened in such a host joins the home, as with any focus in
   an embed; before, it joined the host.
   Checked: unit (25,765 checks), Luau, lint, integration and `just perturb` pass. Not yet
   tried in a live session.

   Beside it, **also fixed at the user's yes:** the switcher left out an embed's windows
   until each had been focused in that host. They now come after the windows the host
   remembers, in their home's order (`remembered-occurrences`). `focus-last` reads the same
   list, so it can reach one too.

2. **The name bar of an embed lay on its frame**, so the bar's own thin line
   (`:bar-border`) was outermost and the frame was missing along the top. **Fixed,
   promoted 2026-12-20:** the frame runs all the way round and the bar lies inside it, so what an
   embed shows is one frame width shorter.

3. **An embed in a tabbed container had a tab in the ordinary colours**, orange over its
   own frame. **Fixed, promoted 2026-12-20:** the open tab is filled with the frame's colour,
   focused or not; a tab that is not open keeps its fill and has its name in the frame's
   unfocused colour (`tab-colours`).
   Beside it, the outline of a whole embed selected covered the bottom 3px of the tab row,
   names included. **Fixed at the user's yes, promoted 2026-12-20:** where a bar lies against the
   frame, a tab row or an accordion's strips, the outline covers the frame there instead
   (`rect-short-of`).

## Refusals shown, and embedding by name (2026-12-20)

Both sketched and agreed with the user, then built in `src/` and `contrib/`.

- **Refusals.** `showing-errors` wraps the last stage of `pick-command`, `pick-orphan` and
  `prompt-rename-context`: what it prints to stderr goes to `noctalia msg notification-show`.
  It reads the text, not the status, so Escape is silent and a warning shows. The panel
  picker dropped them too (`runAsync` with no callback); `act` in `pick.luau` now shows them
  with `notifyError`, for Enter and for Delete. A refusal from a bound key still goes only
  to the log.
- **By name.** `embed-context` takes a context, and `pick-embed-panel` (`Super+Alt+v`, the
  user's choice) opens the panel on a new kind, `embed`: the contexts, less the unnamed and
  the current. One embedded here already is greyed (dimmed, on a darker row, tagged
  "embedded"; looked at in a headless noctalia), passed over by the cursor and not to be picked
  (the user's request after promotion): `contexts` has a new field, `embeds`, and a picker
  item may be `inactive`.
- **An embed that shows nothing** is kept, with a warning (`embed-shows-p`), whichever command
  makes it: the host holds every window of the home, or the home has none.

Checked: unit (25,800 checks), Luau, lint, integration and `just perturb` pass. The unit
test runs each picker's shell line against stand-ins for orrery and noctalia. The live
noctalia accepted a notification sent by the same shell text. The user has tried the
panel's `embed` kind. **Not confirmed:** the panel's own notification of a refusal, which
comes after the panel has closed; noctalia's source keeps the script running then.

## Harvest

fresh-as-of: 2026-12-20 · the trial, drags across an edge, embed to embed included · `2d53e8de`

- **Produced:** the embed item, the shown tree, the sorting of readers, and `holding-cell`.
  `RFC-003` §2.7 carries the amended ruling (a whole context is named by its id).
- **Learned:** the bets of `design.md` § 2 and § 3 held for drawing, focus, selection and
  edits. No decision record yet; they wait for the trial (step 6).
- **Learned in the trial's first day:** copying a context by selecting its root is easy to miss;
  an embed needs a frame and a name to be seen at all. What a host remembers is not enough to
  choose its focus or fill its switcher: both now read the home's memory too.
- **Open, for the user:** whether the glow may tint an embed's frame; whether a container target is wanted (step 5);
  whether the first embed is the right one to show a window that two hold; whether a new
  window in a context that shows only an embed should join the home, as it now does.
- **Asked for by the user, done:** refusals from the pickers are shown; a picker embeds a
  named context, and greys one embedded already. The user has used the picker and embedded
  a context that has embeds itself: no trouble.
- **Produced, 2026-12-20:** drags within an embed, out of one and into one; a paste in an embed
  joins its home; `move-*` steps past. Commits `cfb70571`, `fe2e4287`, `67591378`, `e52b0a35`.
- **Learned from drags:** one function from stored trees to edits, read by outline and release
  alike (`drop-edits`), took each crossing as one more case. A drag has no one cell.
- **Asked for by the user, done:** a drag from one embed to another moves the window: see
  "Step 4, by drag" below.
- **Learned:** a drop that takes a window out of a cell is a departure, as a detach is
  (`store-drop`). The drag into an embed had left the host's insertion hint behind.
- **Open, for the user:** whether a container dragged out of an embed keeps its layout, as a
  copy with new ids.
- **Moved to `IMP-204`:** whether a paste with the focus in a floating container joins it.
- **Deferred by the user, 2026-12-20:** dragging a container from one embed to another. It stays
  refused; the user will see in the trial whether it is missed.
- **Open, work:** `SPEC-002`, `SPEC-004` and `SPEC-005` do not mention
  `:embed-border`, an embed's bar or format 11, nor `SPEC-001` the `embeds` field of `contexts`.

## Drags and moves across an edge (from 2026-12-20)

Scope widened by the user: see `slice-043.md`. Sketch of step 1: `design.md` § 10.

- The user: a drag's one cell will not hold with several monitors. So the sketch gives what
  is carried and where it lands a cell each.
- Probe, run in the test image: in `(share-h () a b :embed)`, a `drag-resize` of `a` ends in
  the sequence that starts it, and changes nothing. A drop of `a` beside `b` there works.
  The handover did not know of the first.

### Step 1 built (2026-12-20)

Place, Alt-swap and resize within an embed; the whole embed dragged by its name; a tile
dropped within the band at an embed's edge lands beside it; the host's own tiles resize
again. Tests: `t/embeds.lisp`, "Drags". All suites, lint and `just perturb` pass. Not seen
on a screen.

- `hint-box` no longer drops: it takes what would be shown after the drop. So the outline is
  of the stored trees, not of those a pending window switch previews.
- A resize of an inner edge goes on when the host is edited meanwhile, and one of an outer
  edge when the home is: only the trees it writes must be as it left them.

| Deliberate, or not done | Now |
|---|---|
| a resize beside a window the host holds itself, so hidden in the embed | the hidden window takes part of the space. Probe, `x z y` with `z` hidden: an edge dragged 60 px moved 53 |

### Step 2 built: out of an embed (2026-12-20)

A window dropped on the host, or floated, is attached there (`attached`,
`src/model/drop.lisp`), and the home's tree is not touched. Ruled by the user, 2026-12-20:
within the band at its own embed's edge is out, beside the embed. Tests: `t/embeds.lisp`,
"Drags". All suites, lint and `just perturb` pass. Not seen on a screen.

- The band is read on another window of the embed, as for any container: over the carried
  window itself there is no drop. So an embed's only window leaves by a drop on a host tile.
- **Open:** a container dragged out is refused. `move-*` sends one out as loose windows, which
  one outline cannot show. A copy with new ids in the host would keep its layout.

### Step 3, by drag: into an embed (2026-12-20)

A tile dropped on a window an embed shows joins the home there and leaves the host, as §2.7
rules; a container goes whole, with its ids, since one minter makes them all. Ruled by the
user, 2026-12-20: on the embed's name bar, a drop makes tabs with the whole embed. Tests:
`t/embeds.lisp`, "Drags". All suites, lint and `just perturb` pass. Not seen on a screen.

- `drop-edits` (was `drop-outcome`) answers an edit for each cell a drop changes.
- The home tiles the window already: §2.7 says the host's tile goes and the window shows in
  the embed. A drop also moves it there to where the outline was. Chosen here, not ruled.
- A container is refused when the home holds any window of it, or when it holds an embed.

**Ruled by the user, 2026-12-20: `move-*` steps past an embed.** In then out again leaves the
window in the home, as out attaches, so a tile moved *past* an embed would join that context
on the way. This answers the first open question of the Harvest. By keyboard, the way in is
to cut or copy, then paste.

Probe: that works in the home itself. With the focus on a window of an embed, `paste-windows`
put the window in the *host*, where a newly opened window would join the home. Ruled by the
user, 2026-12-20, and built: a paste there joins the home too. Only an embed is followed: a
paste with the focus in a floating container still goes to the tiles, unlike a new window.
A window the home floats already is not pasted, and the focus goes to it there.

**Side quest, asked for by the user: a drag from one embed to another.** Refused now. By the
rulings, out attaches and in attaches, so both homes would hold the window; the host shows it
in the first embed in tree order, so a drop on a later embed would seem to do nothing.
**Ruled by the user, 2026-12-20: it moves.** The source's home gives it up, so it goes from
every context that embeds that home. Refused, as any drag in, when the target's home floats
the window. Built: below.

### Step 4, by drag: from one embed to another (2026-12-20)

Built as ruled. `entry-edits` did with the first home for the host, as the handover guessed.
Tests: `t/embeds.lisp`, "Drags", from `two-embeds-wm`. All suites, lint and `just perturb`
pass. Not seen on a screen.

- **Departure.** `drag-finish` only stored trees. `store-drop` now does what a detach does for
  each window that leaves a cell: the insertion hint on it goes, the seats forget it there
  unless an embed of that cell still shows it, and a context left blank is tidied. So an
  unnamed home goes with its last window, and its embed too; a named one stays, empty.
- This also mends the drag into an embed, which left a hint on the tile in the host.
- A window both homes tile, dragged from the first embed to the second, moves to where it is
  dropped in the second, as a drag in does. From the second it cannot start: the first shows it.
- The band at the second embed's edge is out: attached in the host, and the first home keeps it.
- A container is refused: deferred by the user, 2026-12-20. The home's may hold windows the host hides from the
  embed, which would go along unseen.
