<!-- doctrine:section sec-overview -->
## Overview

Today orrery ignores the pointer. SL-012 makes the pointer a first-class input
in four ways:

1. **Buttons bind like keys.** A keymap entry may name a pointer button with
   modifiers, such as `"Super+MouseLeft"`. Modes and one-shot keymaps cover
   buttons with no extra work.
2. **A click focuses its window.** It goes through the same path as the focus
   keys, so a click and a key behave the same way.
3. **A Super+drag resizes or swaps a tiled window.** Resize moves the nearest
   edge or edges live. Swap outlines the grabbed window and the drop target,
   then exchanges the two windows on release.
4. **The cursor theme is set.** It is sent to river per seat and exported to
   programs orrery spawns.

Everything rests on river's window-management protocol, which orrery already
binds. river owns the pointer and reports what happened; orrery decides what
it means. River delivers events, and orrery acts on them only inside a manage
sequence (ADR-002). The new pointer and lock adapters post their work to
the mailbox, which drains at the start of manage, where requests such as
`op_start_pointer` are legal.

The work sits in the existing layers. Pure values and decisions live in the
model (L1); the WM layer (L2) holds per-seat and per-WM state; the river
adapters stay thin; commands (L5) are plain functions bound in keymaps
(ADR-003).

```mermaid
flowchart TB
  subgraph river["river (compositor)"]
    PB[river_pointer_binding_v1<br/>pressed]
    SE[river_seat_v1<br/>window_interaction · pointer_position<br/>op_delta · op_release]
    WM1[river_window_manager_v1<br/>session_locked · session_unlocked]
  end
  subgraph adapters["src/river/river.lisp (thin)"]
    AD[post work to the mailbox]
  end
  subgraph l5["L5 commands"]
    CMD[drag-resize · drag-under-pointer · swap-last]
  end
  subgraph l2["L2 wm"]
    SEAT[seat: drag · pointer-position]
    WMS[wm: locked-p · rendered-cell]
    MAN[manage: clear :ending → mailbox → … → arrange → settle-drags → send-focus]
  end
  subgraph l1["L1 model (pure)"]
    KEYS[button designator]
    PLAN[plan-current-p · hit-tile]
    DRAG[drag value · drag-live-p<br/>resize-edges · drag edits]
    TREE[tree-swap-items]
    CHR[swap outlines in desired-chrome]
  end
  PB --> AD
  SE --> AD
  WM1 --> AD
  AD --> MAN
  MAN --> CMD
  CMD --> SEAT
  CMD --> DRAG
  DRAG --> PLAN
  DRAG --> TREE
  SEAT --> CHR
```

The diagram shows where each event lands and who decides. Each new pointer
and lock event posts a closure to the mailbox. The closure runs at the start
of the next manage sequence, calls into L2 state and L1 decisions, and may send river
requests. Nothing in L1 sees river.

One swap drag, end to end:

```mermaid
sequenceDiagram
  participant U as user
  participant R as river
  participant O as orrery (manage)
  U->>R: Super + press left button over window A
  R->>O: pointer_position(x, y), pressed (binding)
  O->>O: run drag-under-pointer: guards pass, A hit in the rendered plan
  O->>O: the press takes focus A; the drag holds a fresh plan of that state
  O->>R: op_start_pointer
  loop pointer moves
    R->>O: op_delta(dx, dy)
    O->>O: drag still live? hit at start + delta → outline A and B
  end
  U->>R: release button
  R->>O: op_delta(final), op_release
  O->>O: hit at drop point is B → tree-swap-items(A, B)
  O->>R: op_end
```

River sends the final `op_delta` before `op_release`, so the drop point is the
last delta. A resize drag has the same shape, but each `op_delta` edits the
tree, so the layout follows the pointer.

### Boundaries

In scope: the four features above, a key command for swapping across
containers (`swap-last`), and closing ISS-007 (a focus key now takes the
keyboard back from a layer surface, as a click does).

