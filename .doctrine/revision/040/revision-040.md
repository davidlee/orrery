# REV REV-040 — reconcile SL-035

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-035 made each tier above the tiles one that can be hidden and shown: the current
context's floats, the pins and the pad. The choice is saved across a restart, and `pin` and
`unpin` moved from the user's config into `src`. The specs and requirements still describe
the pad as the only tier that can be hidden. This revision brings them up to what the code
does (`5365b3bf`). It changes no rule about how orrery is built, and no requirement's status.

Not here: SPEC-005's list of exports, which that spec lets a change update without a
revision, and the notes on DEC-246, DEC-284 and QUE-009.

## Reconcile narrative

Everything is from RV-222 F-1 but for one clause, and the last three items go beyond its brief.

- SPEC-001: the `tiers` query.
- SPEC-003: the flag, the filter and the primitives, in a new section, Hidden tiers; the
  pinned cell that stays in the stack; the drawn fact; the departure rules on every
  visibility write; focusing a window in a hidden tier; commands that move, then show;
  `pin` and `unpin`, which closes an open question; the anchor of `tiers.lisp`.
- SPEC-004: format 6.
- SPEC-005: the tiers as a second case of DEC-243; the config's `pin` and `unpin` are gone.
- SPEC-006: what a drag needs, and when it ends.
- REQ-048, REQ-050, REQ-054, REQ-055, REQ-068: the same rules.
- REQ-068 criterion 3, the camera: a camera change ends a swap alone. That is ISS-045's
  change, older than this slice, which SPEC-006 already states.
- [not in the audit brief] REQ-050 criterion 1 and SPEC-003 § Departures name a tier shown
  or hidden among what can take a window from the keyboard.
- [not in the audit brief] SPEC-003 § Membership called a hidden pad's window the one
  reachable window that is not drawn. Any hidden tier's is one.
- [not in the audit brief] SPEC-004 § Concerns and SPEC-006 § The window switcher name the
  departure rules without "pad".

## Before and after

### SPEC-001

**Control interface, Queries** (F-1)

Before:

````text
- **Queries.** `contexts` (`id`, `position`, `name`, `current`, `windows`),
````

After:

````text
- **Queries.** `tiers` (`tier`, `shown`), an item for each of `floats`,
  `pinned` and `pad`, bottom to top (SPEC-003 § Hidden tiers), whose line is
  those two fields and carries no `@id`,
  `contexts` (`id`, `position`, `name`, `current`, `windows`),
````

### SPEC-003

**Responsibilities (`spec-003.toml`)** (F-1)

Before:

````text
  "Provide pads: named overlay contexts, the pad slot and flag, their primitives, define-pad and the four pad commands.",
````

After:

````text
  "Show and hide each tier above the tiles: the flag a context holds for its floats, the primitives and commands over the three tier names, and pin and unpin.",
  "Provide pads: named overlay contexts, the pad slot and flag, their primitives, define-pad and the four pad commands.",
````

**Anchors (`spec-003.toml`), the comment** (F-1)

Before:

````text
# that component's spec, hence src/commands/pads.lisp (user, 2026-12-15).
````

After:

````text
# that component's spec, hence src/commands/pads.lisp (user, 2026-12-15) and
# src/commands/tiers.lisp.
````

**Anchors (`spec-003.toml`), a new one** (F-1)

Before:

````text
[[source]]
language = "lisp"
identifier = "src/commands/pads.lisp"
module = "orrery.commands"
````

After:

````text
[[source]]
language = "lisp"
identifier = "src/commands/pads.lisp"
module = "orrery.commands"

[[source]]
language = "lisp"
identifier = "src/commands/tiers.lisp"
module = "orrery.commands"
````

**Contexts, what a context holds** (F-1)

Before:

````text
minter, an optional name, a new-window policy, a `visited-p` flag, one
cell, and a **role**: `:sequence`, `:pinned` or `:pad` (DEC-258). A sequence context also has an ordinal, set at creation and exchanged
````

