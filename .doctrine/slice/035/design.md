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
  reveal["reveal-float: float, unpin, move, carry, focus by name"] --> setter
  focus["focus-window, for a hidden pin"] --> setter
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

`tier-shown-p (tier-name &optional (wm *wm*))` answers T or NIL: for `:pad`, NIL when no pad is current. The setter takes the same arguments, returns the value stored, and runs its departures whether or not the value changed. A refusal returns NIL and changes nothing.

- For `:floats` and `:pinned` the setter writes the slot of the current or the pinned context, inside the departures of the next section.
- For `:pad` both delegate to `pad-shown-p` and its setter. So showing with no current pad is refused, and showing makes no focus request. `show-pad NAME` stays the command that chooses a pad and focuses it (DEC-282, DEC-283).
- Any other name is an error from `ecase`. The control socket refuses it earlier, when it parses the argument.

Neither has anything to do with `tier-cell`, `tier-layer` and the other readers of a `tier` value, which is one layer of one cell (DEC-270). The docstrings of both say that they take a name.

### Cases that need no code

- **An empty tier** can be hidden. The flag is kept, so a float put there later by a command of this design shows the tier first, and one put there by a config that calls `toggle-floating-in-context` directly stays out of sight.
- **New windows** arrive as tiles, or in a pad by its claim, so no flag affects them.
- **A hidden fullscreen or maximised float** shows no zoom. `arrange` gives `replan` the windows the cell owns, and `show-zoom` passes over any other, so the tiles are drawn and can be dragged.
- **Closing a context** drops its flag with it. A blank context that the sequence opens shows its floats.
- **The lock screen** is not a tier and is not affected.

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

What follows for the keyboard, for every seat:

| Act | Keyboard |
|---|---|
| hide the tier that has it | goes to the most recent window in the seat's history for the current context that the context owns now, or to none |
| hide any other tier | stays, with one exception, for pins: below |
| show pins | stays, with one exception: below |
| show own floats | goes to a float only when that float is first in the seat's stored history for the context |

The exceptions concern a window that is pinned and also in the current context. While the pins are shown they own it, and the base does not take the keyboard to it, as today. So showing pins takes the keyboard off such a window, to the next one in the seat's history that the context owns, or to none. The stored history does not change, so hiding the pins gives the keyboard back to that window, unless the seat has focused another since.

The last row needs no code. The presented cell was never departed, so its stored history is unchanged and the filter lets the float through again. Two things put another window first: focusing one, and leaving the context and coming back, since `enter-context` records the window it falls back to. It records nothing for a seat whose keyboard is in an overlay. A second seat that last used a float there gets it back too, whichever seat showed the tier.

### A drag ends with its tier

`settle-drags` runs after each `arrange` and ends a drag that `drag-live-in-p` no longer allows. That test asks whether the drag's cell is shown. The presented cell always is, and the pinned cell now stays so too, so the test must also ask whether the cell still owns the window. `drag-live-p`, the pure half, gains the argument `:owned`, the windows the drag's cell owns, and answers NIL for every kind when the dragged window is not among them. `drag-live-in-p` passes `(owned-windows wm cell)`.

That covers a tier that is hidden, and a tile that a tier above takes: showing pins ends the drag of a tile that is also pinned, whichever seat drags it.

A dragged float stays where its last step put it.

A drag of a tile goes on when the floats above it are hidden (DEC-321). Two comparisons would end it today, because both read floats that a tile drag does not depend on:

- `drag-live-p` wants the focus history to equal the one the drag's plan was made from, and hiding takes the floats out of the history. For `:resize` and `:swap` it compares the two histories less every window that is not in the drag's tree. The rest of `plan-current-p` applies as before.
- `same-tiles-p`, which a swap also asks, compares every entry of two plans, floats included, and floats are ordered by that history. It compares the tiled layer alone, as its name says. A float added, removed or moved during the drag still ends it, by the floating input that `plan-current-p` compares; the checks in `t/drag.lisp` that `same-tiles-p` sees a float change move to `drag-live-p`.

