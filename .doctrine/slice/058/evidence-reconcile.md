# SL-058: what the governing texts must say (PHASE-17/EX-3)

The list `/reconcile` works from. Written 2027-01-01 against the source at 72a2fc900. Nothing governed was edited.

**How to read it.** Text in “curly quotes” is quoted from the record. "Must say" is the sense, not final wording. ADR, PRD, SPEC and REQ
texts change by a revision (REV); a decision (DEC), an assumption or a concept by a dated note in its body, or a change of status.
Rows marked **+** are texts EX-3 does not name.

**Terms.** *Output*: a display as river presents it. *Monitor*: orrery's lasting record of a display, connected or not. *Cell*: one
context on one monitor. *Shared context*: the one every display shows unless it is *held*, when it keeps its own. *Current context*: the
one the *focused* display shows; the focused display is the connected one used last. *Host*: the monitor that has the windows of
one that is unplugged.

---

## 1. Governing texts

### ADR-005, contexts × outputs (the decision most changed)

| where | now | must say |
|---|---|---|
| Decision | “Exactly one context is current. Every output shows its cell of that context.” | Every output shows its cell of one *shared* context, except one the user holds, which shows its cell of the context it is held on. Exactly one context is current: the one the focused output shows (DEC-517, DEC-525). |
| Decision, diagram | “current context: these are shown” | The shared context's row is shown, and a held output's own cell in place of its cell there. |
| Decision | “so a later move to a per-output current context (PRD-001's OQ-1, tags or multi-context views) changes one place” | That move is made, as hold. |
| Decision | “Each context remembers its focused output” | Each context remembers the output it was last used on (`last-monitor`). Which output is focused is not kept by the context: it follows from one order of use of the monitors. A switch goes to the context's last output, unless that one is held or gone, or the keyboard is in a pin or shown pad of a display that follows. |
| Decision | “the cell's tree is grafted as a subtree into a surviving cell of the same context, and can be restored when the output returns” | Its tiles enter the same context's cell on the connected output used last, as one container at the end of its root; floats keep their boxes. The cell keeps a record of its old tree. When the output returns, each window still in the host's cell goes back to its old place with the marks it has now; one the user has sent elsewhere stays there. With no output connected nothing moves (DEC-518, DEC-528, DEC-531, ruling 6). |
| Decision | “A **cell** is one context on one output” | Right, if "output" means the remembered display. Say that cells are kept for a display that is away, and that a display that is empty, away and not held is forgotten. |
| Negative | “Two contexts cannot both be current until the current-context accessor is generalised.” | Delete. Two contexts can be in view at once, on a held and a following output; still one is current. |
| Embed bullet | “A cell may show another context's tiles through an *embed*” | It shows one *cell* of the other context: an embed names a context and a display (DEC-519). |
| Verification | “output add and remove” | Now true as written: `t/display-properties.lisp`. No change. |

### Other ADRs

| id | where | now | must say |
|---|---|---|---|
| **+** ADR-004 | §1 | “An embed is a leaf that names another context and shows that context's tiled tree” | It names a context and a display, and shows that context's tree there. |
| **+** ADR-004 | rule table, `run-h` | “the strip may run past the output” | Right. Optional addition: with a second output, what runs past is cut at the edge when drawn, and the plan is unchanged. |
| ADR-002, ADR-003, ADR-006 | | | No change. ADR-003's revisit trigger for several outputs has fired: one line that it was looked at, and layering stands. |

### PRD-001

| where | now | must say |
|---|---|---|
| § Context switch | “Every output shows that context's windows in its remembered arrangement; other windows are hidden.” | Every output that is not held does. A held one is passed by; with every output held, the switch is refused. |
| § Outputs | “A removed output's windows move to remaining outputs in the same context, keeping their grouping.” | They move to one remaining output, the one used last, in the same context, keep their grouping, and go back when the output returns. With none left nothing moves. |
| § Outputs | “A new output gets an empty window list in each context.” | Except a display orrery remembers, which gets its windows back, and one that comes when none is connected and matches none, which takes over the layout used last (ruling 7). |
| § Outputs | (nothing) | Add: the user can hold an output on a context; focus and windows go to another output by command or by direction. |
| § Scratchpad toggle | “its windows show over the current context, in place of any other shown scratchpad” | On the focused output, in place of any other there. Each output can show one. |
| § Pointer | “No drag starts while a zoom is shown.” | With several outputs a fullscreen window stops drags on its own output only. |
| OQ-4 | “One slot shows at most one pad, over whichever context is current; showing another pad replaces it.” and “More than one output: IMP-004.” | One slot for each output. An application's pad comes to the output that summons it; a pad with no definition has separate contents on each (DEC-526). |
| OQ-10 | “A pinned window shows in every context” | In every context, on the output where it was pinned (DEC-521). |
| OQ-1 | open | Stays open. Note: hold shows two contexts at once, one on each output; views that join contexts are not built. |
| § New window; §4 “Exactly one context is current at any time while the WM runs.”; goal “span all outputs” | | No change. |

### Requirements of PRD-001

| id | now | must say |
|---|---|---|
| **+** REQ-006 | “Exactly one context is current; it spans all outputs.” and criterion 1 “shows only its windows on every output” | On every output that is not held. |
| REQ-008 | | Text right, no change. Now met: status can move from `in-progress` on the evidence of VT-1. |
| **+** REQ-014 | criterion 2 “If there is no candidate, keep focus where it is.” | If there is none, focus goes to the next output on that side, when there is one (DEC-520). |
| **+** REQ-014 | criterion 8 “It leaves the tree unchanged when none remains, when the side runs along the axis of the root's rule, and when that rule is allowed only at the root (a scrolling strip).” | In those cases a *move* takes the item to the next output on that side, when there is one; a join does not. A float never crosses by direction. |
| **+** REQ-017 | “The scratchpad's windows are shown in whichever context is current.” | On the output that shows it, whichever context that output shows. |
| REQ-018 | “Removing an output moves its windows to remaining outputs in the same context.” | To one connected output, the one used last, and they return with it. With none left nothing moves, and none is lost. |
| REQ-018 | “Adding an output gives it an (initially empty) window list in each context.” | Unless it is remembered, or takes over (as § Outputs above). Now met: status from `pending` on VT-2. |
| **+** REQ-039 | criteria on contexts and layout | Add: what each display showed, which were held, each display's pad, and what an unplug had moved (DEC-530). |
| REQ-007, REQ-010, REQ-025, REQ-069 | | No change. A drop onto another output is still refused (REQ-069; IMP-276). REQ-007's “from the current context only” means from all its cells. |

### + PRD-002 (glossary)

| term | now | must say |
|---|---|---|
| `embed` | “A leaf that names another context” | another context and a display: one cell. |
| `current context` | “The one context of the sequence whose cells are shown.” | The context the focused output shows. |
| `context` | “It spans all outputs.” | Right. Add that it has a cell for each display. |
| `pinned context` | “in every context (DEC-252)” | Add: on the display where the window was pinned. |
| `tier` | “The display is the tiers, bottom to top: the current context's tiles” | Each connected output has such a stack, of the context it shows. |
| `host, home` | “the context whose tree holds it, and the context it shows” | The two *cells*. |
| `cell` | “One context on one output (ADR-005).” | Right; the output may be away. |
| new terms | | `monitor` (against `output`), `shared context`, `held` / `following`, `focused monitor`, `used last`, `displacement`, `guest`. `host` now has a second sense, a monitor's: say so. |

PRD-003: no change.

### SPEC-001, the WM process

| where | now | must say |
|---|---|---|
| § The mailbox | “Some facade readers, including `wm-windows` and `wm-area`, have no thread guard.” | Drop `wm-area`: it is gone, and nothing on the facade replaces it. |
| § Manage sequence, step 0 | “Settle the restore” | Then a new step: settle the displays (`settle-monitors`), before the drain. Match new outputs to monitors, take windows back, move windows off displays that went, forget empty ones, put the keyboard on the focused display. `release-restore` does it too. It is one unit: a failure is rolled back and tried once more, in one further sequence. |
| same | (nothing) | River announces an output before it says which display it is. Until `wl_output` has sent name and description, and the output has a size, it is not laid out, and its windows are told no size. |
| step 2 | “Insert the other new windows into the current context's tree” | Into the current context's cell on its *landing* display: the focused one, unless that would not show it. |
| step 4 | “build and store a plan for each shown cell” | Right; the shown cells are now those of every connected display, each with its own area. |
| § The cell and its plans | “Each context has one cell (one output until IMP-004; DEC-093), and `presented-cell` reads the current context's.” | One cell for each monitor, always. `presented-cell` takes a monitor, by default the focused one. |
| same | “supplies the first sized output's area” | The area of the cell's own display. |
| same | “ADR-005 defines the future one-cell-per-context-and-output model (IMP-003, IMP-004).” | Delete. |
| § Shown cells and tiers | “More than one cell can be on display: the current context's, the pinned context's and the shown pad's.” | Each connected display has such a stack. They are joined with the display used last on top, which decides who owns a window that two of them hold (DEC-522). |
| § Render sequence | “a tier shows a fullscreen window;” | A tier of the same display does. |
| same | (nothing) | Add the cut (DEC-527): while river has a second output, windows and shadows are cut at their display's edge by river (`set_clip_box`), other chrome by orrery, and a window wholly outside is hidden. The plan is not changed, so focus still reaches it. With one output nothing is cut or sent. Needs `river_window_manager_v1` version 3. |
| § What the user is told | “each switch of the current context shows the context's name, or its position when it has none” | Also when the focus goes to a display held on another context; and "NAME held" or "NAME released" when a hold begins or ends, by a key or by a jump (ruling 11). Same setting, off by default. |
| § Control, queries | (nothing) | New query `outputs`: an item for each connected display by position, with `name`, `description`, `x`, `y`, `width`, `height`, `context`, `held`, `focused`, `pad`. |
| same | “an `output` item (the laid-out output's rect, no id)”; “It serves nothing without a laid-out output” | `plan` and `tree` take an output after the context, the focused one by default, and answer for that one cell. `plan` gives the rect of that display; nothing when none is connected; a name that is not connected is refused. |
| same | `windows` and `orphans` fields | Add `output`, the connector of the display that shows it, or null. `contexts`, `minimised`, `fullscreen` and `maximised` list a context when any of its cells answers yes. |
| same | “`recency` is the 1-based rank by use, 1 for the current context” | Right. On a held display the second is the shared context. Add: `windows` and `embeds` join all the context's cells; `tiers` and a pad's `shown` are about the focused display. |
| § Control, `tree` | fields and text | With several displays connected, the first line and an embed's line name the display. |
| § Event stream | (nothing) | `outputs`, the whole list again whenever any of it differs, right after `context_opened`. `snapshot` has `outputs`. `layout_changed`, `window_minimised`, `window_restored`, `window_zoomed` have `output` and are sent for each cell. |
| same | “`window_changed` reports a window whose app id, attributes, classifications or classification sources differ.” | Or that went from one display to another; not one that only comes into or goes out of sight. |
| § Verification | table of tests | Add `t/monitor*.lisp`, `t/output-identity.lisp`, `t/displacement*.lisp`, `t/display-properties.lisp`, `t/outputs*.lisp`. |
| REQ-027 to REQ-033 | | No change. |

### + SPEC-002, the arrangement engine

| where | now | must say |
|---|---|---|
| § Embeds | “An embed is a leaf that holds a context's id and nothing else (DEC-481).” | The ids of a context and of a monitor. |
| same | “the tree of the named context, the embed's *home*, stands in the embed's place” | The tree of that context's cell on that monitor. |
| same | “which keeps the context's id for chrome” | And the monitor's. |
| § Titles | “with the name of its home” | With `· CONNECTOR` after it when several displays are connected. |
| § Moves by direction | “then the tree is returned unchanged” | Right for the tree edit. Add that the command may then cross to the next display (SPEC-003). |

### SPEC-003, contexts and display

Needs new sections, for which no text exists: **monitors** (what is kept, matching a display to one, what forgets one); **a display goes and
comes back** (host, displacement, guests, when it waits); **hold**; **where a window lands**; **going to the next display** (commands and direction).

| where | now | must say |
|---|---|---|
| intro; diagram | “the current context's cell, with the pinned context's cell above it”; “each context ──▶ one cell” | Each connected display shows such a stack. Each context has a cell for each monitor. |
| § The sequence | “Its first element is the current context and its second the previous one (DEC-091).” | The first is the shared context. The current one differs from it while the focused display is held. |
| same | “A blank context that is neither last nor current is removed.” | Neither last, shared, nor held by any display. So too “Retained as a blank; collected once neither” and “Removed” in the table below it. |
| same | “Every context operation ends by calling it, except `enter-context`, which only its callers use” | `enter-context` tidies too. |
| same | “Only `enter-context` makes a context current.” | It makes a context the *shared* one and moves the focus to a display that shows it. Focusing a held display changes which context is current, and does not reorder the sequence. |
| same | (nothing) | A switch is refused when every connected display is held. Closing a held context releases the hold. |
| § Outside the sequence | “`orphans`, `context-cells` and `check-context-member`” | `context-cells` is now `wm-cells`. An overlay has a cell for each monitor too, and holds a window in one of them at most. |
| § Attach, detach and move | “**Attach** (`attach-to-context`)”, `place-in-context`, `move-window-to-context`, `move-float-to-context`, `move-items-to-context` | The last four are `place-in-cell`, `move-window-to-cell`, `move-float-to-cell`, `move-items-to-cell`, and name two cells. `attach-to-context` stays, over `attach-to-cell`. |
| same | “`:unchanged` when source and destination are the same context.” | The same *cell*. |
| same | “removes an occurrence, drops every seat's occurrences in that cell” | From all the context's cells. |
| same | “It refuses a window that another overlay also holds.” | Only an overlay on the same display (ruling 1). |
| same | (nothing) | A move into a pad that travels, by any command that names it, goes where the pad is (DEC-526, ruling 5). |
| § Embeds | “The context it shows is its **home**.” | A home is a cell. While its display is away, the embed shows the whole cell of the same context on the host. |
| same | “the host itself, a context the host embeds already” | One whose home *cell* is already shown there: one context can embed two cells of another. `embed-context` takes an output. |
| § Shown cells | “`display-cells` states the stack, bottom to top”; “`shown-cells` is the stack as it stands.” | `display-cells` is one monitor's stack; `shown-cells` joins all of them, the one used last on top. |
| same | “records what the last render drew, as `(cell . layer)` pairs”; “A pointer path refuses to act when the two differ (DEC-246)” | Records also the monitor and the windows each layer owned. Only the pointer's display is compared, by its *open* windows. |
| § Hidden tiers, table | `:pad`, “`wm-pad-shown-p` (§ Pads)” | The focused display's pad, and that monitor's flag. Hidden floats or pins are hidden on every display (DEC-523). |
| § Ownership | “Fullscreen covers every tier, and `drawn-tiers` stops at the first tier whose plan is fullscreen” | Every tier of its own display. |
| same | “A cell above the one with the focus shows no zoom” | On its own display. On one without the keyboard, the cell that would get it is meant. |
| § Which cell | “The current context's cell.” | On the focused display. Add `cell-with-window`, `landing-cell`, `entry-cell`. |
| § The dim | “It is one full-output item, keyed `(:pad-dim)`” | One for each display that shows a pad; the key has the monitor's id. |
| § Focus, keyboard focus | “it answers the focus in the presented cell” | That of the seat's own display. |
| § Focus, focusing a window | “Otherwise it goes to the most recently used context of the sequence that holds it” | It goes to that window's own cell, on its display. When that display is held on another context, `*jump-behind-hold*` decides: release the hold (default), bring the window, or refuse (DEC-532 as amended). |
| § Focus, `raise-or-run` | “told to show pads, does” | Add: it hides the pad the keyboard was in only when the window raised is on the same display (ruling 9). |
| § Focus, commands | “the most recently used suppressed window of the shown cells” | Of the focused display's shown cells (ruling 2). |
| § Focus, departures | “else its pointer returns to the base” | The same display's base. Add: when a display goes, the keyboard goes to the focused one, and a previewed switch there ends. |
| § Focus, **Commands** | “`detach-minimised` detaches every suppressed window of the current context” | Every window minimised in the focused display's cell of the current context. One shown there through an embed leaves the embed's home (RV-329 F-18). |
| responsibilities | “each a context with one cell” | With one cell for each monitor (RV-329 F-18). |
| § Contexts; § Contexts outside the sequence | “its style changes, one cell”; “id, name, cell, floating list” | A cell for each monitor (RV-329 F-18). |
| § Attach, **Attach** | (nothing) | Add: `attach-to-context` leaves alone a window that another cell of the context holds. “A held window in another context is left alone” stays true (RV-329 F-18). |
| § Window claims, Placement | “takes the focus only when that context is current or has the keyboard” | Only when the cell it enters is the focused display's presented one, or has the keyboard (RV-329 F-18). |
| § Focus, departures; the keyboard after a display goes or comes | (nothing) | Add: when the layout of the focused display is empty and a pin or pad of it is in sight, the keyboard takes that (RV-329 F-1). |
| same | (nothing) | `focus-other-layer` and `toggle-pinned-focus` stay within one display. |
| § Pads, slot and flag | “The WM holds `wm-current-pad` (the slot), `wm-pad-shown-p` (the flag) and `wm-pad-summoner`” | Each monitor holds `current-pad`, `pad-shown-p`, `pad-summoner`. |
| § Pads, primitives | “`summon-pad` makes a pad current, shows it, and focuses it by the summon rule.” | On a monitor, by default the focused one; told to travel, it first brings the pad's windows from every other (`bring-pad`). |
| § Pads, definitions | “a `pad-definition` (name, match predicate, float box, spawn function)” | And `:travels`, true by default. |
| same | “`send-to-pad` sends the selection into the pad as one float” | Where the pad is, if it travels, else on the focused display. `show-tier pad` brings one that travels. |
| § Claims | “The window goes to a named context” | To that context's cell on the claim's monitor, or its landing display. |
| same | “**A pad's claim** is keyed by the pad.” | By the pad when it travels, else by the pad and the monitor. |
| same | “(`arrival-context`, IMP-265)” | `arrival-cell`. A dialog opens on its parent's display. |
| § Source boundaries | “Seven files hold this spec's L2 core” | Nine, with `src/wm/monitor.lisp` and `src/wm/displacement.lisp`; the pure halves are in `src/model/`, the commands in `src/commands/outputs.lisp`. |
| § Concerns | “**One output.** Every cell answers one output area (DEC-093).” | Delete. |
| § Open questions | “**Multi-output pads and display (IMP-004, RFC-003 § 2.8).**” | Delete: answered by DEC-522, DEC-526. |
| § Open questions | “PRD-001 still lists them as open.” | Already false before the slice: OQ-4 and OQ-10 are resolved. Delete. |
| REQ-048 | “The display is a stack of cells”; criterion 1 | One stack for each connected display, as `display-cells` of a monitor answers; ownership is over all of them. |
| REQ-049 | “when source and destination are one context” | one cell. |
| REQ-050 | “points at the presented cell” | of the seat's display. Add a display that goes to what runs the rules. |
| REQ-051 | | No change but: on the display it is summoned to. |
| REQ-052 | “in its context”; and its criterion “takes the focus only when that context is current” | Add the cell. The criterion is false: the focus is taken only when the cell entered is the focused display's presented one, or has the keyboard (RV-329 F-18). |
| REQ-053 | “no other blank context exists unless current” | unless shared or held. The last criterion's “kept while current or last” likewise. |
| REQ-074 | “shows the tiled windows of another context (the home)” | of one cell of another context. |

### SPEC-004, the restart state

| where | now | must say |
|---|---|---|
| intro; § What is saved | “and the current pad”; “For the display: which pad is current, whether it is shown” | For each monitor: description, connector, held context, host, and its pad as today. The order of monitors is saved. A monitor's rect, whether it is connected, and its summoner are not. |
| same | “sequence context is the current one” | The first is the shared one. |
| same | “Per cell: the tree” | Each context has a cell for each monitor; a cell also has its guests and displacement. Each context has its last monitor. |
| same | “`(context id . window)` pairs” | Context, monitor and window. |
| § The file | “:format 14”; “:pad PAD)”; the grammar | Format 15. The body is `:monitors :contexts :windows :focus`. Grammar as in SL-058 design § The file: `MONITOR`, `CELL`, `GUEST`, `DISPLACED`; an embed is `(:embed CONTEXT-ID MONITOR-ID)`. |
| § Format | “`+restart-state-format+` is 14.”; “Files of formats 8 to 13 are read as they are”; “No migration exists.” | 15. Formats 8 to 14 are read: `upgraded-body`, a pure function, first rewrites them to one monitor of id `"m"`, which the first display identified takes. Add 15 to the history. An older build starts fresh and overwrites the file. |
| § The checks | “A format other than 8 to 13” | 8 to 15. |
| § Malformed | the list | Add: no monitor; hosts that go round or name none of the file; a context whose cells are not one for each monitor; a window or embed in the live cell of a monitor that has a host; a window twice in a cell, or in two cells of the pins or a pad. Containers in displacements have one id table of their own: a live container's id may recur there, no other may. |
| same | “a window identifier twice in the windows or twice in one context” | twice in one *cell* of a sequence context. |
| § Repaired | “**The current pad.** `restored-pad` keeps the saved value” | For each monitor. Also dropped, without a note: a hold, last monitor, focus entry, embed or guest's debt that names what is not there (`settled-references`, after the decoder). |
| § The restore | the install | The built monitors replace the WM's. The displays are then settled, which covers any that came or went while no orrery ran. |
| § Saving | “Each entry holds the cell's tree and floating list by reference.” | Each of its cells'. A display that moves publishes and does not save. |
| § Open questions | “**Several outputs (IMP-004).** The file holds one cell per context.” | Delete. |
| § Decisions | | Add DEC-530. |
| REQ-054 | “the current context is the first saved sequence context” | The first is the shared one; each display shows what it showed. Positions are as saved *before* the displays are settled. |
| REQ-054, REQ-055 | “The current pad comes back current”; “A :pad id that names no restored pad” | Each monitor's. |
| REQ-056 to REQ-059 | | No change. |

### SPEC-005, the extension surface

| where | now | must say |
|---|---|---|
| § The exports | “`wm-windows` `wm-area` `window-width`” | Drop `wm-area`. |
| same, commands layer | “`*pads*`, `*default-pad-box*`, `*entry-policy*`” | Add `*jump-behind-hold*`, and the query function `outputs`. |
| § Commands | “`toggle-floating-in-context`”; “as `move-window-to-context` does” | `toggle-floating-in-cell`; `move-window-to-cell`. |
| same | “recently used suppressed window of the current context, the shown pins and the shown pad” | on the focused display. |
| § Commands | “`detach-minimised` takes every suppressed window of the current context out of it” | Of the focused display's cell of the current context (RV-329 F-18). |
| § Defaults | table | Add `*jump-behind-hold*`; `define-pad` has `:travels`. |
| § Concerns | “`move-window-to-context`, `toggle-floating-in-context` and `current-seat`” | A record of old reaches: leave, or note the new names. |
| gap to state | | The facade has no name for a monitor. `context-cell` needs one, so a config that calls it reaches inside. |

### + SPEC-006, input

| where | now | must say |
|---|---|---|
| § Focus history | “Only a restore uses it (DEC-296).” | Focusing an empty display uses it too. |
| same | “`(setf seat-focus)` raises an occurrence and records its cell as the active one.” | For the primary seat it also makes that cell's display the focused one (`use-monitor`). A switch of context does so too, without a focus. |
| same | “a live seat with no keyboard focus remembers the window that the presented cell shows” | of its own display. |
| § Switcher | “Focus, the layout and the focus ring all follow it, and nothing is written.” | Right. Add: the candidates are on all displays; a preview on another does not make it the focused one until the commit. |
| § Drags | “It finds nothing when the display is not as the last render drew it”; “when a shown cell has a fullscreen window” | The display under the pointer, in both. |
| § Drags, ending | “if the display is as last drawn, the cell's plan is current” | And the pointer is still on the drag's display: a drop onto another is refused. |
| § Presses on bars | (nothing) | A press first focuses the bar's display. |
| REQ-068 | “over a window of a display that is as the last render drew it” | Right as written. |

### + SPEC-009, the picker

| where | now | must say |
|---|---|---|
| § Previews | “a box composed from the plan (a context's area or a container)” | A context's areas on every display, placed as they lie, each display's windows cut at its edge. |
| client table | “`plan` and `windows` in `preview`” | And `outputs`. |

SPEC-007, SPEC-008, SPEC-011: no change.

### SPEC-010, chrome

| where | now | must say |
|---|---|---|
| § Kinds, `:pad-dim` | “one for the display” | One for each display that shows a pad; named by monitor. |
| § Kinds, `:message` | “one for the display” | One for all displays. So are the selection, split and drop outlines. |
| § Kinds, `:container`, `:bar` and `:frame` of a container | “container id, edge”; “container id (DEC-088)” | And the monitor, since a context and an embed of it can be in view on two displays. |
| § Kinds | “**A container's key is its id**” | and its monitor's. |
| § What gives way, or a new section | (nothing) | An item over its display's edge has a `shown` box (`cut-chrome`); one outside is left out. The buffer, its place and its input region are of that part; the picture is made for the whole. An item is drawn again when `shown` changes. Shadows are cut by river with their window. |
| § Orrery's own message | “the area windows are laid out in” | The focused display's area. It is not cut. |
| § Stacking | “A tier above a fullscreen window draws no chrome (`drawn-tiers`).” | On that display. |
| § Labels | “an embed's home name” | with the connector when several displays are connected. |
| § The dim | “It covers the output with one colour” | Its own display's output. Right otherwise. |
| REQ-084 to REQ-091 | | No change. |

### Decisions, assumption and backlog that EX-3 names

| id | now | must say |
|---|---|---|
| DEC-093 | “The context struct has one cell slot.”; “which output is focused is a property of the context, as in argen and ADR-005, never a global of the WM” | Superseded, by DEC-517, DEC-524 and DEC-525. A context has a cell for each monitor and keeps only its last monitor. Which display is focused is the WM's: the first connected in its order of use. Its consequence “IMP-004 must put the focused output on the context, not on the WM or the seat” was not followed. |
| DEC-288 | “One :screen chrome item, key :pad-dim, covering the output rect” | One for each display that shows a pad, its key with the monitor's id (DEC-526). |
| DEC-317 | “whether the flag moves to the cell is reopened with IMP-004” | Answered by DEC-523: it stays on the context, and covers every display. The decision stands. Its reason “A context holds one cell until IMP-004 (DEC-093)” no longer holds; the first sentence of the rationale carries it. |
| DEC-517, 518, 519, 521, 522, 523, 529, 531, 532 | | No change (518, 519, 532 as amended). |
| DEC-520 | “direction is asked across the plans of every shown cell” | The focused cell is asked first, off-screen columns included, and only then the next display. Only tiles cross. |
| DEC-524 | “otherwise it is a new output and starts empty”; “the description without its connector” | Unless no display is connected, when it takes over the one used last (ruling 7). The description is saved whole, as river gives it; its connector is left out only when two are compared. |
| DEC-525 | its stored mode | Only the held context is stored; no mode. |
| DEC-526 | “sending to a travelling pad goes to where its windows are” | Stands, and holds for `move-to-context` and `move-window` naming the pad too (ruling 5). |
| DEC-527 | | No change. It can add: a second *output* of river's turns the cut on, identified or not. |
| DEC-528 | what a different display does when none is connected | Ruling 7, as at DEC-524. |
| DEC-530 | its stored mode | As DEC-525. |
| ASM-004 | “No output lies past the laid-out output's edges, so a run-h tile the camera moves off-screen is drawn nowhere.” | Ended: invalidated by this slice. There can be a second output, every output is laid out, and what runs past an edge is cut there. |
| IMP-102 | open | Resolved by PHASE-11 (c789f4393) and PHASE-13. **Evidence:** (1) captures of a headless river with two outputs, a strip and a float over the edge: without the cut the second output had 315,000 to 359,000 pixels of the first's windows and chrome, with it none, the first output being the same (notes, PHASE-11); (2) the river test `a-float-over-the-edge-is-cut-there` (`t/outputs-headless.lisp`) counts none on the other display. The item's tension is met: an off-screen column is hidden at drawing and stays visible in the plan, so direction reaches it. Pointer input follows river's clip (DEC-226, QUE-011): inferred, not tested with a pointer. |

### + Other decisions and records with a false sentence

A dated line each, or leave those that only name an old symbol.

| id | what is false now |
|---|---|
| DEC-091 | “The first context is current, the second is previous”: the first is the shared one. |
| DEC-095 | “following an entry sets the context's focused output (DEC-093)”: it sets the focused display, and the context's last. |
| DEC-099, DEC-104, DEC-108 | “neither last nor current”: nor shared, nor held. |
| DEC-151 | “informed-mode records no output”: a fullscreen now records its output. |
| DEC-179 | “several outputs (IMP-004) may revisit it”: done, by DEC-532. |
| DEC-194 | “until a migration is written”: `upgraded-body` is one. |
| DEC-258, DEC-281 | “which one is shown is the display's slot”: each display's; “shown-cells is (presented, pinned, pad)”: that is one display's stack. |
| DEC-287 | The claim's key and cell, as SPEC-003 § Claims above. |
| DEC-290, DEC-291, DEC-295 | “The body gains a required key :pad”: each monitor has it, and the body does not. |
| DEC-296 | The pad is that of the focused monitor. |
| DEC-335 | “removes every suppressed occurrence in the current context”: those of the focused display's cell of it (PHASE-06/EX-9) (RV-329 F-18). |
| DEC-345 | `restore-last` and “minimisation in the current context”: on the focused display only (ruling 2). `detach-minimised` still acts on the current context alone (RV-329 F-18). |
| DEC-365 | “output (the laid-out output's rect)”: the asked display's; the query takes an output. |
| DEC-418 | “Extend readable formats to 8 through 13”: 8 to 15. |
| DEC-481 | “An embed names a whole context and by its id.”: one cell of it. DEC-519 amends it. |
| DEC-018, DEC-008, DEC-081 | Wait on, or are silent about, several outputs: DEC-520 and DEC-525 answer. |
| DEC-032, DEC-131, DEC-133, DEC-184 | Name `wm-area` or `laid-out-output`, now gone. History only. |
| CPT-001 | “With one output, each context has a single cell (DEC-093)” and “its tree is grafted into a surviving cell”: as ADR-005 above. |
| Backlog | IMP-004: resolve (REQ-018 and REQ-008 met). CHR-063 (the trial), IMP-276, IMP-277: stay open. |
| RFC-003 §2.8 | Open question on pads and several outputs: answered by DEC-526. |
| Memory `mem_01a251135fc67601b906f578474542a2` (clip boxes) | Names IMP-102 as open. |

---

## 2. Where the user's rulings override the locked design

| ruling | design section and sentence | what holds |
|---|---|---|
| 1. `toggle-floating` | None. Adds to §6 Pins. | Allowed for a window that is also in a pad or pin on another display; refused when it is on the same one. |
| 2. `restore-last` | None. Adds to §5. | Acts on the focused display only. |
| 3. Two edits of tests | None. | Process only. |
| 4. ISS-092 repaired in this run | None. | Process. A container that moves and leaves an embed behind leaves its id behind too, and gets a new one. |
| 5. A pad that travels | §5 Moves name cells, table: “`move-to-context`, `carry-to-context` \| the context's, on its landing monitor” | `move-to-context` and `move-window` naming a pad that travels go where the pad is. `attach-window` to a pad is refused as before: a pad draws no tiles. Carrying to one by context name is refused too. |
| 6. Marks on return | §3 Taking windows back: “The saved tree and floats go back into its cell, less the leaves that do not return.” | The *place* comes from the saved tree, the marks (minimised, fullscreen, maximised) from the host: the newer act wins. A window that also stays on the host keeps its saved marks. |
| 7. One display replaced by another | §8 Applying it, table: “a new display was plugged in \| an output that matches none \| makes a monitor with empty cells”; §3 Matching: “any output left becomes a new monitor, with empty cells” | With no display connected, it takes over the monitor used last: layout, pads, hold and keyboard. The old display has then no layout to return to. It waits while another output is not identified. |
| 8. Trial deferred | §9 What tests cannot show: “The user tries that on the built session before the slice closes” | After the slice: CHR-063. Deferred by the user; not done, and not accepted. |
| 9. `raise-or-run` with `show` | None. Adds to §6 Pads. | The pad the keyboard is in is hidden only when the window raised is on the pad's own display. |
| 10. Stacked displays and `focus-right` | §5 Direction stands as written. | Not in this slice: IMP-277. |
| 11. `toggle-hold` says so | §7 The state feed: “Orrery's own message with the name of a context, shown when the current one changes” | Also when a hold begins or ends: "NAME held", "NAME released". Adds to §5's `toggle-hold`, which says nothing of a message. |
| 12. Marks lost with a display | §7 The state feed: “So marks are compared cell by cell, between cells that hold the window in both snapshots”; the table's row for `window_changed`, “is also sent when a window goes from one display to another” (PHASE-16/EX-4 and EX-5 follow it) | Still so for the mark events. But a window that loses a mark it had only in the layout of a display that is unplugged gets one `window_changed`, which carries the whole window. |
| Variance on C-278, and DEC-532 as amended | §5 Reaching a window that is not shown: “With `:bring` and every monitor held, there is no landing monitor that would show the context, and the jump is refused as a switch is.” | Refused only when no connected display shows the context or would. When one is held on that context, the window goes there and nothing switches. |
| Every display met is remembered (RV-329 F-2) | §2 rule 3: “A monitor that is not connected and not held, whose cells hold no leaf (no window and no embed) and have no displacement (below), is forgotten with those cells”; “Displays met once do not pile up.” | No monitor is forgotten, so a display that returns has its own layout back in any order. The exceptions listed after rule 3 go with it. “an empty display that had the focus has it again on return” still holds. |
| the same (RV-329 F-2) | §3 One step, step 4: “Then forget the monitors that rule 3 of the model allows.” | Step 4 only drops guest entries and displacements. |
| the same (RV-329 F-2) | §6 An embed names a cell: “When that monitor has been forgotten since, the paste chooses as `embed-context` does without an output. The cell was empty, or the monitor would have been kept.” | It does not happen in a run. Delete. |
| the same (RV-329 F-2) | §6 An embed whose home is displaced: “Its monitor cannot go first, by rule 3 of the model.” | Its monitor cannot go: no monitor is forgotten. |
| the same (RV-329 F-2) | §8 What is checked: “`last-monitor` can do this in a sound file, when its monitor was forgotten.” | Only a file of an older build, or an edited one, names a monitor it lacks. It is still dropped. |
| the same (RV-329 F-2) | §9 Displays that come and go: “- a display met once is forgotten when its windows have been closed and another display has been focused.” | Gone. It is remembered. |
| A layout enters a blank host whole (RV-329 F-3) | §3 Displacing a cell: “For each context, the tiles of the cell enter the host's cell as one container, the **group**, last in its root, so their arrangement is kept inside it.” and “a strip can only be a root, so its columns become a row of shares.” | A host cell with no tiles takes the root that enters, with its rule and params, and keeps its own id: a strip stays a strip. Any other host gets one group, as written. |
| the same (RV-329 F-3) | §9 Displays that come and go: “- a strip's columns are a row of shares while away, and the strip is back after;” | Only where the host had tiles. |
| A host left blank is as new (RV-329 F-3) | §9: “ends with all displays connected: the trees, floats, holds and pads are those it began with.” §3 says nothing of the host's rule. | A cell that had guests and is left with none and no tiles has `*default-rule*` without params, whatever it had before. The property test compares a root's rule and params only where the cell has tiles. |

Three readings the user accepted with the plan, where the design is silent: a pasted window can be in both displays' cells of a context; a
dialog opens on its parent's display; a failed settling is tried once more.

---

## 3. Where the built code differs from, or adds to, the design by a logged decision

| section | design | built | phase |
|---|---|---|---|
| §3 Taking windows back | “or to a monitor that now stands on it (`standing-monitor`, section 6)” | Settling follows `host` alone, and clears it only after the windows are back. Followed literally, two displays that return together lose windows from sight. `standing-monitor` stays for an embed's home and a pad's claim. Ruled by the coordinating agent. | 12 |
| §3 One step, step 3 | waits are given to steps 3 and 5 | The wait also covers an output with no size, and needs one display connected. | 12 |
| §3 Displacing | “`settle-monitors` runs inside `with-departures`” | Only when a display came or went. | 12 |
| §3 | silent | After a failed settling a second pass still drops outputs that river removed; one retry. | 12, 13 |
| §3 From an output | “not identified: not laid out” | Also: a window whose display may be the unidentified one is told no size at all. | 13 |
| §2 Where a window lands; §5 Switching | “the connected monitor used last” | The one used last *of those that qualify*. | 5 |
| §5 The focused monitor | “They do it through one, which calls `use-monitor`, and nothing else writes the order.” | A switch of context (`enter-context`) and closing a context (`remove-context`) call `use-monitor` themselves. Recorded in the notes, not as a decision. | 5 |
| §5 Switching | silent | A switch that changes display gives the keyboard to the context's own window, not to a pin there. | 5 |
| §5 Switching context | “the keyboard is on a pin there, it stays on the pin” | It stays in a shown pad too. With the keyboard in a pinned window or a pad, on a display that is not on hold, it stays there (RV-329 F-19). | 5 |
| §5 Moves | “`detach-window` is about the context”; silent on `detach-minimised` | `detach-minimised` takes out only what is minimised on the focused display (RV-329 F-18). | 6 |
| §3 One step, step 5; Displacing a cell | “Its keyboard then goes to the base of the focused monitor, as when a pad closes (section 5).”; “It never stays on one that is out of sight.” | Also, when a display came or went, the keyboard is on no window and the base shows none, it takes a pin or shown pad in sight. The order of use is not written (RV-329 F-1). | audit |
| §4, table | “each with the same windows” | The same *open* windows: one that closes does not stop a drop. | 4 |
| §4 Cutting | “nil when no other output is connected” | River's outputs are counted, identified or not. The message is not cut. | 11 |
| §4 Keys of chrome | “Each can draw the container, for the windows it owns.” | A display that owns none of its windows, another one having them, does not draw the container. | 8 |
| §5 Moves | “`carry-to-context` is refused before anything moves when the switch it needs would be.” | Kept; a carry to a cell already on display needs no switch, and works with every display held. | 6 |
| §5 Direction | “the connected monitor next to one on a given side” | Only displays wholly past the edge on that side count; of two equally near, the one used last. | 14 |
| §5 Direction, move | “the selection goes there” | Only what the focused cell itself tiles. A window inside a floating container, and a whole embed, do not cross. | 14 |
| §5 Direction, focus | “the windows the next monitor shows” | Less those a fullscreen or maximised window covers. | 14 |
| §5 Commands | silent | Naming the display the keyboard is on does nothing. The sides are `left`, `right`, `up`, `down`. | 14 |
| §6 Pads, table | a jump “summons it here” | Only a pad out of sight. A window in sight is focused where it is. | 7 |
| §6 Pads | silent | `show-tier pad` and its toggle bring a pad that travels. | 7 |
| §6 Pads | “`summon-pad` takes `:travel`” | A positional argument. | 7 |
| §7 The state feed | “`outputs` comes before `context_switched`” | Right after `context_opened`, so no event names a display the client has not heard of. | 16 |
| §7 Queries | “by default the focused monitor” | `next` and sides are reckoned from it too. With nothing connected a window's `output` stays the last display's. | 16 |
| §7 Queries | silent | A preview shows all displays as they lie. | 16 |
| §8 What is checked | “**Dropped**” as part of checking | After the decoder, each where the reference is used: the restore drops what names nothing built, and a guest goes when the displays settle. Only a pad leaves a note (RV-329 F-12). | 18, audit |
| §8 What is checked | “So it has a table of ids of its own” | One table for *all* displacements of a file. | 18 |
| §8 Formats 8 to 14 | silent on the last monitor | Every context of an old file gets `"m"`. | 18 |
| §9 On river | “two displays are laid out from the start | both identities arrive, and a client on each is given its size” | The test is gone, as the start of two others that show both (RV-329 F-17). | audit |
| PHASE-12/EX-12 (plan) | guards for a container id live elsewhere and for an overlay window owed to two | Cut: the WM writes neither state, and the reader refuses such a file or only a hand can write it. The criterion is superseded (RV-329 F-13). | audit |

---

## 4. Open or left

**For a spec's limits** (the spec in brackets):

- [SPEC-003] A window on displays A and B with different marks, both away on C: when B returns alone its copy takes the marks it has on C, which
  are those of the first to leave.
- [SPEC-003] A client's own request made while away changes the marks in cells, not in a saved tree.
- [SPEC-003] A window sent away and back within one manage sequence still goes home.
- [SPEC-003] Between a display's announcement and its identity (milliseconds): a jump to a window behind that display's hold
  ends the hold at once, or with `:bring` moves the window for good; `focus-window` on a window of a display that just went does nothing.
- [SPEC-003] An unknown display identified while none is connected takes the layout, also when the remembered one is announced a moment later.
- [SPEC-003] Two displays with one description that both change sockets may swap layouts (DEC-524). A new description for a connected display is ignored.
- [SPEC-003] Changing a pad's `:travels` while it waits for its window (10 s) starts a second instance.
- [SPEC-003] `:bring` with no display connected can be refused as "All outputs held" when that is not so.
- [SPEC-003] A move by direction out of a master-stack's stack cannot go down; one that wraps the root needs a second press to cross. `carry-to-output` does it in one.
- [SPEC-003] A float sent to a held display whose context hides its floats is not revealed.
- [SPEC-001] Two holds that change in one sequence give one message.
- [SPEC-001] Popups are not cut at the edge; a shadow that would reach in from a window wholly outside is not drawn.
- [SPEC-004] A restart drops from a displacement windows that closed and embeds whose context went. The camera is still not saved.
- [SPEC-005] Nothing on screen shows that a display is held, unless `*show-context-name*` is set or a bar reads `outputs`. The user's `commands.lisp` calls `context-cell` with one argument and must change at promotion (EX-4).

**Filed:** IMP-276 (drag across displays; floats over the edge), IMP-277 (stacked displays), CHR-063 (the trial), ISS-093 (outline of an item outside the area),
ISS-095 (a float moved by key with no display), ISS-096 (a deeply nested restart file), ISS-097 (fold of negative height), ISS-098 (`restore-last` and a container with nothing else to show), ISS-099 (the only
display gone during a drag), ISS-100 (a second seat's `move-to-output` takes its keyboard along).

**Never tried:** real cables, docks, sleep and wake (CHR-063).