After:

````text
minter, an optional name, a new-window policy, a `visited-p` flag, a
`floats-shown-p` flag (§ Hidden tiers), one
cell, and a **role**: `:sequence`, `:pinned` or `:pad` (DEC-258). A sequence context also has an ordinal, set at creation and exchanged
````

**Contexts outside the sequence, the layers** (F-1)

Before:

````text
An overlay draws floats only (DEC-257). `context-layers` is the single
place that says which layers a context draws: `(:tiled :floating)` for a
sequence context, `(:floating)` for an overlay. No operation places a tile in an
````

After:

````text
An overlay draws floats only (DEC-257). `context-layers` is the single
place that says which layers a context has, by its role: `(:tiled :floating)`
for a sequence context, `(:floating)` for an overlay. `context-shown-layers`
says which of them it draws now (§ Hidden tiers). Hiding a context's floats
does not change where a tile may be placed. No operation places a tile in an
````

**Membership, the reachable windows that are not drawn** (F-1)

Before:

````text
- A window that is in a hidden pad and nowhere else is the one reachable
  window that is not drawn. It is not an orphan: showing the pad reaches
  it (DEC-252, PRD-001 reachability invariant).
````

After:

````text
- A window that a hidden tier holds and no shown one does is not drawn, and
  it is not an orphan: showing the tier reaches it (DEC-252, PRD-001
  reachability invariant).
````

**Attach, detach and move, two new paragraphs after the last** (F-1)

Before:

````text
current context as a focused tile (DEC-268, DEC-278). It refuses a window
that another overlay also holds.
````

After:

````text
current context as a focused tile (DEC-268, DEC-278). It refuses a window
that another overlay also holds.

`send-to-overlay` sends a window into the pinned context or a pad. It
floats the window first when it tiles in the context that shows it, and it
checks everything before it changes anything. `pin-window` and
`send-to-pad` share it.

**Moving and showing are separate** (DEC-319). No mover writes visibility.
A command that brings a window into view moves it first, then shows its
tier. The first call is exported, so a key can be bound to the move alone.

| Command | Moves by | Then shows |
|---|---|---|
| `pin` | `pin-window` | the pins, after any outcome but a refusal |
| `unpin` | `move-window`, from the pinned context to the current one | what `move-window` shows |
| `move-window` | `transfer-window` | the current context's floats, when it is the destination and floats the window (`reveal-float`) |
| `toggle-floating` | `toggle-selection-floating` | the current context's floats, when a selected window is now one; nothing when the keyboard was in an overlay |
````

**Shown cells, the pinned cell and the drawn fact** (F-1)

Before:

````text
hidden by the render rule (DEC-094), and its stored plan is stale until
it is shown again.

Every shown cell is replanned on every pass, even an empty one
(SPEC-001 § The cell and its plans). `wm-rendered-cells` records what the
last render drew. A pointer path refuses to act when it differs from
`shown-cells` (DEC-246).
````

After:

````text
hidden by the render rule (DEC-094), and its stored plan is stale until
it is shown again. The pinned cell stays in the stack while the pins are
hidden, and gives no tier (DEC-315). Were it left out, `owned-windows`
would reckon it in the presented position, as the owner of its windows.

Every shown cell is replanned on every pass, even an empty one or one that
gives no tier (SPEC-001 § The cell and its plans). `wm-rendered-layers`
records what the last render drew, as `(cell . layer)` pairs, bottom to
top. `shown-layers` answers the same list for the display as it is now. A
pointer path refuses to act when the two differ (DEC-246), so a tier shown
or hidden since the last render stops it.
````

**Tiers, where they come from** (F-1)

Before:

````text
`cell-tiers` derives a cell's tiers from `context-layers`, so the display
is, bottom to top:
````

After:

````text
`cell-tiers` derives a cell's tiers from `cell-layers`, which answers the
context's `context-shown-layers`, so the display is, with nothing hidden,
bottom to top:
````