Out of scope: floating windows (IMP-053), mod+wheel (IMP-064, no axis bindings
in river's protocol), cursor shapes during drags (IMP-066), clicking or
scrolling tab bars (IMP-067, IMP-068), swapping with a marked window (IDE-002),
drops across cells, focus-follows-mouse, touch, and client-requested moves.
A grab that is already active when the session locks lasts until unlock: river
holds back pointer-operation requests while locked (DEC-134, ISS-012).

Amended after the slice landed (IMP-109, dragging floats): the drag gained the
`:move` kind, a press over a window takes the focus whether or not a drag
follows it, `drag-swap` became `drag-under-pointer`, and the drag holds a plan
re-evaluated after that press rather than the one render drew. The sections
below say how it works now.

<!-- doctrine:section sec-governance -->
## Governing rules

The rules this design works inside, and how each binds it. Decisions settled
during this design (DEC-113 to DEC-134) are cited where they apply and are not
repeated here.

| Rule | How it binds SL-012 |
|---|---|
| ADR-002 WM thread owns all state | The new pointer and lock adapters post closures; drag state, focus and the lock flag change only on the WM thread, inside manage, where `op_start_pointer` and `op_end` are legal. |
| ADR-003 Layered source | The drag value, its liveness check, edge choice, hit test, swap edit and outlines are pure L1 functions. Adapters only post. Commands are thin. |
| ADR-004 Tree stored, geometry derived | Resize edits weights in the tree. No pixel geometry is stored; the drag keeps the plan it started from only to convert pixels. |
| ADR-005 One tree per cell | A drag belongs to one cell. A drop in another cell does nothing. |
| DEC-003, DEC-012 Key identity and syntax | A button is written in the same syntax and is its own type, so a key never equals a button (DEC-113). |
| DEC-006 One reconcile step | Keys and buttons go through one `binding-operations` diff; only creating the river object differs (DEC-114). |
| DEC-008, DEC-095, DEC-104 Focus | Click and key focus go through `focus-window` on the seat's MRU history; history writes void the selection. |
| DEC-010 Key release is a no-op | Unchanged. A drag ends on `op_release`, never on a key or button binding's `released` event. |
| DEC-011, DEC-030 Default keys | DEC-011 gains three root bindings (DEC-125). `Super+Shift+Tab` follows DEC-030's Shift-moves family. |
| DEC-017 Pointer resize deferred | Amended: tiled pointer resize is built here. The edge-move definition and the minimum share stand. |
| DEC-020 Absent window changes nothing | Every drag edit and `swap-last` is a no-op when its window is gone. |
| DEC-023, DEC-024 Lineage edits; weights within a container | `tree-swap-items` is three `replant`s through a placeholder. `tree-swap` keeps DEC-024's weight-travels rule; the place-and-weight swap is new and separate (DEC-124). |
| DEC-028 Edge climb, delta as a fraction | Drag resize calls `tree-move-edge` unchanged; pixels are divided by the extent of the container that owns the edge (DEC-123). |
| DEC-032 Fresh plans for key commands | Unchanged for keys. The pointer's hit test reads the stored plan as rendered, a recorded exception (DEC-128); the drag it starts then keeps a fresh plan (§ The pointer target). |
| DEC-058 Pending switch | A click during a pending switch discards it first (DEC-132). |
| CON-001 Pointer actions have keys | Resize: `grow-*`, `shrink-*`. Swap: `swap-last`. Click focus: focus keys now also reclaim the keyboard (DEC-129). |
| POL-001 Zero warnings | Applies as usual. |
| POL-002 Perturbation run at slice end | The `keymap-root` row covers the new button bindings; `*cursor-theme*` gets a new row. |
| STD-001, STD-002, STD-003 Tests | Tests bind the buttons they press and set the style they measure; they assert behaviour; new helpers (a virtual pointer, drag fixtures) live in `t/fixtures/`. |

This design refines some of its own decisions. These refinements were
recorded at reconcile (RV-064 F-7): DEC-120 becomes one drag at a time in the WM; DEC-127
and DEC-133 add the focus history to the inputs a drag and a plan compare;
DEC-122's outline width is a placeholder of its own; and DEC-124's swap is
three `replant`s through a placeholder, not two, and is `tree-swap-items` over
any item rather than windows (amended in DEC-124's record, 2026-12-06, from
RFC-002 / IMP-076).

Checked and ruled out: the direction and context-sequence decisions, chrome
colour styling (outline colours are placeholders, DEC-122), and the control
socket (SL-011). None of them constrains pointer input.

<!-- doctrine:section sec-drag -->
## The drag session

A drag is one river pointer operation, owned by one seat. This section fixes
its state, how it starts, how each river event moves it, and every way it
ends. The resize and swap sections only supply the edit each step makes.

### River's side of the contract

- `op_start_pointer` grabs the pointer for the seat. While the grab lasts no
  client gets pointer input. River ignores it if an operation is already
  running.
- `op_delta(dx, dy)` is the **total** motion since the start, not the step.
- `op_release` comes only when a button release leaves no button held.
- The operation lasts until orrery sends `op_end` in a manage sequence.
- While the session is locked river holds back the seat's pointer-operation
  request (`op_start_pointer` or `op_end`) until unlock (`Seat.manageFinish`).
  Other requests, such as `set_xcursor_theme`, take effect at once. It keeps one
  pending-operation slot, so a later `op_end` replaces a held-back start.

### State

Per seat (L2, `src/wm/seat.lisp`), two new slots:

```lisp
(pointer-position nil)  ; (x . y) global logical coords from pointer_position, or NIL
(drag nil)              ; a DRAG value, :ending, or NIL
```

Per WM (L2, `src/wm/wm.lisp`), two new slots:

```lisp
(locked-p nil)          ; set by session_locked, cleared by session_unlocked
(rendered-cell nil)     ; the cell RENDER last drew (see § The pointer target)
```

The drag itself is an immutable L1 value (`src/model/drag.lisp`, new):

```lisp
(defstruct (drag (:copier nil))
  (kind nil :read-only t)        ; :resize, :swap or :move
  (cell nil :read-only t)        ; the cell it acts on, compared with EQ only
  (window nil :read-only t)      ; the grabbed window
  (start nil :read-only t)       ; (x . y) where the button went down
  (plan nil :read-only t)        ; the plan of the state the grab leaves, with its inputs
  (edges '() :read-only t)       ; resize only: see § Drag resize
  (last-tree nil :read-only t)   ; the tree the drag last wrote (initially the plan's)
  (point nil :read-only t))      ; start + latest delta, for the swap outlines
```

Updates return a new value (`drag-moved drag dx dy`, `drag-wrote drag tree`);
the seat slot is replaced. The start tree and every other plan input (area,
focus history, style) come from `drag-plan`, so the geometry the drag reads
and the inputs it checks against are the same by construction (DEC-133). The
slot's plan is not the rendered one: the grab re-evaluates it after the press
takes the focus, for the reason § The pointer target gives.

### Lifecycle

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Running: drag-resize / drag-under-pointer, guards pass<br/>press takes focus → send op_start_pointer
  Idle --> Idle: a guard fails → nothing (guard 1: refused)
  Idle --> Ending: op_delta with no drag<br/>(river still holds an earlier grab)
  Running --> Running: op_delta, drag live<br/>resize: write the tree · swap: move the outlines
  Running --> Ending: op_release, drag live<br/>swap: drop edit · → send op_end
  Running --> Ending: drag no longer live<br/>(op_delta, op_release or settle-drags) → send op_end
  Ending --> Idle: start of the next manage sequence
  Running --> [*]: seat removed (slot goes with it)
  Ending --> [*]: seat removed
```

**Start.** `drag-resize` and `drag-under-pointer` are commands of no arguments.
They start a drag only when every guard holds; otherwise they do nothing:

1. The command runs from a **button** binding's press (DEC-126). `run-target`
   binds a new special `*press*` to the key or button that fired, beside
   `*seat*`, for the command's dynamic extent; outside a binding it is NIL.
   The commands require `(button-p *press*)`. A key binding binds a key, and
   the control socket and REPL see NIL, so none of them can start a drag and
   every grab has a release. A call that fails this guard is refused
   (`refuse`: "orrery: a ‹kind› drag starts only from a button binding."):
   over the control socket the reply is `:refused`; from a key binding the
   refusal shows as a warning, as `exit-session` does (SL-011). This resolves
   C-17 and C-98 (RV-064 F-1).
2. The WM is not locked (DEC-130).
3. The seat's drag slot is NIL: no drag is running or ending, and river has
   reported no operation for the seat in this manage sequence (see Ending).
   No other seat's slot holds a running drag either: one drag at a time in the
   WM. Two seats' drags in one cell would invalidate each other at the first
   edit, and their outlines in one colour pair could not say which marker is
   whose.
4. The rendered plan is current, shows no zoom, and the seat has a position
   (§ The pointer target): `plan-current-p` holds, `plan-zoom` is NIL and the
   current cell is the rendered cell.
5. A visible tile of that plan contains the position. Its window is the
   grabbed window.

Guards 4 and 5 are what the hit test answers, so a press that passes them is a
press on a window of the plan on screen; one that fails them names no window,
so there is nothing to focus either.

**The press takes the focus.** A drag command is a binding, and river reports
`window_interaction` only for a press no binding claims (§ Click focus and
take-focus). The press is nonetheless a press on the grabbed window, so
`click-focus` runs once the site has found it, before the kind decides whether
a drag follows: an unfocused float comes forward, and a press the gesture has
nothing for is not a dead one.

**The site gives the kind.** Each command carries a request, `:resize` or
`:swap`; the site decides what that request can do there (`site-drag`). A tiled
window gives the request, with the edges its resize would move
(`resize-edges`), or nothing when no edge can move. A float is dragged rather
than swapped, so a `:swap` request over one gives a `:move`, and it has no edge
a resize could move, so a `:resize` request over one gives nothing. The drag's
`kind` is what the site gave, never the raw request; a site that gives nothing
stores no drag and sends nothing.

**A `:move` step** writes the grabbed float's box (`move-float`): the box
`drag-plan` shows it in, moved by the total delta and clamped to keep the
style's float margin inside the step's area (`moved-box`), so the float follows
the pointer and stops at the margin without changing size.

When the site gives a kind, the seat's slot gets the fresh `drag`, and orrery
sends `op_start_pointer` for it. Both happen in the same manage sequence,
because the press closure runs there.

**Liveness.** One pure predicate decides whether the drag's premises still
hold (DEC-127, DEC-130, DEC-131, DEC-133):

```lisp
(defun drag-live-p (drag &key cell tree floating area history style camera
                                 locked-p window-closed-p)
  "True when DRAG may still act: CELL is DRAG's cell, the WM is not LOCKED-P
and its window is neither WINDOW-CLOSED-P nor gone. A move's premise is its
float, in FLOATING, which every step rewrites; a resize's and a swap's is the
plan they were evaluated with: TREE is EQ the tree it last wrote, FLOATING,
AREA, HISTORY, STYLE and CAMERA equal the plan's, and its window is in that
tree.")
```

The L2 caller passes the current cell, that cell's tree and floating input,
the other plan inputs exactly as `plan-inputs` chooses them (`wm-area`, the
primary seat's focus history in the cell, `*style*`, the cell's camera),
`wm-locked-p` and the window's `closed-p`. Each fails for a reason found in
review:

| Fails when | Because |
|---|---|
| the cell is not current | a context switch leaves the old tree untouched |
| the tree is not `eq` `last-tree` | any other edit replaced it, including another seat's drag |
| area or style differ from the plan's | the pixel-to-fraction extents are stale |
| the focus history differs from the plan's (`equal`) | it picks each container's active child, which decides which tab is visible and may decide a rule's rects (SPEC-002), so tiles, the hit tie-break and resize extents could all change with the tree untouched |
| `locked-p` | no drag may outlive a lock (its `op_end` waits for unlock) |
| the window is closed or gone | `closed` arrives before the mailbox; reap runs after it |
| the float is gone from the floating input (a move) | the move's only premise: another edit took the float away, and a move rewrites only its box |

The kinds read different premises. A `:resize` or `:swap` needs the tree it last
wrote and the plan inputs it was evaluated with; a `:move` rewrites its float's
box on every step, so its premise is only that the float is still in the cell's
floating input.

**Where liveness is checked.** Before every edit, in the `op_delta` and
`op_release` work, and in a new manage step, `settle-drags`. That step runs
immediately after `arrange`, so after every manage-time tree writer
(`reap-closed-windows`, `adopt-new-windows`, the reconcile steps) and against
the plan render is about to draw. A drag that passes it meets the same tree
and plan at render. Ending a drag writes no tree, so running after `arrange`
leaves the arranged plan valid.

A swap drag has one more premise, its **tiles**. It is live only while the
current layout gives every window the same placement (rect and visibility) as
`drag-plan`. `settle-drags` compares against the plan `arrange` just stored,
and the release compares against `fresh-plan`, evaluated once at the drop. The
fresh plan matters because mailbox work ahead of the release in the same
batch, such as a rule redefined at the REPL, has not been arranged yet. The
input comparisons cannot see a rule's function change (SPEC-002 allows
redefining a rule live). The tile comparison sees any change to what the user
is shown, whatever caused it. A drag that fails
sends `op_end` and its slot becomes `:ending`. The manage step ends a stale
drag at once, so after a context switch, a new window or a lock, orrery's drag
and its outlines are gone before the next render. River's grab ends when the
`op_end` applies: at the end of that sequence, or at unlock after a lock (§ Lock
and removal).

**Ending.** River holds one pending pointer-operation request per seat, and
the last request in a manage sequence wins (`Seat.zig`: the request slot is
applied when the sequence finishes, and a start is skipped while an operation
exists). If a drag ended and a new one started in the same sequence, the
start would overwrite the `op_end` and then be skipped, leaving river's old
grab under orrery's new drag. So an ended drag leaves the slot `:ending`, not
NIL, and guard 3 refuses a start until the next manage sequence. At its
beginning, before the mailbox drains, `:ending` slots become NIL: river
applied the `op_end` when the previous sequence finished.

That holds only while unlocked. River defers the `op_end` while locked, so its
grab can outlive orrery's drag into the sequence that sends
`session_unlocked`. That sequence may also carry a press river scheduled while
locked, and a start would again replace the pending `op_end` and be skipped.
River sends `op_delta` in every manage sequence in which it holds an operation
for the seat, before any binding press (`Seat.zig`, `manageStart`). So
`op_delta` for a seat whose slot is NIL sets the slot to `:ending`, and guard 3
refuses the press. The `op_end` then applies when that sequence finishes. The
slot is `:ending` exactly while river may still hold a grab that orrery does
not own.

**Release.** `op_release` work checks liveness, then a swap makes its drop
edit (§ Drag swap), against `drag-plan` and only onto a live target; a
resize has already written its last step. Either way
orrery sends `op_end` and the slot becomes `:ending`.

### Events and adapters

Each new adapter posts a closure, as the xkb `pressed` adapter does today.
Some existing adapters, such as `river_window_v1.closed`, update state
directly before the mailbox drains; drag liveness relies on that order.

| river event | posted work |
|---|---|
| `river_seat_v1.pointer_position(x, y)` | set the seat's `pointer-position` |
| `river_seat_v1.op_delta(dx, dy)` | `drag-step seat dx dy` |
| `river_seat_v1.op_release` | `drag-finish seat` |
| `river_window_manager_v1.session_locked` | set `wm-locked-p`; `settle-drags` then ends every running drag in this sequence |
| `river_window_manager_v1.session_unlocked` | clear `wm-locked-p` |
| `river_pointer_binding_v1.pressed` | `press-binding`'s thunk, as for a key (§ Buttons) |

`op_delta` for a seat whose slot is NIL sets it to `:ending` (see Ending).
Otherwise, `op_delta` and `op_release` for a seat whose slot is not a running
drag do nothing.

### Lock and removal

- A lock that arrives mid-drag ends **orrery's** drag in that manage
  sequence: the slot becomes `:ending` and the outlines go. **River** applies
  the `op_end` only at unlock, since it holds back pointer operations while
  locked; that
  `op_end` also replaces any start river is still holding back. River's grab
  therefore lasts until unlock, and the lock screen gets no pointer input
  meanwhile, though keyboard input still reaches it (DEC-134, ISS-012). No
  grab survives the unlock.
- A removed seat takes its drag slot with it, and no `op_end` is sent: the
  seat it would go to no longer exists (DEC-120).

### Assumption

River sends `pointer_position` in the manage sequence that runs a binding's
press, whenever the position changed, so the seat's position is current when
the drag starts (river's XML: sent in every manage sequence when changed). The
headless gesture test checks it.

### Invariants

- At most one drag per seat. `op_start_pointer` is sent only from Idle, never
  in the manage sequence that sent that seat's `op_end`, and never in a
  sequence in which river reported an operation for the seat.
- A resize edit is a function of `drag-plan`'s tree and the total delta, so
  replaying the same deltas gives the same tree. A move is a function of
  `drag-plan`'s box, the total delta and the area and style the step is shown
  in (its clamp), so the same deltas replay the same boxes.
- A drag never edits a cell other than its own, nor a tree it did not write.

<!-- doctrine:section sec-buttons -->
## Buttons and bindings

A pointer button is written and bound like a key. Everything that handles
keymaps (modes, one-shot keymaps, `bind`, `unbind`, `defkeymap`) handles
buttons without change (DEC-113, DEC-114).

### The button designator

`src/model/keys.lisp` gains a second value type and a table shaped like
`*modifiers*`:

```lisp
(defparameter *buttons*
  '((272 "MouseLeft" "BTN_LEFT")
    (273 "MouseRight" "BTN_RIGHT")
    (274 "MouseMiddle" "BTN_MIDDLE")
    (275 "MouseBack" "BTN_SIDE")
    (276 "MouseForward" "BTN_EXTRA"))
  "Pointer buttons a designator may name: (CODE NAME...), CODE the Linux input
event code river reports, the first name printed.")

(defstruct (button (:constructor make-button (code modifiers)))
  (code 0 :type (unsigned-byte 32) :read-only t)
  (modifiers 0 :type (unsigned-byte 32) :read-only t))
```

`parse-key-string` looks the last token up in `*buttons*` first
(case-insensitive, as `modifier-bits` does) and makes a `button`; otherwise it
resolves a keysym as today. Shift normalisation applies to keysyms only.
`parse-key` passes a key or a button through. `key-string` prints either:
modifiers in `*modifiers*` order, then the keysym name or the button's first
name.

| Designator | Value |
|---|---|
| `"Super+MouseLeft"` | `#S(button :code 272 :modifiers 64)` |
| `"super+btn_left"` | the same button, printed `"Super+MouseLeft"` |
| `"Super+x"` | a `key`, as today |
| `"Super+Mouse9"` | `invalid-key`: neither a button name nor a keysym |

A key and a button are distinct structure types, so `equalp` never matches one
to the other (DEC-003 refined: a binding's identity is a key or a button).
Wheel names can join the table later (IMP-064).

One function replaces the one place that rebuilds a key with extra modifiers
(`keymap-with-cancel-keys`), so code that does this never assumes a key:

```lisp
(defgeneric designator-with-modifiers (designator bits)
  (:documentation "DESIGNATOR, a key or a button, with BITS ORed into its
modifiers."))
```

`keymap-with-cancel-keys` uses it to add a mode's held modifiers to each cancel
designator (DEC-054). A button in `*cancel-keys*` is then a valid cancel
binding, like a key.

### One binding table, one reconcile step

Keymap entries are `(designator . target)` whichever type the designator is,
and `keymap-lookup` is unchanged. `seat-bindings` maps a key or a button to its
river object, and `binding-operations` (`src/model/reconcile.lisp`) diffs them
unchanged (DEC-006).

Only creating and destroying the river object dispatches on type, in
`reconcile-bindings` (`src/wm/bindings.lisp`):

```lisp
(defgeneric make-binding-object (designator seat wm)
  (:documentation "Create and enable DESIGNATOR's river binding object for SEAT."))
;; key    → river-xkb-bindings-v1-get-xkb-binding, then river-xkb-binding-v1-enable
;; button → river-seat-v1-get-pointer-binding (seat proxy, code, modifiers),
;;          then river-pointer-binding-v1-enable

(defgeneric destroy-binding-object (object))
;; river-xkb-binding-v1      → river-xkb-binding-v1-destroy
;; river-pointer-binding-v1  → river-pointer-binding-v1-destroy
```

`binding-of` and `press-binding` look the proxy up in `seat-bindings` and do
not care about its class.

### Pressing a button

```lisp
(defmethod river-pointer-binding-v1-pressed ((proxy river-pointer-binding-v1))
  (let ((work (press-binding *wm* proxy)))
    (when work (post (wm-mailbox *wm*) work))))
```

This is the same body as the xkb `pressed` adapter. The two adapters share one
helper (`post-press`) rather than repeating it. `released` keeps the generated
no-op: a drag ends on `op_release` (DEC-010 unchanged).

`run-target` binds `*press*` to the designator that fired, beside `*seat*`:

```lisp
(defvar *press* nil
  "The key or button whose binding is running its target, or NIL.")

(defun run-target (seat target designator)
  ...
  (let ((*seat* seat) (*press* designator)) (funcall target)))
```

`press-binding` already holds the designator, since `binding-of` returns
`(values seat key)`, and passes it on. The drag commands are the only readers
(§ The drag session, guard 1).

<!-- doctrine:section sec-focus -->
## Click focus and take-focus

A click on a window focuses it through the same path as the focus keys. Both
always send the focus to river, so either one takes the keyboard back from a
layer surface such as a launcher (DEC-115, DEC-129, DEC-132; closes ISS-007).

### Current behaviour

`send-focus` sends `focus_window` only when the seat's focus differs from
`seat-sent-focus`. That marker means two things: "river already has this",
which is intended, and "the user did not ask for focus", which is not. A
focus key that lands on the window already focused sends nothing, so a
launcher holding non-exclusive focus keeps the keyboard. Clicks are ignored
entirely: `window_interaction` is a generated no-op.

### Target behaviour

One function in `src/wm/seat.lisp` marks a focus change as the user's request:

```lisp
(defun take-focus (seat cell window)
  "Focus WINDOW for SEAT in CELL as the user asked: FOCUS-WINDOW, then
FORGET-SENT-FOCUS, so SEND-FOCUS sends it even when it is unchanged."
  (focus-window seat cell window)
  (forget-sent-focus seat))
```

| Caller | Today | After |
|---|---|---|
| `focus` (directional), `focus-in-tree-order`, `focus-last` | `focus-window` | `take-focus` |
| switcher commit (`leave-mode :commit`) | `commit-switch` | `commit-switch`, then `forget-sent-focus` |
| click (`window_interaction`) | ignored | `click-focus` |
| fallback after a close; `enter-context`; adopting a new window | `focus-window` | unchanged: passive, silent when unchanged |

Passive changes stay silent, so in the manage sequence where a layer surface
takes non-exclusive focus, orrery does not snatch the keyboard back.

### The click

```lisp
(defmethod river-seat-v1-window-interaction ((proxy river-seat-v1) window-proxy)
  (let ((seat (seat-of proxy)) (window (window-of window-proxy)))
    (when (and seat window)
      (post (wm-mailbox *wm*) (lambda () (click-focus seat window))))))

(defun click-focus (seat window)
  "Focus WINDOW for SEAT when it is in the current cell's tree: discard SEAT's
pending switch first, if it has one. Otherwise nothing (DEC-020)."
  (let ((cell (current-cell)))
    (when (and (not (seat-removed-p seat)) (cell-holds-p cell window))
      (when (seat-switch seat) (leave-mode seat))   ; no commit (DEC-132)
      (take-focus seat cell window))))
```

```mermaid
flowchart LR
  C[window_interaction] --> H{window in the<br/>current cell?}
  H -- no --> N[nothing]
  H -- yes --> S{pending switch?}
  S -- yes --> L[leave-mode, no commit] --> T
  S -- no --> T[take-focus]
  T --> F[send-focus sends focus_window]
```

The chart shows the only branches a click has. A window that is in another
context's cell, or in no cell, changes nothing. Without a pending switch the
seat's mode is untouched: a click does not leave resize mode or passthrough.
`shell_surface_interaction` keeps its no-op.

The work runs in the mailbox, so the current cell is the one current when the
sequence starts. `take-focus` writes the focus history, which voids the
selection (DEC-104), exactly as a focus key does.

### The press over a window

river reports `window_interaction` only for a press **no binding claims**. A
press over a window with Super held is claimed by `drag-under-pointer` or
`drag-resize`, so no interaction arrives for it and the click path above never
runs. Since the press is still a press on that window, `start-drag` calls the
same `click-focus`, once the site has found the window and before the kind
decides whether a drag follows (§ The drag session, Start). Two consequences:

- A press the gesture has nothing for still focuses. A `:resize` over a float
  starts no drag and still brings the float forward; the press is not dead
  merely because no drag acts on it.
- A float comes to the front by taking the focus, because floats stack by focus
  recency. The raise needs no ordering code.

<!-- doctrine:section sec-target -->
## The pointer target

Pointer input names a screen point. This section fixes which window a point
hits, which plan the hit reads, and when that plan may be trusted. One rule
serves the grab, the swap outlines on each `op_delta`, and the drop (DEC-128,
DEC-133).

### Why the hit reads the stored plan

Key commands evaluate a fresh plan (DEC-032), because they act on the layout
as it is now. The pointer acts on what the user sees, which is the plan last
rendered. The hit test therefore reads the cell's stored plan (`cell-plan`), a
recorded exception to DEC-032. The stored plan may be stale: a manage step may
have changed the tree, the area or the style since render. So the grab checks
that it is current first.

What the drag *keeps* is a fresh plan. The press takes the focus
(§ Click focus and take-focus) and the focus history is one of the inputs
`plan-current-p` compares, so a drag carrying the rendered plan would be dead
at its first step: `settle-drags` runs after the next `arrange`, finds the
history it was evaluated with changed, and ends the drag the press just
started. So `drag-plan` is `(fresh-plan wm cell)`, evaluated after the focus
moved: the plan of the state the grab leaves, which `arrange` stores later in
the same sequence. The hit test reads what the user saw; the drag reads the
inputs it will be compared against.

### A plan records its inputs

`plan` (`src/model/plan.lisp`) gains read-only `area` and `history` slots
beside `style`, set by `evaluate`, so a plan carries every input it was
evaluated from. A pure predicate states when a plan still describes the
layout:

```lisp
(defun plan-current-p (plan tree area history style)
  "True when PLAN was evaluated from TREE in AREA with HISTORY and STYLE:
PLAN-TREE is EQ TREE, PLAN-STYLE is EQ STYLE, and PLAN-AREA and PLAN-HISTORY
are EQUAL to AREA and HISTORY (EQUALP for the area)."
  ...)
```

The focus history is an input like the others. It picks each container's
active child, which decides which tab is visible and, for a configured rule,
may decide rects (SPEC-002).

The WM records the cell `render` last drew in a new slot, `wm-rendered-cell`,
which `render` sets. The grab requires both checks:

```lisp
(and (eq (current-cell wm) (wm-rendered-cell wm))
     (multiple-value-call #'plan-current-p
       (cell-plan cell) (cell-tree cell) (plan-inputs wm)))
```

The first check refuses a cell that became current but has not yet been drawn.
The second refuses a tree, area, focus history or style that changed since
the plan, such as a focus change queued in the mailbox ahead of the press. When
either fails the grab does nothing: the user sees one layout and orrery would
act on another.

**No drag under a zoom** (QUE-009, RV-064 F-11). A stored plan that shows a
zoom (`plan-zoom`, SL-013) starts no drag: its only visible tile is the zoomed
window, so a swap has no target and a resize would read extents from rects the
user cannot see. A zoom that begins mid-drag is left to Liveness: a zoom mark
replaces the tree, so the drag ends; a client-requested zoom changes the plan's
tiles, so a swap ends; a resize keeps editing the tree it started from. This
mid-drag behaviour is inferred from `drag-live-in-p`, not tested.

### The hit test

```lisp
(defun hit-tile (plan point)
  "The window whose visible tile in PLAN holds POINT, (x . y), or NIL. A tile
is the window's placement rect, the space around a smaller client included.
Hidden entries never hit. Where tiles overlap, the focused window of PLAN's own
history wins, then the earlier in plan order."
  ...)
```

The test is half-open: `x <= px < x + width`, and the same on y. Gaps between
tiles hit nothing. Plan rects and `pointer_position` are both global logical
coordinates, because `wm-area` includes the output's position, so no
translation is needed.

The overlap rule is a deliberate tie-break, not a model of river's stacking.
It reads the focus from the plan's own inputs, never live focus, so one plan
and one point always give one window. No built-in rule produces overlapping
visible tiles, but a configured rule may (SPEC-002).

A float hits before any tile, and the topmost float hits first: `plan-tiles`
keeps floats after the tiles, least recently focused first, so the last float
holding the point is the one in front (IMP-109). A float covers the tile under
it, which is what the user sees.

### Where each use reads the plan

| Use | Plan | Point |
|---|---|---|
| grab hit test | the cell's stored plan, after the currency checks | seat's `pointer-position` |
| `drag-plan` | `fresh-plan` of the current cell, read after the press takes the focus | — |
| swap outlines (render) | `drag-plan` | `drag-point` |
| drop (`op_release`) | `drag-plan`, checked against `fresh-plan` | `drag-point` |
| resize extents | `drag-plan`'s container entries | — |
| a float's move | `drag-plan`'s box for the float, in the step's area and style | `drag-point` |

After the grab, every use reads `drag-plan`. While the drag is live, every
input of `drag-plan` except the tree is unchanged, so its tiles are what render
draws. A swap writes no tree before release, so for a swap even the tree is
unchanged. The moment any input changes, or for a swap any tile, the drag
ends (§ The drag session, Liveness), together with its outlines. So the
outline and the drop use one plan and one rule, and neither can read tiles the
user was not shown.

The drop's point is `drag-point` at release, which includes the final
`op_delta`. River sends that delta immediately before `op_release` in one
manage sequence, with no render between them. So when the last motion and the
release share a sequence, the drop follows the pointer's final position, which
may be newer than the last outline drawn. The outline shows the target for the
pointer's latest rendered position, and the drop acts on its final position.

<!-- doctrine:section sec-resize -->
## Drag resize

`Super+MouseRight` and a drag moves the grabbed window's nearest edge or edges.
The layout follows the pointer live (DEC-122, DEC-123). This section gives the
edit each `op_delta` makes. The drag session owns everything else.

### Choosing the edges at the grab

The start point falls in one cell of a 3×3 grid laid over the grabbed window's
tile (its thirds):

```
+--------+--------+--------+
| top    |  top   | top    |
| left   |        | right  |
+--------+--------+--------+
| left   | nearest| right  |
|        |  edge  |        |
+--------+--------+--------+
| bottom | bottom | bottom |
| left   |        | right  |
+--------+--------+--------+
```

A corner cell picks its two edges and a side cell picks one. The centre picks
the single nearest edge, with ties going to the first of `:left :right :top
:bottom`. If no container owns a picked edge, as with the right edge of a
window flush against the screen's right side, the opposite edge on that axis
is used instead. If neither edge on an axis has an owner, that axis is
dropped.

The owner is found once, at the grab, on `drag-plan`'s tree. A zero-delta
`climb-answer` for `:move-edge` returns the lineage tail where the edge
settles, and its container is the owner. The owner's container entry in
`drag-plan` gives the extent its rule divides: the entry's **content** rect,
the rect left after any reserve such as a tab bar. A rule may have both an
axis and a reserve (SPEC-002), and dividing by the outer rect would move the
divider only content/outer of the drag distance. `container-entry` gains a
read-only `content` slot, which `evaluate` already computes (`(or content
rect)`) and now records. Container entries are valid only within the plan that
made them, so the extent is read here and kept. It stays valid for the whole
drag. Moving an edge inside the owner resizes the owner's children, never the
owner itself. Anything else that could change the owner's rect (area, style,
another tree edit, or a focus change under a focus-sensitive rule) ends the
drag first.

```lisp
(defstruct (drag-edge (:copier nil))
  (edge nil :read-only t)     ; :left :right :top or :bottom
  (extent 0 :read-only t))    ; the owner's content width (left/right) or height

(defun resize-edges (plan window point)
  "The DRAG-EDGEs a resize of WINDOW grabbed at POINT moves in PLAN: the grid
choice with the opposite-edge fallback; NIL when no edge can move.")
```

`drag-resize` does nothing when `resize-edges` is NIL, so a lone window in its
cell starts no drag.

### Each step

`op_delta (dx, dy)` is the total motion since the grab. Every edge follows the
pointer. Positive `tree-move-edge` deltas grow the window, so the sign depends
on the side:

| Edge | Fraction passed to `tree-move-edge` |
|---|---|
| `:right` | `dx / extent` |
| `:left` | `-dx / extent` |
| `:bottom` | `dy / extent` |
| `:top` | `-dy / extent` |

```lisp
(defun resize-tree (drag dx dy)
  "DRAG-PLAN's tree with each of DRAG's edges moved by the total delta DX DY."
  (reduce (lambda (tree e)
            (tree-move-edge tree (drag-window drag) (drag-edge-edge e)
                            (edge-fraction e dx dy)))
          (drag-edges drag) :initial-value (plan-tree (drag-plan drag))))
```

Each step rebuilds the tree from the start tree with the total delta. It does
not apply increments to the last result. Replaying the same deltas therefore
gives the same tree, and the minimum share (DEC-017, `*minimum-share*`)
clamps against the start, so a drag past the limit and back returns exactly.

**The scale is fixed at the grab.** Each edge's pixel-to-fraction divisor is
its owner's content extent at the grab. For every built-in rule that extent
does not move during the drag, so the edge tracks the pointer exactly. A
configured rule can couple the two edges of a corner drag. One example is a
reserve sized from the owner's other dimension (SPEC-002), so that moving one
edge changes the content extent the other edge divides. The second edge then
is not guaranteed to track the pointer. Its divider can even move against the
pointer while the other edge's change dominates. One example: widening the
owner shrinks a width-sized reserve's content height faster than a small
downward move adds to it. What does hold is that every step is deterministic
and returns exactly to the start tree when the pointer returns to the grab
point. Exact tracking would mean re-solving the scale on every step
from the plan the step itself produces. That buys nothing for the built-in
rules and breaks the rule that each step is a pure function of the start tree
and the total delta. The same holds when a rule is redefined at the REPL
mid-drag: the resize keeps its grab-time scale until the drag ends.

`drag-step` (L2) checks liveness. It writes the result through `edit-tree`
only when the result differs from `drag-last-tree`. It then records the
stored tree with `drag-wrote`. A step that changes nothing writes nothing, so
liveness still holds.

### What stays the same

`tree-move-edge`, the `:move-edge` handlers and the edge-climb rule are
unchanged (DEC-028). Pixels become fractions only here. The key twins are
`grow-*` and `shrink-*` (CON-001). A resize that outpaces client redraws is an
accepted risk (IMP-054), revisited only if live use shows it.

<!-- doctrine:section sec-swap -->
## Drag swap and swap-last

`Super+MouseLeft` and a drag takes what is under the pointer. Over a tiled
window it picks the window up: nothing moves until release, and meanwhile two
outlines show the grabbed window and the window under the pointer. Releasing
over another window exchanges the two (DEC-122, DEC-124). Over a float the
same press drags the float with the pointer (§ The drag session, Start).
`swap-last` is the key twin.

### The edit

```lisp
(defun tree-swap-items (tree a b)
  "TREE with items A and B exchanged, each an item (a window or a container):
each takes the other's place and the weight of that place. TREE itself when A
is B, when either is absent, :root or TREE itself (the root is no place), or
when one holds the other."
  ...)
```

Places keep their weights, and items move between them. This works across
containers and between siblings alike, and for containers as for windows: the
drop and `swap-last` pass windows, and the selection's movement verbs (SL-014,
IMP-076) will pass containers. It is built from `replant` along each item's
lineage, so only containers on the two lineages are rebuilt. The
lineages may share containers (siblings always do). So the first replacement
puts a placeholder in A's place, the second puts A in B's place, and the third
puts B where the placeholder is. Each lineage is read from the tree the
previous step returned.

Every no-op is decided on the original TREE, before the first replacement,
because the construction cannot detect them afterwards: `lineage` of TREE
itself is `(TREE)`, not nil, and a nil lineage makes `replant` return its new
item as the whole tree. An item that holds the other has no separate place to
trade: the placeholder would detach both, and the later steps would collapse
the tree to the outer item. That swap is meaningless, so it returns TREE rather
than signalling; a caller asks for it only by selecting a container and one of
its own descendants.

`tree-swap` (siblings, by direction) keeps DEC-024's rule that weight travels
with the window, and is unchanged. The two are separate operations with
separate names.

| Before (weights) | `tree-swap-items A C` |
|---|---|
| `(split (A 2) (split (B 1) (C 1)))` | `(split (C 2) (split (B 1) (A 1)))` |
| `(split (A 2) (B 1))` | `(split (B 2) (A 1))` |

### The drop

`drag-finish` on a live swap drag hits `drag-plan` at `drag-point` (the final
position, § The pointer target), after the tile check against `fresh-plan`
(§ The drag session, Liveness). When the hit is a window other than the grabbed
one and that window is not `closed-p`, it edits
the cell with `tree-swap-items`. A closed window can still be in the stored
plan, because `closed` is recorded before the mailbox drains and reap runs
after it; DEC-127 treats it as absent. A drop on a gap, on no window, on a
closed window, on the grabbed window or outside the cell changes nothing.
Focus does not change: the focused window keeps focus in its new place.

### The outlines

The swap outlines are chrome, computed purely from the drag:

```lisp
(defun swap-outlines (drag)
  "Chrome items outlining DRAG's window and the window HIT-TILE finds at
DRAG-POINT, in two colours; NIL for a resize drag. The target outline is
absent on a gap, on no window and on the grabbed window itself.")
```

Both outlines are drawn on the tile rects of `drag-plan`. They reuse the
selection outline's strips: `selection-outline`'s body becomes `rect-outline
(rect width colour key)`, which both callers use. The keys are `(:swap
:grabbed edge)` and `(:swap :target edge)`, so chrome reconciliation moves the
target outline instead of recreating it. Width and colours are hardcoded
placeholders (`+swap-outline-width+`, 3 pixels, `+swap-grabbed-colour+`,
`+swap-target-colour+`) until chrome is styled (DEC-122). The width is not the
selection width, because a style with no selection outline (width 0, the
default) must still show drag feedback.

Every visible tile can be hit, however thin, so every hit tile gets an
outline. `rect-outline` clamps the stroke to `min(width, floor(min(w, h) /
2))` and cuts the four strips from the tile rect itself, so they are drawn even
when they meet and leave no inner area (a 2-pixel or 4-pixel tile is filled by
its side strips). When the stroke is 0, because the tile is 1 pixel across, it
draws one strip filling the whole tile. The selection outline keeps its own rule, drawing
nothing when the inset rect has no area, by passing a flag.

The grabbed window is always visible in `drag-plan`: the grab hit it, and a
focus change that could hide it ends the drag.

`desired-chrome` gains a `drag` argument, the one running swap drag in the WM
whichever seat holds it (§ The drag session, guard 3), or NIL, and appends its
`swap-outlines`. Focus rings and the selection stay primary-seat only, as
today. Each `op_delta` moves `drag-point`, and the next
render redraws the outlines. When the drag ends, the slot stops holding a
drag, so the outlines go at the next render.

### swap-last

```lisp
(defun swap-last ()
  "Swap the focused window with the current seat's previous window, as
FOCUS-LAST reads it. Focus stays on the window that moved."
  ...)  ; edit-focused-window #'tree-swap-items (previous-window seat cell)
```

It does nothing without a focus, without a previous window, or when the
previous window is not in the cell's tree (DEC-020). The marked-window
variant waits for IDE-002.

<!-- doctrine:section sec-cursor -->
## Cursor theme

The user names a cursor theme once. orrery sends it to river for each seat and
exports it to programs it spawns, so the compositor and clients draw the same
cursor (DEC-116).

```lisp
(defvar *cursor-theme* nil
  "The xcursor theme, (NAME . SIZE), such as (\"Adwaita\" . 24), or NIL to leave
river's default and the environment alone.")
```

### Sending it

A new manage step, `reconcile-cursor-themes`, runs beside
`reconcile-xkb-seats`. It sends `river_seat_v1.set_xcursor_theme(name, size)`
to each live seat whose new slot `sent-cursor-theme` is not `equal`
`*cursor-theme*`, and then records the value it sent. This is the same pattern
as `apply-xkb-state` for `modifiers_watch`. A new seat starts with NIL, so it
receives the theme in its first manage sequence. Setting the variable at the
REPL takes effect at the next manage sequence. Setting it back to NIL sends
nothing and records NIL. River keeps the last theme until restart, and the
docstring says so.

`set_xcursor_theme` exists from `river_seat_v1` version 2. On a seat bound
below that, the step warns once and records the value, so it does not retry.

### Exporting it

`spawn` (`src/session/session.lisp`) adds `XCURSOR_THEME=NAME` and
`XCURSOR_SIZE=SIZE` to the `env` list it already builds, but only when
`*cursor-theme*` is set. Programs started some other way are not affected.

### Out of scope

Cursor shapes during drags (IMP-066). The cursor keeps river's default shape.

<!-- doctrine:section sec-defaults -->
## Default bindings

The root keymap (`src/commands/commands.lisp`, `*root-keymap*`) gains three
bindings (DEC-125):

```lisp
("Super+MouseLeft" drag-under-pointer)
("Super+MouseRight" drag-resize)
("Super+Shift+Tab" swap-last)
```

`Super+Shift+Tab` is provisional. The user will try it live. The fallbacks are
`Super+Alt+Tab` and `Super+Shift+grave`. It follows DEC-030's modifier
families, where Shift turns a focus key into a move key: `Super+Tab` switches
focus, and `Super+Shift+Tab` swaps the focused window with the last one. At root it does not clash with the switcher's own
`Super+Shift+Tab` (`switch-previous`), which is live only inside the switcher
mode.

DEC-011 is amended by these three bindings. Its binding count is taken from
the code when the slice lands.

### Perturbation (POL-002)

`scripts/perturb-defaults.lisp`:

- The `keymap-root` row already covers the new bindings. Buttons live in the
  same keymap (DEC-114), so it needs no new row.
- `*cursor-theme*` gets a new row, `cursor-theme`, which sets
  `'("Adwaita" . 32)`. Both suites must stay green with a theme set. Tests that
  read the theme bind it (STD-001).

<!-- doctrine:section sec-impact -->
## Code impact

Paths and the change each takes. Layers follow ADR-003: L1 model is pure, L2 wm
holds state, adapters only post, L5 commands are thin.

| Path | Layer | Change |
|---|---|---|
| `src/model/keys.lisp` | L1 | `*buttons*`, `button` struct; `parse-key-string`, `parse-key`, `key-string` accept buttons; `designator-with-modifiers` |
| `src/model/keymap.lisp` | L1 | `keymap-with-cancel-keys` uses `designator-with-modifiers` |
| `src/model/plan.lisp` | L1 | `plan-tiles` (window → rect and visibility, for the swap premise); `plan` gains `area` and `history`, `container-entry` gains `content`; `evaluate` sets them; `plan-current-p`; `hit-tile` |
| `src/model/drag.lisp` (new) | L1 | `drag`, `drag-edge`, `drag-live-p`, `drag-moved`, `drag-wrote`, `resize-edges`, `resize-tree` |
| `src/model/tree.lisp` | L1 | `tree-swap-items` |
| `src/model/geometry.lisp` | L1 | `rect-holds-point-p` (for `hit-tile`) |
| `src/model/side.lisp` | L1 | `opposite-side` (for `resize-edges`) |
| `src/model/chrome.lisp` | L1 | `rect-outline` from `selection-outline`; `swap-outlines`; `desired-chrome` takes `drag` |
| `src/wm/seat.lisp` | L2 | seat slots `pointer-position`, `drag`, `sent-cursor-theme`; `take-focus`, `click-focus` |
| `src/wm/wm.lisp` | L2 | slots `locked-p`, `rendered-cell`; `manage` clears `:ending` slots first, runs `settle-drags` right after `arrange`, and `reconcile-cursor-themes`; `render` records the cell; `wm-desired-chrome` passes the running swap drag, whichever seat holds it |
| `src/wm/drag.lisp` (new) | L2 | `start-drag`, `drag-start-site`, `site-drag`, `move-float`, `drag-step`, `drag-finish`, `settle-drags`, `end-drag` (sends `op_end`, slot `:ending`) |
| `src/wm/cell.lisp` | L2 | `*cursor-theme*` |
| `src/wm/bindings.lisp` | L2 | `*press*`; `run-target` binds it; object creation and destruction dispatch on key or button |
| `src/wm/mode.lisp` | L2 | a committing `leave-mode` forgets the sent focus |
| `src/river/river.lisp` | adapter | `pointer_position`, `op_delta`, `op_release`, `window_interaction`, `session_locked`, `session_unlocked`, `river_pointer_binding_v1.pressed`; shared `post-press` |
| `src/commands/commands.lisp` | L5 | `drag-resize`, `drag-under-pointer`, `swap-last`; focus commands call `take-focus`; three root bindings |
| `src/session/session.lisp` | session | `*cursor-theme*`; `spawn` exports `XCURSOR_THEME`, `XCURSOR_SIZE` |
| `src/packages.lisp` | — | exports for the above |
| `orrery.asd` | — | `drag` files; new test files; the test system's generated `unstable/wlr-virtual-pointer-unstable-v1` protocol |
| `flake.nix` | — | `WAYLAND_PROTOCOL_DIRS` gains `${pkgs.wlr-protocols}/share/wlr-protocols` (last, so existing names keep winning); `dev-tools` gains `pkgs.wlr-protocols`, so jails see it |
| `scripts/perturb-defaults.lisp` | — | `cursor-theme` row |
| `t/fixtures/` | test | virtual pointer client, drag and plan fixtures |
| `t/` | test | unit and headless tests (§ Verification) |

`DEC-011` and `DEC-017` are amended in their records when the slice lands.
PRD-001 §6 is reconciled at `/reconcile`.

### Design-impact notes

- `selection-outline` becomes a caller of `rect-outline`. The same strips
  serve both outlines, with no second outline mechanism.
- `run-target` gains a parameter. `press-binding` is its only caller.
- `press-binding` and the two `pressed` adapters share `post-press`, so the
  xkb and pointer paths stay one path.

<!-- doctrine:section sec-verify -->
## Verification

Most of the behaviour is pure L1, so most tests are unit tests over values.
The headless suite proves the river contract end to end with a real river,
real clients and a virtual pointer. Tests state behaviour (STD-002), bind the
keys and buttons they press, and set the style they measure (STD-001). New
helpers go in `t/fixtures/`, one helper per idea (STD-003).

### New fixtures

- **Virtual pointer** (`t/fixtures/pointer.lisp`): a test client of wlroots'
  `zwlr_virtual_pointer_v1`, which river supports (`InputManager.zig`). It
  offers `pointer-move-to (x y)`, `pointer-press (button)`,
  `pointer-release (button)` and a `drag (button from waypoints)` gesture
  (press, absolute moves through each waypoint, release, each followed by a
  `frame`). The final waypoint's motion, the button release and the frame are
  queued together and sent in **one flush**, a single small write. libwayland
  reads that write and dispatches every complete message in it before its
  event loop next goes idle, and river's manage runs from an idle source. So
  both events land in one manage sequence. This is an inference from
  libwayland's dispatch loop, and the batch assertion below checks it on every
  run. A plain frame is not a fence: wlroots handles motion and button
  separately as each request arrives. The client is generated by the vendored
  cl-wayland-client from the
  pinned `wlr-protocols` XML, which `flake.nix` adds to `WAYLAND_PROTOCOL_DIRS`
  and the jail closure (§ Code impact). A test that loads it from a clean
  shell, with the XDG fallback roots empty, proves the path.
- **Held keyboard** (`t/fixtures/pointer.lisp`): `with-held-modifiers
  ((display "Super") &body body)`. River matches a pointer binding only on a
  seat that has a keyboard, even for a bare button (`Seat.zig`,
  `matchPointerBinding`), so every gesture runs inside it. It launches one
  wtype process asynchronously:
  `-s 100 -M logo -k F12 -s <hold> -k F11 -m logo`. The leading `-s 100` is
  the existing guard against a dropped first key (`gesture`). The test binds
  `Super+F12` to a start probe and `Super+F11` to an end probe, each signalling
  a semaphore. BODY runs once the start probe fires, which proves the keyboard
  is attached and Super is down. The end probe is typed while Super is still
  held, so it marks the end of the hold by the hold itself, not by process
  exit. The fixture fails if the end probe fired before BODY returned, or if
  the start probe never fires within a timeout (a dropped probe fails loudly
  instead of hanging). With no modifiers it holds a keyboard with no modifier
  down, and the probes are bare `F12` and `F11`.
- **Drags** (`t/fixtures/drags.lisp`): builds a `drag` value from a named tree,
  a plan fixture and a point, for unit tests of liveness and the edits.
- **Plans** (`t/fixtures/plans.lisp`, extended): plans with known tile rects,
  including gaps and a hidden entry.

### Unit tests (key cases)

| Area | Test |
|---|---|
| keys | `"Super+MouseLeft"` and `"super+btn_left"` parse to one button, printed `"Super+MouseLeft"` |
| keys | a key and a button with the same code never compare equal; an unknown `Mouse9` signals `invalid-key` |
| reconcile | a keymap mixing keys and buttons diffs to the expected creates and destroys |
| bindings | a button press runs its target with `*press*` bound to the button; a key press binds the key; outside a press it is NIL, and an error inside restores it |
| focus | a focus key landing on the focused window still sends `focus_window` (ISS-007) |
| focus | a passive focus change to the same window sends nothing |
| click | a click in the current cell focuses and sends; in another cell, nothing; during a pending switch, the switch is discarded without commit |
| plan | `plan-current-p` fails for each of a new tree, area or style |
| hit | a point in a tile hits it; a gap or hidden entry hits nothing; on the right or bottom edge the point is outside; overlap goes to focus, then plan order |
| resize | each grid cell picks its edges; the centre picks the nearest; a screen-edge side falls back to the opposite edge; a lone window yields no edges |
| liveness | a focus-history change with tree, area and style unchanged ends the drag, both for a swap (a newly revealed tab) and a resize (a focus-sensitive configured rule that resizes the owner) |
| resize | in an owner with a reserve (a tab bar on its axis), a drag of N pixels moves the divider N pixels: the extent is the content rect |
| resize | the same total delta gives the same tree, from any sequence of steps; a drag past the minimum share and back restores the start tree |
| swap | `tree-swap-items` across containers and between siblings swaps places and keeps weights in place, and leaves the containers' other children untouched; a container swaps like a window; identical or absent items, TREE itself, `:root`, and an item with its own ancestor give the same tree (`eq`); swapping the same pair twice restores the tree |
| swap | a drop on a window marked `closed-p` but still in the plan changes nothing; after reap the survivors keep their order and weights |
| swap | a rule redefined mid-drag (same tree, area, history and style) changes the tiles: `settle-drags` ends the drag; queued ahead of the release in the same batch, the release's `fresh-plan` check refuses the drop |
| resize | a corner drag under a configured reserve that couples the two edges: each step equals the pure function of the start tree and the total delta, and zero delta returns the start tree exactly; no tracking is asserted for the coupled edge |
| chrome | a swap outline on a 5-pixel and a 1-pixel tile is drawn (clamped stroke, then a filled tile); the selection outline on the same tiles draws nothing, as today |
| hit | overlapping visible tiles from a configured rule resolve by the plan's own focus, whatever the live focus |
| session | a drag start is refused while another seat's drag runs |
| swap | `swap-last` swaps with the previous window and keeps focus on the moved window; without a previous window, nothing |
| liveness | `drag-live-p` fails for each row of its table: other cell, replaced tree, area or style changed, locked, window closed or gone |
| session | a start is refused while the slot is `:ending`; `op_delta` with a NIL slot sets `:ending`; `:ending` clears at the next sequence |
| session | the unlock sequence: `session_unlocked`, a stray `op_delta` and a scheduled press leave no start sent |
| chrome | a swap drag yields grabbed and target outlines; the target is absent on a gap and on the grabbed window; a resize drag yields none |
| chrome | a secondary seat's swap drag, with the primary seat idle, yields its outlines |
| chrome | with selection width 0, a swap drag still yields both outlines |
| keymap | a button in `*cancel-keys*` gains a mode's held modifiers, as a key does; keyboard cancellation is unchanged |
| cursor | a changed `*cursor-theme*` is sent once per seat; unchanged, nothing; `spawn`'s env carries the theme only when set |

The session tests drive `manage` with fixture WMs and recorded requests
(`t/fixtures/requests.lisp`). No compositor is involved.

### Headless tests (real river)

Gestures run inside `with-held-modifiers`. They use the real bindings,
`Super+MouseRight` → `drag-resize` and `Super+MouseLeft` → `drag-under-pointer`,
which each test binds itself (STD-001).

The observer (`*observer*`) records `op_delta`, `op_release` and each
`manage_start`. Each gesture's final waypoint changes the outcome. That
waypoint's motion shares a frame with the release, so its delta first
appears in the same manage sequence as `op_release`. Every test asserts this.
A test that ignored the release sequence's delta would see the outcome of the
previous waypoint and fail.

- **Button binding:** binding `Super+MouseLeft` creates a pointer-binding
  object. Rebinding keeps it, and unbinding destroys it. This mirrors
  `bind-creates-binding-object`.
- **Mode-local button:** a mode binds `MouseMiddle` to a probe. Inside the
  mode a press fires the probe. After leaving the mode the binding object is
  destroyed and a press no longer fires it. The compositor-side witness is a
  `MouseMiddle` press over an unfocused window after the exit: it must reach
  `window_interaction` and focus that window. River consumes a click that
  still matches an enabled binding, so this fails when only the destroy
  request is omitted.
- **Click focus:** two foot windows. Clicking the unfocused one focuses it.
- **Drag resize:** two windows side by side. A drag from the left window's
  right third moves to x1, then, in the release frame, to x2. The divider ends
  at about x2, not x1. The delta `x2 - x0` arrives in the `op_release`
  sequence and in no earlier one. By the next sequence the seat's slot is NIL.
  A second drag from a different start then gets its own deltas, measured from
  its own start, which proves river applied the first `op_end`.
- **Drag swap:** three windows A, B, C. A drag from A passes over B (the
  target outline is on B) and ends over C in the release frame. A and C are
  swapped and B is unmoved. Afterwards no swap outline remains.
- **Position assumption:** the seat's `pointer-position` is set when the
  press's work runs (§ The drag session, Assumption).

The lock cases are covered by unit tests only. The headless harness cannot
lock a session.

### Policy runs

POL-001 holds: zero warnings. POL-002: the perturbation run is green with the
new `cursor-theme` row.