A swap must also find its target among what is drawn now. `drag-target` hit-tests the whole plan made at the grab, so a float hidden since would still stop a drop on the tile it covered. It hit-tests the tiled layer of the cell's stored plan instead, `(layer-plan plan :tiled)`, the plan last drawn. The grab's plan has the same tiles, since `same-tiles-p` is asked first, but where two tiles' rings overlap the focused one wins, and the focus may have changed since the grab (RV-216 F-3; user, 2026-12-16). The tiers above the tiles now, which it already takes as an argument, say where a float is in the way, the context's own floats among them.

A change in the tiles' own history still ends the drag, since it can change which tile a tabbed container shows. Showing or hiding pins makes such a change when a pinned window is also a tile of the dragged tree and is in the primary seat's history there, first or not: the context loses or regains that tile.

Focusing a float during a tile drag no longer ends the drag either, unless the float is fullscreen or maximised. It is then drawn over the tiles, where no drag could start (QUE-009). A pure reader in `src/model/display.lisp` says when that is so:

```lisp
(defun zoomed-float-drawn-p (tiers)
  "True when a zoomed float of TIERS, bottom to top, is drawn over the tiles:
the topmost fullscreen window is a float or, with none fullscreen, a float is
maximised."
  (let ((fullscreen (find-if #'plan-fullscreen-p tiers
                             :key #'tier-plan :from-end t)))
    (if fullscreen
        (eq :floating (tier-layer fullscreen))
        (some (lambda (tier)
                (and (eq :floating (tier-layer tier))
                     (plan-zooms (tier-plan tier))))
              tiers))))
```

River shows only the topmost fullscreen window, so a float that is maximised, or fullscreen in a lower tier, does not count behind one. `drawn-tiers` is no help here: it stops at the lowest.

`settle-drags` asks this of `wm-tiers`, and ends each running `:resize` and `:swap`, and no other kind, when it is true. Only `settle-drags` asks, because it runs just after `arrange`, when every plan is current. `drag-live-in-p` runs before `arrange` too, where a pad shown a moment ago still has its plan from before it was hidden. So a step or a drop that arrives in the same batch of events as the focus still acts, on the tiles the user saw.

The rule is about what is drawn, so it also holds when showing a tier brings such a float into view without focusing it. A tile's own zoom keeps QUE-009's answer: when a client asks for one during a drag, a swap ends and a resize goes on.

`display-as-rendered-p` stops a drag from starting, and a swap from dropping, on a display that changed since it was last drawn. Today it compares cells, so it would miss a visibility write. `wm-rendered-cells` becomes `wm-rendered-layers`, a list of `(cell . layer)` pairs bottom to top, and the test compares it with the same list taken now. One function, `shown-layers`, gives the list to `render` and to the test.

### A press on chrome that is going

A press on a title or a bar is acted on after the events of its batch, so a hide in the same batch can come first. `press-chrome` then finds the pinned cell still shown, and would focus the window's tile below. It also asks that the region's window is one of `held-windows` of the region's cell, so a press on a window that its cell no longer draws does nothing, as one on a hidden pad's does today. A float that became a tile of the same cell in that batch is still drawn, and a press on its old title focuses it, as today.

<!-- doctrine:section sec-4 -->
## Commands

### The tier commands

A new file, `src/commands/tiers.lisp`, holds them. All are unbound.

| Command | Does |
|---|---|
| `show-tier TIER` | sets the flag true |
| `hide-tier TIER` | sets it false; when the tier is already hidden, does not call the setter |
| `toggle-show-tier TIER` | reads the query, then runs one of the two (DEC-243) |
| `toggle-show-floats`, `toggle-show-pinned`, `toggle-show-pad-tier` | `toggle-show-tier` with its tier, made by `define-command-family` |

Each answers whether the tier is shown afterwards, T or NIL. `show-tier :pad` with no current pad is refused by the setter and answers NIL.