**a new section, Hidden tiers, before Ownership** (F-1)

Before:

````text
(`wm-tiers`) and never stored.

### Ownership
````

After:

````text
(`wm-tiers`) and never stored.

### Hidden tiers

Each tier above the tiles can be hidden and shown again without emptying
it. Commands and the primitives know it by a **tier name**. The tiles have
none, as they cannot be hidden.

| Tier name | Whose floats | Where the flag lives |
|---|---|---|
| `:floats` | the current context's | `floats-shown-p` of each context, so a context keeps its own choice (DEC-317) |
| `:pinned` | the pinned context's | the same slot, of the pinned context |
| `:pad` | the current pad's | `wm-pad-shown-p` (§ Pads) |

A new context shows its floats. A pad's own `floats-shown-p` is always
true, so it cannot disagree with the pad's flag.

A hidden tier is absent from the display, not marked in a plan (DEC-315).
`context-shown-layers` leaves out `:floating`, and no other function
reads the flag to decide what is drawn. Ownership, drawing, chrome,
hit-testing and focus all read the tiers, so they agree:

- The tier's windows are not owned by its cell. One that a lower tier also
  holds goes back to that tier.
- The render rule hides a window that no tier places (DEC-094).
- The trees, the floating lists and the membership do not change, and the
  cell's stored plan keeps the windows (REQ-038).

The primitives are a query and a setter (DEC-243):

- `(tier-shown-p NAME)` answers for one tier name. For `:pad` it is
  `pad-shown-p`.
- `(setf tier-shown-p)` writes the flag, makes no focus request, and runs
  the departure rules whether or not the value changed. For `:pad` it is
  the setter of `pad-shown-p`.
- `reveal-float` shows the current context's floats when that context
  floats a given window, and writes nothing when they are shown.

They take a tier's name and not a `tier` value, which is one layer of one
cell. Any other name is an error.

The flag is saved across a restart (SPEC-004). `src/commands/tiers.lisp`
holds the commands, all unbound:

- `show-tier`, `hide-tier` and `toggle-show-tier` take a tier name and
  answer whether the tier is then shown. `hide-tier` of a hidden tier does
  nothing.
- `toggle-show-floats`, `toggle-show-pinned` and `toggle-show-pad-tier`
  each name one tier. They stand in until a key can bind a command with
  its arguments (DEC-320, IMP-019).
- `pin` and `unpin` (§ Attach, detach and move; DEC-318).

### Ownership
````

**Focusing a window** (F-1)

Before:

````text
  read the drawn occurrence. `focus-window` focuses a window in place when
  a shown cell holds it. Otherwise it switches to the most recently used
  context that holds it (DEC-179, DEC-265). It refuses an orphan, and a
  window held only by a hidden pad. It never summons a pad.
````

After:

````text
  read the drawn occurrence. `focus-window` focuses a window in place when
  a shown tier holds it. Otherwise it goes to the most recently used
  context of the sequence that holds it, the current one first, and shows that
  context's floats when the window is one (DEC-179, DEC-265, DEC-322). With
  no such context, it shows the hidden pins when they float the window, and
  focuses it there. It refuses an orphan, and a window held only by a
  hidden pad. It never summons a pad.
````

**Departures** (F-1)

Before:

````text
  (close, move, pin, unpin, or a pad hidden or replaced), the seat falls
  back by what is drawn (DEC-263; REQ-050):
````

After:

````text
  (close, move, pin, unpin, a tier hidden, a pad replaced, or a tier shown
  that takes the window), the seat falls
  back by what is drawn (DEC-263; REQ-050):
````

**Pad departures, now the departure rules** (F-1)

Before:

````text
- **Pad departures.** Every completed pad operation (summon, hide,
  replace, send, claimed arrival) runs two rules for every live seat
  against the resulting stack (DEC-284). The macro `with-pad-departures`
  wraps the state change of each setter, and `pad-arrival`.
