<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

Three groups of floating windows are drawn above the tiles: the current context's own floats, the pinned windows, and the pad. Today only the pad can be put away. With this change each group can be hidden and shown again without emptying it. Its windows stay where they are, showing it again needs no new selection, and the choice survives a restart.

Each group is one tier of the display, and the user names it by a **tier name**: `:floats`, `:pinned` or `:pad`. The tiles have no name here, because they cannot be hidden.

| Tier name | Whose floats | Where the flag lives |
|---|---|---|
| `:floats` | the current context's | on each context, so a context keeps its own choice (DEC-317) |
| `:pinned` | the pinned context's | on the pinned context, in the same slot |
| `:pad` | the current pad's | `wm-pad-shown-p`, as today |

A hidden tier is left out of the list of tiers the display is composed from (DEC-315). Everything that asks what is drawn, owned or under the pointer reads that list, so one filter makes them agree. The cell's stored plan still holds every window (REQ-038).

The diagram shows where a flag is written and what reads it.

```mermaid
flowchart LR
  commands["show-tier, hide-tier, toggle-show-tier"] --> setter["(setf tier-shown-p)"]
  pin["pin"] --> setter
  reveal["reveal-window: float, unpin, move, focus by name"] --> setter
  setter --> flag["Flag on the context, or the pad's"]
  setter --> departures["Departures: pointers and previews settled"]
  flag --> layers["cell-layers leaves out a hidden :floating layer"]
  layers --> tiers["Tiers of the display"]
  tiers --> readers["Render, chrome, hit test, ownership, focus"]
  tiers --> drags["Drag checks"]
  flag --> saved["Restart state, format 6"]
```

All writes run on the WM thread (ADR-002). The flag's reading and the filter are small functions in `orrery.wm`; the restart codec stays pure in the model (ADR-003). The trees, floating lists and cells are untouched by a visibility write (ADR-004, ADR-005).

This slice also moves `pin` and `unpin` from the user's config into `src`, which completes IMP-155 (DEC-318).

Not here: event-stream reports of show and hide (IMP-159), telling the groups apart on screen (QUE-016, IMP-150), a flag for each output (IMP-004), setters for the other overlay commands (IMP-129), and key bindings, which are the user's (PRD-003).

<!-- doctrine:section sec-2 -->
## Hiding a tier

### The flag

`context` gains one slot, `floats-shown-p`, true in a new context. It says whether the context's floats are drawn while its cell is shown. For a context of the sequence that is the `:floats` tier; for the pinned context it is the `:pinned` tier.

A pad's slot is always true. Whether a pad is drawn stays with `wm-pad-shown-p`, which belongs to the pad position and not to one pad. No writer sets a pad's slot, and the restart decoder refuses a file that has it false, so the two flags cannot disagree.

### The filter

`context-layers` keeps its one meaning: the layers a context can draw, by its role. `check-tiles-drawn` reads it to ask whether tiles may be placed there, and visibility must not change that answer. The filter is a second function over it:

```lisp
(defun context-shown-layers (context)
  "The layers CONTEXT draws now: CONTEXT-LAYERS less :FLOATING while its floats
are hidden."
  (if (context-floats-shown-p context)
      (context-layers context)
      (remove :floating (context-layers context))))
```

`cell-layers` answers `context-shown-layers` where it answered `context-layers`. Its only caller is `cell-tiers`, and every other reader goes through that:

| Reader | With the tier hidden |
|---|---|
| `held-windows`, `showing-cell` | the tier's windows are not held by a shown cell, unless another shown tier holds them |
| `owned-windows` | the cell owns none of them; a window that a lower tier also holds goes back to that tier |
| `wm-tiers`, so `arrange`, `render`, chrome and the hit test | no tier, so no proposed size, no chrome, no raise and no hit; `render` hides each window no tier places (DEC-094) |
| `seat-focus-history` | the windows are left out, so focus falls to the most recent window the cell still owns |

A context that is not current is reckoned by the same functions, so its hidden floats are not offered as its focus when it becomes current.

### The pinned cell stays shown

`display-cells` does not change. While pins are hidden the pinned cell is still one of `shown-cells` and gives no tier. Leaving it out would make `owned-windows` reckon it in the presented position, as it does any cell that is neither shown nor a pad's, and answer that it owns its windows.

`arrange` therefore goes on planning the pinned cell while it is hidden. The cost is one plan of a floating list. In return its plan is current when it is shown again.

### The primitives

Both are in `orrery.wm`, exported, and in the `orrery` facade:

```lisp
(tier-shown-p :pinned)            ; query
(setf (tier-shown-p :pinned) t)   ; setter: ensure it is visible
```

- For `:floats` and `:pinned` the setter writes the slot of the current or the pinned context, inside the departures of the next section.
- For `:pad` both delegate to `pad-shown-p` and its setter. So showing with no current pad is refused, and showing makes no focus request. `show-pad NAME` stays the command that chooses a pad and focuses it (DEC-282, DEC-283).
- Any other name is an error from `ecase`. The control socket refuses it earlier, when it parses the argument.

Neither has anything to do with `tier-cell`, `tier-layer` and the other readers of a `tier` value, which is one layer of one cell (DEC-270). The docstrings of both say that they take a name.

<!-- doctrine:section sec-3 -->
## Focus and drags

### Departures

Hiding a pad already settles every seat (DEC-284). Two rules run after the write: a seat's stored pointer to an overlay cell that owns none of its remembered windows is dropped, and a window switch that was previewing a window no longer shown there ends. Hiding any tier needs the same two rules, so the machinery loses its pad-only names:

| Now | Becomes |
|---|---|
| `with-pad-departures` | `with-departures` |
| `capture-pad-departures` | `capture-departures` |
| `settle-pad-departures` | `settle-departures` |
| `pad-departed-cell-p` | `departed-cell-p` |

Their bodies do not change. The setter for `:floats` and `:pinned` runs its write inside `with-departures`, for showing as well as hiding: showing a tier can also take a previewed window from the cell below it.

What follows for the keyboard:

| Act | Keyboard |
|---|---|
| hide the tier that has it | the most recent window the current context still owns, or none |
| hide any other tier | stays |
| show pins | stays; the pointer was dropped when they were hidden |
| show own floats | returns to a float only when that float is still the context's most recent focus; a window focused since then keeps it |

The last row needs no code. The presented cell was never departed, so its stored history still has the float first, and the filter lets it through again.

### A drag ends with its tier

`settle-drags` runs after each `arrange` and ends a drag that `drag-live-in-p` no longer allows. That test asks whether the drag's cell is shown. The presented cell always is, and the pinned cell now stays so too, so the test also asks whether the window is still drawn from that cell:

```lisp
(member (drag-window drag) (held-windows wm cell) :test #'eq)
```

A dragged float stays where its last step put it. A drag of a tile goes on when the floats above it are hidden (DEC-321).

`display-as-rendered-p` stops a drag from starting, and a swap from dropping, on a display that changed since it was last drawn. It compares cells, which a visibility write leaves alone. `wm-rendered-cells` becomes `wm-rendered-tiers`, a list of `(cell . layer)` pairs bottom to top, and the test compares it with the same list taken now. One function, `shown-tiers`, gives the list to `render` and to the test.

<!-- doctrine:section sec-4 -->
## Commands

### The tier commands

A new file, `src/commands/tiers.lisp`, holds them. All are unbound.

| Command | Does |
|---|---|
| `show-tier TIER` | sets the flag true |
| `hide-tier TIER` | sets it false; nothing when the tier is already hidden |
| `toggle-show-tier TIER` | reads the query, then runs one of the two (DEC-243) |
| `toggle-show-floats`, `toggle-show-pinned`, `toggle-show-pad-tier` | `toggle-show-tier` with its tier, made by `define-command-family` |

The last row is a stand-in. A key can bind one by name, so on-screen help can show what the key does, where a closure shows nothing. Remove these three when a key can bind a command with its arguments (DEC-320, IMP-019).

`TIER` is a new parameter type. Its parser, beside the other parsers in `src/model/control.lisp`, turns `floats`, `pinned` or `pad` into the tier name and answers NIL for anything else, so the socket refuses it like any other bad argument.

`hide-pad` becomes a call of `(hide-tier :pad)`. `show-pad` and `toggle-show-pad` keep their own work: they take a pad's name, focus, and launch.

The `tiers` query gives one item for each tier, bottom to top, with the fields `tier` (a string) and `shown` (a boolean):

```
$ orrery --json tiers
[{"tier":"floats","shown":true},{"tier":"pinned","shown":false},{"tier":"pad","shown":false}]
```

### Moving and showing are separate

A command that brings a window into view is made of two calls: one moves or floats the window and never writes visibility, the other shows its tier (DEC-319). Both are exported, so binding a version that leaves the tier hidden takes only the first.

The second call is one primitive in `orrery.wm`:

```lisp
(defun reveal-window (window &optional (wm *wm*))
  "Show the tier that hides WINDOW: the current context's floats, else the
pins. Nothing when a shown cell holds it, or when neither floats it: a pad is
never shown for a window in it."
  ...)
```