The last row is a stand-in. A key can bind one by name, so on-screen help can show what the key does, where a closure shows nothing. Remove these three when a key can bind a command with its arguments (DEC-320, IMP-019).

`TIER` has a new parameter type, `tier-name`. Its parser, `parse-tier-name`, sits beside the other parsers in `src/model/control.lisp` with the list of the three names, `*tier-names*`, which the query reads too. It turns `floats`, `pinned` or `pad` into the tier name and answers NIL for anything else, so the socket refuses it like any other bad argument.

`hide-pad` becomes a call of `(hide-tier :pad)`. `show-pad` and `toggle-show-pad` keep their own work: they take a pad's name, focus, and launch.

The `tiers` query gives one item for each tier, bottom to top, with the fields `tier` (a string) and `shown` (a boolean). Its line has both, in that order. With no current pad, `pad` is not shown:

```
$ orrery --json tiers
[{"tier":"floats","shown":true},{"tier":"pinned","shown":false},{"tier":"pad","shown":false}]
```

### Moving and showing are separate

A command that brings a window into view is made of two calls: one moves or floats the window and never writes visibility, the other shows its tier (DEC-319). Both are exported, so binding a version that leaves the tier hidden takes only the first.

The second call is one primitive in `orrery.wm`:

```lisp
(defun reveal-float (window &optional (wm *wm*))
  "Show the current context's floats when that context floats WINDOW, whatever
other cell shows it. Write nothing when they are shown. Answer T when the
context floats WINDOW, else NIL."
  ...)
```

It asks about the current context and not whether WINDOW is in view. A window that is also pinned may be in view already, and the floats it was put among must still be shown (DEC-319).

| Command | First call, usable alone | Then |
|---|---|---|
| `pin` | `pin-window` | `(show-tier :pinned)` |
| `toggle-floating` | `toggle-selection-floating`, today's command body | `reveal-float` for each window selected, unless the keyboard was in an overlay |
| `move-window` | `transfer-window` | `reveal-float`, when the destination is the current context and the move was not refused |
| `unpin` | the same two, as a call of `move-window` | |

The primitives run on the WM thread and take resolved values, not designators:

| Primitive | Does and answers |
|---|---|
| `transfer-window (window destination source)` | `move-to-context` inside `with-overlay-focus`; answers its outcome: `:moved`, `:detached`, `:unchanged`, or NIL after a refusal |
| `toggle-selection-floating ()` | what `toggle-floating` does today, with the same refusals and answer |
| `pin-window (&optional (window (focused-window)))` | floats WINDOW in the context that shows it when it tiles there, then moves it to the pinned context; answers the move's outcome, or NIL with no window, no shown cell holding it, or a refusal |
| `send-to-overlay (window source overlay)` | the body `pin-window` and `send-window-to-pad` share; answers the move's outcome, or NIL after a refusal |

`toggle-floating` collects `selected-run-windows` before the first call and runs `reveal-float` on each after it. One that became a tile, or stayed one after a refusal, shows nothing. With the keyboard in an overlay it reveals nothing at all: the window ends as a tile, or the command is refused and changes nothing. `toggle-floating` and `move-window` answer what their first call did.

Three points an implementor could get wrong:

- `toggle-floating-in-context` and `move-to-context` never write visibility. `pin` and `send-to-pad` float a tile through the first before they move it, and a write there would show the current context's floats by accident.
- `toggle-selection-floating` on an overlay's window moves it into the current context and tiles it there. It calls `transfer-window`, not `move-window`, for the same reason.
- `move-window` wraps both calls in its own `with-overlay-focus`. The macro gives the keyboard back to a window that left an overlay only when a shown cell holds it, and the one inside `transfer-window` runs too early to see the revealed tier. Nesting is safe: the outer one does nothing when the inner one has already given the keyboard back.

`send-to-pad`, and an application launched into a pad, write no flag (DEC-282, DEC-283, DEC-287). Neither does a move into a context that is not current.

### pin and unpin

`pin` moves the focused window to the pinned context, floating it first when it is a tile, then shows the pins. It answers what `pin-window` did. On any of the three outcomes it shows the pins; after NIL it shows nothing. It gives no message of its own.