````

After:

````text
- **The departure rules.** Every visibility write, whether it shows or
  hides a tier, and every other completed pad operation (summon, replace,
  send, claimed arrival) runs two rules for every live seat
  against the resulting stack (DEC-284). The macro `with-departures`
  wraps the state change of each setter, and `pad-arrival`. It is
  `capture-departures` before the change and `settle-departures` after.
````

**The pointer rule** (F-1)

Before:

````text
  - **Pointer rule.** Reset the seat's active-cell pointer when its cell
    left the shown cells, or when it is an overlay that owns no live
    window in the seat's committed history. This reads membership, not
    plans.
````

After:

````text
  - **Pointer rule** (`departed-cell-p`). Reset the seat's active-cell
    pointer when its cell left the shown cells, or when it is an overlay
    that owns no live window in the seat's committed history, as the pinned
    cell does while the pins are hidden. This reads membership, not plans.
````

**History across a hide** (F-1)

Before:

````text
  History is kept in both cases.
````

After:

````text
  History is kept in both cases. So the current context's floats, shown
  again, have the keyboard back when one of them is still first in the
  seat's history there.
````

**The pad primitives** (F-1)

Before:

````text
The setters run the pad departure rules. The queries change nothing.
````

After:

````text
The setters run the departure rules. The queries change nothing.
````

**The pad commands, `hide-pad`** (F-1)

Before:

````text
  - `hide-pad` takes no argument and hides the shown pad. It closes
    nothing.
````

After:

````text
  - `hide-pad` takes no argument and hides the shown pad, as
    `(hide-tier :pad)`. It closes nothing.
````

**A move with a pad at either end** (F-1)

Before:

````text
runs the pad departure rules itself, after a `:moved` or `:detached`
````

After:

````text
runs the departure rules itself, after a `:moved` or `:detached`
````

**Source boundaries, the context file** (F-1)

Before:

````text
The context entity, membership, the display's L2 readers, the pad
primitives and the pad departure rules live in `src/wm/context.lisp`
````

After:

````text
The context entity, membership, the display's L2 readers, the tier and pad
primitives and the departure rules live in `src/wm/context.lisp`
````

**Source boundaries, the command files** (F-1)

Before:

````text
and commands are in `src/commands/pads.lisp` (L5).
````

After:

````text
and commands are in `src/commands/pads.lisp` (L5). The tier commands,
`send-to-overlay`, `pin` and `unpin` are in `src/commands/tiers.lisp` (L5).
````

**The evidence table** (F-1)

Before:

````text
| Active cell, keyboard focus and the covered-window filter | `t/seat.lisp`, `t/tiers.lisp`, `t/pads.lisp` |
````

After:

````text
| Hidden tiers: the flag, the filter, the keyboard, the commands, `pin` and `unpin` | `t/tier-visibility.lisp`; `t/restart-headless.lisp` against river |
| Active cell, keyboard focus and the covered-window filter | `t/seat.lisp`, `t/tiers.lisp`, `t/pads.lisp` |
````

**Decisions, membership and moves** (F-1)

Before:

````text
  DEC-268, DEC-269.
- The display: DEC-094, DEC-244 to DEC-246, DEC-252, DEC-254, DEC-256 to
  DEC-260, DEC-267, DEC-270 to DEC-273, DEC-281.
````

After:

````text
  DEC-268, DEC-269, DEC-318, DEC-319.
- The display: DEC-094, DEC-244 to DEC-246, DEC-252, DEC-254, DEC-256 to
  DEC-260, DEC-267, DEC-270 to DEC-273, DEC-281.
- Hidden tiers: DEC-315, DEC-317, DEC-320, DEC-322.
````

**Concerns, the departure rule** (F-1)

Before:

````text
- **The departure rule spans three files.** `pad-departed-cell-p` reads
````

After:

````text
- **The departure rule spans three files.** `departed-cell-p` reads
````