| Command | First call, usable alone | Then |
|---|---|---|
| `pin` | `pin-window` | `(show-tier :pinned)` |
| `toggle-floating` | `toggle-selection-floating`, today's command body | `reveal-window` for each window it acted on |
| `move-window` | `transfer-window`, the move with the overlay's keyboard rule | `reveal-window`, only when the destination is the current context |
| `unpin` | `transfer-window` | through `move-window` |

Three points an implementor could get wrong:

- `toggle-floating-in-context` and `move-to-context` never write visibility. `pin` and `send-to-pad` float a tile through the first before they move it, and a write there would show the current context's floats by accident.
- `toggle-selection-floating` on an overlay's window moves it into the current context and tiles it there. It calls `transfer-window`, not `move-window`, for the same reason.
- In `move-window` the reveal runs inside `with-overlay-focus`. That macro gives the keyboard back to a window that left an overlay only when a shown cell holds it.

`send-to-pad`, and an application launched into a pad, write no flag (DEC-282, DEC-283, DEC-287). Neither does a move into a context that is not current.

### pin and unpin

`pin` moves the focused window to the pinned context, floating it first when it is a tile, then shows the pins. It answers what `move-to-context` did, and shows nothing after a refusal.

`send-window-to-pad` already floats a tile and moves it into an overlay. That body becomes `send-to-overlay (window source overlay)`, in `tiers.lisp`, and takes any overlay. `pin-window` calls it with the pinned context, and `send-window-to-pad` keeps only the pad's messages. Like `send-to-pad`, `pin-window` refuses a window that cannot be attached before it floats anything.

`unpin` is `move-window` from the pinned context to the current one, plus the two messages of the config version. One behaviour changes: the keyboard follows the window out of the pins, as it does for every `src` command that takes a window out of an overlay.

### Focusing a window by name

`focus-window` finds no shown cell for a window in a hidden tier. Today it would then switch to a context that holds the window and focus nothing. It now does this (DEC-322):

```mermaid
flowchart TD
  start["focus-window WINDOW"] --> shown{"A shown cell holds it?"}
  shown -- yes --> focus["Focus it"]
  shown -- no --> sequence{"A context of the sequence holds it?"}
  sequence -- yes --> switch["Switch there, reveal-window"] --> focus
  sequence -- no --> pinned{"The hidden pins hold it?"}
  pinned -- yes --> reveal["reveal-window"] --> focus
  pinned -- no --> refuse["Refuse, as today: only a pad holds it, or no context"]
```

The switch and the reveal are both in `focus-in-context`, which `carry-to-next-context` and `carry-to-previous-context` also use. So a float carried into a context whose floats are hidden stays in view. `raise-or-run` and the tree picker go through `focus-window` and need no change.

`toggle-pinned-focus` and `focus-other-layer` pass over a hidden tier. They move between what is drawn and do not ask for one window.

<!-- doctrine:section sec-5 -->
## Restart state

The format goes from 5 to 6. An older file starts fresh, by the existing mismatch path (DEC-194).

Each saved context gains one required key, `:floats-shown`, a boolean, after `:visited`:

```lisp
(:id "k3v9x2a" :role :pinned :ordinal 0 :name nil :policy nil :visited nil
 :floats-shown nil :tree (...) :floating (...))
```

The pad's flag stays in the top-level `:pad` key.

| Case | Result |
|---|---|
| the key is missing, or not a boolean | the file is refused, as for `:visited` |
| a `:pad` context has it false | the file is refused: orrery never writes one |
| a second pinned context, or a nameless pad, joins the sequence | its floats are shown, whatever it was saved with; it was hidden as an overlay, not as a context |
| no pinned context in the file | the fresh one shows its floats |

`context-facts` carries the fact for both the snapshot and the saved state, and `context-facts-equal-p` compares it. Without that the saver would not see a hide, and the last choice would be lost. The snapshot is then published to subscribers too, but `change-events` compares no such fact, so the event stream sends nothing until IMP-159.

`build-saved-context` writes the slot directly, as the pad's flag is written (DEC-295): no window is adopted yet, so there is nothing to settle. The saved focus list may name hidden windows. They stay in the stored history, the filter passes over them, and the keyboard starts on the most recent window the current context owns.

<!-- doctrine:section sec-6 -->
## Code impact and verification

### Code impact