`send-window-to-pad` already floats a tile and moves it into an overlay. That body becomes `send-to-overlay`, in `tiers.lisp`, and takes any overlay. Its helper `send-float-first-p` moves there with it. `pin-window` calls it with the pinned context, and `send-window-to-pad` keeps only the pad's messages. Like `send-to-pad`, `pin-window` refuses a window that cannot be attached before it floats anything.

`unpin` is `move-window` from the pinned context to the current one, and answers its outcome. It keeps the config version's two messages:

- `:moved`: "unpin: moved window ~A into the current context."
- `:detached`: "unpin: the current context already held window ~A; only unpinned it."

Without a focused window it does nothing and answers NIL. A focused window that is not pinned is refused by `move-to-context`, and nothing changes. One behaviour changes: the keyboard follows the window out of the pins, as it does for every `src` command that takes a window out of an overlay.

### Focusing a window by name

`focus-window` finds no shown cell for a window in a hidden tier. Today it would then switch to a context that holds the window and focus nothing. It now does this (DEC-322):

```mermaid
flowchart TD
  start["focus-window WINDOW"] --> shown{"A shown cell holds it?"}
  shown -- yes --> focus["Focus it"]
  shown -- no --> sequence{"A context of the sequence holds it?"}
  sequence -- yes --> switch["Switch there, reveal-float"] --> focus
  sequence -- no --> pinned{"The hidden pins hold it?"}
  pinned -- yes --> reveal["Show the pins"] --> focus
  pinned -- no --> refuse["Refuse, as today: only a pad holds it, or no context"]
```

The switch and the reveal are both in `focus-in-context`, which `carry-to-next-context` and `carry-to-previous-context` also use. So a float carried into a context shows that context's floats, also when a pin shows the window already. `raise-or-run` and the tree picker go through `focus-window` and need no change.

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

`context-facts` carries the fact for both the snapshot and the saved state, and `context-facts-equal-p` compares it. Without that the saver would not see a hide, and the last choice would be lost. The snapshot is then published to subscribers too, but `change-events` compares no such fact, so no event names the flag until IMP-159. A hide that moves the primary seat's keyboard still sends a `focus` event. Another seat's does not, as today: the snapshot holds the primary seat's keyboard only.

`build-saved-context` writes the slot directly, as the pad's flag is written (DEC-295): no window is adopted yet, so there is nothing to settle. The saved focus list may name hidden windows. They stay in the stored history, the filter passes over them, and the keyboard starts on the most recent window the current context owns.

<!-- doctrine:section sec-6 -->
## Code impact and verification

### Code impact