**Concerns, the departure rule (second name)** (F-1)

Before:

````text
  `shown-cells` (`context.lisp`). `settle-pad-departures` ends gestures
````

After:

````text
  `shown-cells` (`context.lisp`). `settle-departures` ends gestures
````

**Open questions, the pin commands: removed** (F-1)

Before:

````text
- **Pin commands (IMP-155).** `pin` and `unpin` live in the user's config.
  When they are promoted, their command file is anchored here, as
  `pads.lisp` is.
- **Scratchpad scope
````

After:

````text
- **Scratchpad scope
````

### SPEC-004

**What is saved, per context** (F-1)

Before:

````text
Per context: its id, role, ordinal, name, new-window policy, whether it has
been visited, and its place in the most-recently-used order. The first
````

After:

````text
Per context: its id, role, ordinal, name, new-window policy, whether it has
been visited, whether its floats are shown (SPEC-003 § Hidden tiers), and
its place in the most-recently-used order. The first
````

**The file, the header example** (F-1)

Before:

````text
(:orrery-restart-state :format 5 :session (DEVICE INODE CTIME-S CTIME-NS))
````

After:

````text
(:orrery-restart-state :format 6 :session (DEVICE INODE CTIME-S CTIME-NS))
````

**The file, the context form** (F-1)

Before:

````text
CONTEXT   (:id :role :ordinal :name :policy :visited :tree :floating)
````

After:

````text
CONTEXT   (:id :role :ordinal :name :policy :visited :floats-shown :tree :floating)
````

**Format** (F-1)

Before:

````text
**Format.** `+restart-state-format+` is 5. Every change to a saved shape
````

After:

````text
**Format.** `+restart-state-format+` is 6. Every change to a saved shape
````

**Format, the history** (F-1)

Before:

````text
every tree child gained its width (DEC-306). A width above 2 is valid, since
only its display is capped (SPEC-002). A floating entry has no width. The
````

After:

````text
every tree child gained its width (DEC-306); 6 when a context gained
`:floats-shown` (SL-035, DEC-317). A width above 2 is valid, since
only its display is capped (SPEC-002). A floating entry has no width. The
````

**Malformed files** (F-1)

Before:

````text
is neither `nil` nor exactly a minted id and two booleans (DEC-291). The
````

After:

````text
is neither `nil` nor exactly a minted id and two booleans (DEC-291); a
`:floats-shown` that is not a boolean, or is false for a `:pad` context, whose
flag is always true (SPEC-003). The
````

**Repaired, roles** (F-1)

Before:

````text
  joins the end of the sequence with a fresh ordinal past the largest. The
  build then makes a blank visited sequence context when none is left, and
  an empty pin when there is none.
````

After:

````text
  joins the end of the sequence with a fresh ordinal past the largest. Its
  floats are shown whatever the file says: it was hidden as an overlay, not
  as a context. The
  build then makes a blank visited sequence context when none is left, and
  an empty pin, its floats shown, when there is none.
````

**Decisions, codec and format** (F-1)

Before:

````text
  width of a tree child), DEC-085 and DEC-090
````

After:

````text
  width of a tree child), DEC-317 (format 6, the flag of a context's floats),
  DEC-085 and DEC-090
````

**Concerns, the restore writes past the departure rules** (F-1)

Before:

````text
  slot, flag and summoner without the pad departure rules, and drops every
````

After:

````text
  slot, flag and summoner without the departure rules, and drops every
````

### SPEC-005

**Commands, a toggle is sugar** (F-1)

Before:

````text
value. DEC-282 is the pad case: setters and `pad-shown-p`, with
`toggle-show-pad` as exported sugar. `toggle-floating`,
````

After:

````text
value. DEC-282 is the pad case: setters and `pad-shown-p`, with
`toggle-show-pad` as exported sugar. The tiers are a second case:
`tier-shown-p` and its setter, with `toggle-show-tier` as sugar (SPEC-003
§ Hidden tiers). `toggle-floating`,
````

**Concerns, reaches** (F-1)

Before:

````text
  be seen. The pin and unpin commands there call `move-to-context`,
  `toggle-floating-in-context` and `current-seat`, which no facade name
  covers. CHR-030 moves config into its own package and makes each reach
  visible; IMP-129 and IMP-155 are where the known ones are pushed down.
````

After:

````text
  be seen. The `pin` and `unpin` it had were such reaches: they called
  `move-to-context`, `toggle-floating-in-context` and `current-seat`, which no
  facade name covers. SL-035 moved both commands into `src` (IMP-155). CHR-030
  moves config into its own package and makes each reach that is left
  visible; IMP-129 is where the known ones are pushed down.
````

### SPEC-006

**The window switcher, the pointer to SPEC-003** (F-1)

Before:

````text
SPEC-003 § Focus across tiers states when a pad operation discards a switch.
````

After:

````text
SPEC-003 § Focus across tiers states when showing or hiding a tier, or a pad
operation, discards a switch.
````

**Pointer drags, Liveness** (F-1)

Before:

````text
**Liveness.** A drag may act only while its premise holds. Every kind needs
its cell shown, its window open and the session unlocked. Beyond that:
````

After:

````text
**Liveness.** A drag may act only while its premise holds. Every kind needs
its cell shown, that cell to own the window (SPEC-003 § Ownership), the window
open and the session unlocked. So hiding the window's tier ends its drag, and
so does showing a higher tier that holds the window (DEC-321). Beyond that:
````

**Pointer drags, Liveness of a resize or a swap** (F-1)

Before:

````text
- A resize or a swap needs the tree the drag last wrote, and the floats,
  area, focus history and style its plan was made with.
- A swap also needs the camera its plan was made with, and the cell's stored
  plan to show the same tiles. A resize ignores the camera: widening a strip's
````

After:

````text
- A resize or a swap needs the tree the drag last wrote, and the floats,
  area and style its plan was made with. It also needs the focus history to
  name that tree's tiles in the same order. Floats in the history do not
  count, so hiding the floats leaves a tile's drag running.
- A swap also needs the camera its plan was made with, and the cell's stored
  plan to show the same tiles, whatever floats it has. A resize ignores the
  camera: widening a strip's
````

**Pointer drags, Ending** (F-1)

Before:

````text
another open tile that no higher tier covers. `settle-drags` runs right
after `arrange` and ends any drag whose premise broke in that sequence.
````

After:

````text
another open tile that no higher tier covers. The tile is read in the cell's
stored plan, the one last drawn, and not in the grab's: where the rings of two
tiles overlap the focused one wins, and the focus may have moved since.
`settle-drags` runs right
after `arrange` and ends any drag whose premise broke in that sequence. It
also ends a resize or a swap while a fullscreen or maximised float is drawn
over the tiles, where no drag could start (QUE-009).
````

**Decisions, drags** (F-1)

Before:

````text
  DEC-133, DEC-134, DEC-323.
````

After:

````text
  DEC-133, DEC-134, DEC-321, DEC-323.
````

### REQ-048

**Description** (F-1)

Before:

````text
Each cell gives one tier per layer it draws. The topmost tier that holds a window owns it, by membership and not by plan, and the window is drawn only there (DEC-267, DEC-270, DEC-281)."
````

After:

````text
Each cell gives one tier per layer it draws now: a context whose floats are hidden gives no floats tier. The topmost tier that holds a window owns it, by membership and not by plan, and the window is drawn only there (DEC-267, DEC-270, DEC-281, DEC-315)."
````

**Criterion 2** (F-1)

Before:

````text
  "A sequence context's cell gives a tiles tier then a floats tier; an overlay's cell gives a floats tier only.",
````

After:

````text
  "A sequence context's cell gives a tiles tier then a floats tier; an overlay's cell gives a floats tier only; a context whose floats are hidden gives no floats tier, and its cell and stored plan keep its windows.",
````

### REQ-050

**Title** (F-1)

Before:

````text
title = "A seat whose focus stops being drawn falls back by what is drawn, and every pad operation runs the departure rules"
````

After:

````text
title = "A seat whose focus stops being drawn falls back by what is drawn, and every visibility write and pad operation runs the departure rules"
````

**Title (`requirement-050.md`)** (F-1)

Before:

````text
# REQ-050: A seat whose focus stops being drawn falls back by what is drawn, and every pad operation runs the departure rules
````

After:

````text
# REQ-050: A seat whose focus stops being drawn falls back by what is drawn, and every visibility write and pad operation runs the departure rules
````

**Description** (F-1)

Before:

````text
Every completed pad operation resets each live seat's active-cell pointer
````

After:

````text
Every write that shows or hides a tier, and every other completed pad operation, resets each live seat's active-cell pointer
````

**Criterion 1** (F-1)

Before:

````text
  "Closing, moving, pinning or unpinning the focused window, and hiding or replacing a pad, each leave the primary seat focused on a drawn window or with focus cleared.",
````

After:

````text
  "Closing, moving, pinning or unpinning the focused window, showing or hiding a tier, and replacing a pad, each leave the primary seat focused on a drawn window or with focus cleared.",
````

**Criterion 3** (F-1)

Before:

````text
  "After summon, hide, replace, send and a claimed arrival, a seat whose active cell is no longer shown points at the presented cell.",
````

After:

````text
  "After a tier is shown or hidden, and after a summon, replace, send and a claimed arrival, a seat whose active cell is no longer shown, or is an overlay that owns no live window in the seat's committed history, points at the presented cell.",
````

**Criterion 5** (F-1)

Before:

````text
  "A pending switch survives a pad operation exactly when its candidate's resolved cell is unchanged.",
````

After:

````text
  "A pending switch survives a visibility write or a pad operation exactly when its candidate's resolved cell is unchanged.",
````

### REQ-054

**Description** (F-1)

Before:

````text
(id, role, ordinal, name, policy, visited, MRU place)
````

After:

````text
(id, role, ordinal, name, policy, visited, whether its floats are shown, MRU place)
````

**Criterion 4** (F-1)

Before:

````text
  "The current pad comes back current, shown or hidden as it was saved (DEC-290, DEC-295).",
````

After:

````text
  "The current pad comes back current, and it, each context's floats and the pins come back shown or hidden as they were saved (DEC-290, DEC-295, DEC-317).",
````

### REQ-055

**Criterion 1** (F-1)

Before:

````text
an id repeated, a tree past the depth bound, a leaf without window facts) decodes
````

After:

````text
an id repeated, a tree past the depth bound, a leaf without window facts, a pad with its floats hidden) decodes
````

**Criterion 2** (F-1)

Before:

````text
joins the sequence with a fresh ordinal and a note naming its id.",
````

After:

````text
joins the sequence with a fresh ordinal, its floats shown whatever was saved, and a note naming its id.",
````

### REQ-068

**Criterion 2** (F-1)

Before:

````text
  "A lock, the close of the grabbed window, or hiding the drag's cell ends the drag in the same sequence, for every kind of drag.",
````

After:

````text
  "A lock, the close of the grabbed window, hiding the drag's cell or the window's tier, or showing a higher tier that holds the window ends the drag in the same sequence, for every kind of drag.",
````

**Criterion 3** (F-1, and ISS-045 for the camera)

Before:

````text
  "A change from elsewhere to the tree, floats, area, focus history, style or camera ends a resize or a swap.",
````

After:

````text
  "A change from elsewhere to the tree, the floats, the area, the style or the order of the tree's tiles in the focus history ends a resize or a swap, and so does a fullscreen or maximised float drawn over the tiles; hiding the floats does not. A camera change ends a swap and not a resize.",
````