| Path | Change |
|---|---|
| `src/wm/context.lisp` | the slot; `context-shown-layers`; `cell-layers`; `shown-tiers`; `tier-shown-p` and its setter; `reveal-window`; the departures renamed |
| `src/wm/drag.lisp`, `src/wm/wm.lisp` | the two drag checks; `wm-rendered-tiers` in place of `wm-rendered-cells` |
| `src/wm/restore.lisp` | the slot in the snapshot and in `build-saved-context` |
| `src/model/restart-state.lisp` | format 6: the fact, its check, encoder, comparison, and the demotion rule |
| `src/model/control.lisp` | the tier name parser |
| `src/commands/tiers.lisp` (new), `orrery.asd` | the tier type and commands, `send-to-overlay`, `pin-window`, `pin`, `unpin`; loads after `commands` and before `pads` |
| `src/commands/commands.lisp` | `transfer-window`, `toggle-selection-floating`; `move-window`, `toggle-floating`, `focus-window`, `focus-in-context` |
| `src/commands/pads.lisp` | `hide-pad`; `send-window-to-pad` over `send-to-overlay` |
| `src/commands/queries.lisp` | the `tiers` query |
| `src/packages.lisp`, `t/layers.lisp` | exports: `tier-shown-p` and `reveal-window` in the curated facade, the rest through `orrery.commands` |
| `docs/contexts.md`, `docs/control-socket.md` | hiding and showing tiers; the query; show and hide of any tier under "What isn't reported" |
| `t/tiers.lisp`, `t/drag-session.lisp`, `t/commands.lisp`, `t/pads.lisp`, `t/context.lisp`, `t/cell.lisp`, `t/restart-state.lisp`, `t/restore.lisp`, `t/pads-headless.lisp`, `t/fixtures/**` | the tests below; readers of `wm-rendered-cells`; the context fixtures |

There is no new shipped default variable, so no perturbation row.

The two fixtures that rebuild a context slot by slot, `saved-context-from-literal` and `context-with`, must carry the new fact before any comparison is tested. One that drops it makes a hidden and a shown context compare equal, and the test proves nothing.

`t/fixtures/wm.lisp` has its own `pin-window` and `unpin-window`, which take a WM and a seat. They copy the config commands, so their tests move to the shipped ones and the fixtures go.

### Key tests

Model, pure:

- a context round-trips with its floats hidden; a missing or non-boolean flag, and a pad with it false, refuse the file; a format 5 file is refused on its header
- a demoted overlay joins the sequence with its floats shown
- two snapshots that differ only in the flag are not the same saved state
- the parser takes the three names and nothing else

WM, over a WM without river:

- for `:floats` and `:pinned`: hidden, its windows are in no tier, unowned and not shown, and still in their cell and its stored plan; shown again, the tiers are as before
- hiding one context's floats leaves another's shown
- a window both pinned and tiled in the base goes back to the base while pins are hidden
- hiding the tier with the keyboard moves it to the current context's most recent window; with none, no window has it
- shown again, pins do not take the keyboard; own floats do only when nothing was focused since
- hiding a previewed window's tier ends the switch; hiding another tier does not
- a float drag ends when its tier is hidden and the box stays at its last step; a tile drag goes on; a press after a hide and before the next render starts nothing
- `:pad` through the tier primitives does what `pad-shown-p` does, the refusal included

Commands:

- each row of the "Moving and showing" table: the command shows the tier, and its first call alone does not
- `send-to-pad` and `pin` from a tile leave the current context's floats hidden; so does `toggle-floating` on a pin, which ends as a tile
- a move into a context that is not current leaves that context's flag
- `focus-window` for each end of the flowchart, and a float carried into a context with hidden floats
- `pin` and `unpin`: each outcome of the move, a tile and a float, and a refusal that changes nothing
- `tiers` reports the three flags, with no pad chosen too

Headless, one test: with river, hiding and showing pins hides and shows the real window, and a restart keeps it hidden.

### Done

The suites and lint are green with zero warnings (POL-001) and the default-perturbation run is green (POL-002). Tests supply their own state and read no user config (STD-001).

The user checks live: each toggle on a key, a hide during a drag, and an app key for a window in a hidden tier. Their config defines its own `pin` and `unpin`, which replace the shipped ones when it loads and do not show the tier. Retiring those copies is offered then and done only with their agreement.

### Reconcile owes

- SPEC-003: the flag for each tier, the filter, and departures on any visibility write
- SPEC-004: format 6 and the new key
- SPEC-001: the `tiers` query
- DEC-284: a note that its rules now run on every visibility write
- a chore to move the live restart file from format 5 to 6 before the user reloads, as CHR-041 did