| Path | Change |
|---|---|
| `src/wm/context.lisp` | the slot; `context-shown-layers`; `cell-layers`; `shown-layers`; `tier-shown-p` and its setter; `reveal-float`; the departures renamed |
| `src/wm/drag.lisp`, `src/wm/wm.lisp` | the two drag checks; `wm-rendered-layers` in place of `wm-rendered-cells` |
| `src/model/drag.lisp`, `src/model/plan.lisp` | `drag-live-p`: the history it compares and `:owned`; `drag-target`; `same-tiles-p` |
| `src/model/display.lisp` | `zoomed-float-drawn-p` |
| `src/model/chrome.lisp` | `swap-outlines` and `desired-chrome` take the plan being drawn, so the outline and the drop read one plan (RV-216 F-3) |
| `src/wm/seat.lisp` | the check in `press-chrome` |
| `src/wm/restore.lisp` | the slot in the snapshot and in `build-saved-context` |
| `src/model/restart-state.lisp` | format 6: the fact, its check, encoder, comparison, and the demotion rule |
| `src/model/control.lisp` | `*tier-names*` and `parse-tier-name` |
| `src/commands/tiers.lisp` (new), `orrery.asd` | the tier type and commands, `send-float-first-p`, `send-to-overlay`, `pin-window`, `pin`, `unpin`; depends on `commands`, and `pads` depends on it |
| `src/commands/commands.lisp` | `transfer-window`, `toggle-selection-floating`; `move-window`, `toggle-floating`, `focus-window`, `focus-in-context` |
| `src/commands/pads.lisp` | `hide-pad`; `send-window-to-pad` over `send-to-overlay` |
| `src/commands/queries.lisp` | the `tiers` query |
| `src/packages.lisp`, `t/layers.lisp` | from `orrery.model`: `*tier-names*`, `parse-tier-name`, `zoomed-float-drawn-p`, and the `floats-shown-p` readers of `context-facts`, `live-context` and `saved-context`; from `orrery.wm`: `context-floats-shown-p`, `shown-layers`, `tier-shown-p`, `reveal-float`, and `wm-rendered-layers` in place of `wm-rendered-cells`; from `orrery.commands`: the commands, `pin-window`, `transfer-window` and `toggle-selection-floating`, which the facade takes whole; in the curated facade: `tier-shown-p` and `reveal-float` |
| `docs/contexts.md`, `docs/control-socket.md` | hiding and showing tiers; the query; show and hide of any tier under "What isn't reported" |
| `docs/architecture.md`, `docs/session.md` | the table of files; format 6 |
| `t/tier-visibility.lisp` (new), `t/tiers.lisp`, `t/plan.lisp`, `t/drag.lisp`, `t/drag-session.lisp`, `t/commands.lisp`, `t/pads.lisp`, `t/context.lisp`, `t/cell.lisp`, `t/seat.lisp`, `t/restart-state.lisp`, `t/restart-headless.lisp`, `t/events.lisp`, `t/restore.lisp`, `t/saver.lisp`, `t/properties.lisp`, `t/context-headless.lisp`, `t/pads-headless.lisp`, `t/fixtures/**` | the tests below; readers of `wm-rendered-cells`; the context fixtures |

There is no new shipped default variable, so no perturbation row.

The fixtures in `t/fixtures/restart-state.lisp` that build, copy or compare a context slot by slot must carry the new fact before any comparison is tested: `context-literal`, `saved-context-from-literal`, `saved-context-form`, `live-context-of`, `context-scalars` and `context-with`. `context-scalar-changes` gains a row for it, which the property tests of the saver and the codec then cover. One that drops it makes a hidden and a shown context compare equal, and the test proves nothing.

`t/fixtures/wm.lisp` has its own `pin-window` and `unpin-window`, which take a WM and a seat. They copy the config commands, so their tests move to the shipped ones and the fixtures go.

### Key tests

Each decision is tested as a pure function, with a row for each case. A test over a WM shows only that the WM asks it, or covers what depends on stored focus or on the order of events. Where a present test covers the path, it gains a case.

Model, pure:

- a context round-trips with its floats hidden; a missing or non-boolean flag, and a pad with it false, refuse the file; a format 5 file is refused on its header
- a demoted overlay joins the sequence with its floats shown
- two snapshots that differ only in the flag are not the same saved state, and give no event
- the parser takes the three names and nothing else
- `drag-live-p`, for a resize and a swap: live when the histories differ only by floats; ended when a tile of the tree enters or leaves the history, first or not, and when a float is added, removed or moved; for every kind, ended when `:owned` lacks the window
- `same-tiles-p` is not changed by a float
- `drag-target` reads the plan it is given, the cell's stored one and not the grab's: it answers the tile under a float of that plan, and nothing where a tier above now has a float; its present test that a float of its own plan is no target changes to that
- `zoomed-float-drawn-p`: true for a fullscreen and for a maximised float; false for an ordinary float, for a zoomed tile, and for a float maximised behind a fullscreen tile; true with a tile and a pin both fullscreen

WM, over a WM without river:

- for `:floats` and `:pinned`: hidden, its windows are in no tier and unowned, still in their cell and its stored plan, and one that is also a tile of the base goes back to it; shown again, the tiers are as before; another context's floats are not affected, and `check-tiles-drawn` answers the same; an empty tier keeps its flag
- `:pad` through the tier primitives does what `pad-shown-p` does, the refusal included
- the keyboard, for each of two seats: hiding the tier that has it gives it to the most recent window, or to none; a window both pinned and in the current context loses it when pins are shown and regains it when they are hidden, unless the seat has focused another since; own floats get it back when one is first in the stored history
- a context whose last focus is a float, hidden while another context was current, gives the keyboard to its next window when it becomes current
- hiding a previewed window's tier ends the switch, and so does showing pins that take the previewed window
- a hidden fullscreen float shows no zoom, and a tile under it can be dragged once the hide is rendered, not before
- `settle-drags`: hiding the floats ends a float's drag, its box at the last step, and leaves a tile's swap running, which then drops on a tile the float had covered; showing pins with a maximised float ends a tile's resize, and showing pins ends a second seat's drag of a tile that is also pinned and that the base still holds
- a pad shown again after its window left fullscreen unseen leaves a resize running, with a step in the same batch as the show
- `reveal-float` shows the floats for a window the context floats, also when a pin shows it, and writes nothing for a tile or for a window only an overlay holds

The present test in `t/seat.lisp` that a press on a float's title focuses the float while the cell holds it gains a case: the title is a pin's, the window is also a tile of the base, and pins were hidden first. The press does nothing.

Restore:

- a saved context with hidden floats comes back hidden, for a sequence context and for the pins
- a saved focus on a hidden window gives the keyboard to the next window the current context owns

Commands:

- each row of the "Moving and showing" table: the command shows the tier, and its first call alone does not
- `show-tier`, `hide-tier` and `toggle-show-tier` answer whether the tier is shown; `hide-tier` of a hidden tier runs no departures
- `send-to-pad`, a launch into a pad, and `pin` from a tile leave the current context's floats hidden; so does `toggle-floating` on an overlay's window, when it ends as a tile and when it is refused because another overlay holds it too, the window being also a hidden float of the current context
- `toggle-pinned-focus` does nothing from the tiles while pins are hidden
- a move into a context that is not current leaves that context's flag
- a move into the current context of a float that is also a shown pin shows that context's floats
- `unpin` into a context with hidden floats leaves the keyboard on the window
- `focus-window` for each end of the flowchart, and a float carried into a context with hidden floats, with and without a pin that shows it
- `pin` and `unpin`: each outcome of the move and its message, a tile and a float, and a refusal that changes nothing, `unpin` of a window that is not pinned included
- `tiers` reports the three flags, with no pad chosen too

Headless, one test: with river, hiding and showing pins hides and shows the real window, and a restart keeps it hidden.

### Done

The suites and lint are green with zero warnings (POL-001) and the default-perturbation run is green (POL-002). Tests supply their own state and read no user config (STD-001).

The user checks live: each toggle on a key, a hide during a drag, and an app key for a window in a hidden tier. Their config defines its own `pin` and `unpin`, which replace the shipped ones when it loads and do not show the tier. Retiring those copies is offered then and done only with their agreement.

### Reconcile owes

- SPEC-003: the flag for each tier, the filter, departures on any visibility write, and `wm-rendered-layers` in place of `wm-rendered-cells`
- SPEC-004: format 6 and the new key
- SPEC-003 and SPEC-005: `pin` and `unpin` are in `src`, which closes SPEC-003's open question; IMP-155 resolved
- SPEC-005: `tier-shown-p` and `reveal-float` among the curated exports
- SPEC-001: the `tiers` query
- IMP-019: the three stand-in commands exist and are to be removed with it (DEC-320)
- QUE-009: a note that a float's zoom now ends a tile drag
- DEC-284: a note that its rules now run on every visibility write
- SPEC-006: what a drag needs, and when it ends
- REQ-048, REQ-050, REQ-054, REQ-055 and REQ-068: the same rules, in their criteria
- DEC-246: a note that the drawn fact is now `wm-rendered-layers`

No chore is owed for the live restart file: the user restarted without moving it, and CHR-042 is closed as obsolete.

