<!-- doctrine:section sec-01 -->
## Overview

This slice gives orrery binding modes. A seat can switch from the root
keymap to another keymap, and the keymap says how the seat gets back.
On top of that mechanism it builds two features: a Super+Tab window
switcher and a passthrough mode.

**Current behaviour.** Every seat always uses `*root-keymap*`
(SL-002 DEC-005). A key bound to a keymap only warns "modes are not
supported yet" (`run-target`, `src/wm/bindings.lisp`, before this slice). Super+Tab runs `focus-last`,
a toggle between the two most recent windows. orrery never asks river
for `river_xkb_bindings_seat_v1`, so it cannot eat unbound keys or watch
modifiers. `end-session` sends `stop` in the same manage sequence that
asked for it.

**Target behaviour.**

- Pressing a key bound to a keymap makes it the seat's active keymap.
  This is a *mode*. The existing reconcile step then gives the seat
  exactly that keymap's binding objects (DEC-052, DEC-053).
- Each keymap has one *exit rule*: one-shot, sticky, or release of named
  modifiers. Every exit returns to root. *Cancel keys* (default Escape and
  Ctrl+g) are injected into every mode (DEC-054).
- A mode eats keys it does not bind, so they do not reach the focused
  window (DEC-056).
- Super+Tab starts a *pending switch*. While Super is held, Tab and
  Shift+Tab step through the seat's focus history, and focus and layout
  preview the candidate. Releasing Super commits; any other exit
  discards (DEC-058).
- Super+Escape enters a passthrough mode in which every other key reaches
  the focused window (DEC-057).
- Stop takes two manage sequences, so no eat request is left armed in
  river after orrery ends (DEC-062). The one exception is a fault in the
  stop-time cancel itself: the stop still completes, and river eats one
  key (§ Stopping).

**Boundary.** Everything stays inside orrery's WM thread and the river
protocol. The new pure decisions live in L1 (`src/model/`), the state and
appliers in L2 (`src/wm/`), and the event handlers in L3
(`src/river/river.lisp`), as ADR-003 requires. ADR-002 holds: a mode
changes only inside a manage sequence, through a message or
`call-in-wm`. Out of scope (slice non-goals): key repeat, drawn overlays,
chords and timeouts, keymap targets with arguments, layout overrides.

**Terms.** The design uses PRD-002's words. It adds six, defined where
they first matter and recorded in PRD-002 at reconcile (DEC-060): *mode*
(a non-root active keymap), *exit rule*, *cancel key*, *pending switch*,
*effective history* and *passthrough mode*. "Eat" keeps river's meaning.

The layers and what each gains:

```mermaid
flowchart TB
  subgraph L3["L3 river handlers (src/river/river.lisp)"]
    H1["xkb binding pressed"]
    H2["bindings-seat ate_unbound_key"]
    H3["bindings-seat modifiers_update"]
  end
  subgraph L2["L2 state and appliers (src/wm/)"]
    S["seat: keymap, switch, modifiers,<br/>watched, known, eating-p, xkb-seat"]
    T["enter-mode / leave-mode"]
    R["reconcile-bindings<br/>reconcile-xkb-seats"]
  end
  subgraph L1["L1 pure decisions (src/model/)"]
    K["keymap options<br/>keymap-with-cancel-keys"]
    M["exit predicates<br/>watched-modifiers<br/>eat-request"]
    W["pending switch<br/>effective-history"]
  end
  H1 & H2 & H3 -- "post a message" --> T
  T --> S
  R --> S
  T --> M & W
  R --> K & M
```

Purpose: who calls whom. Handlers never change seat state directly; they
post a message that runs in the next manage sequence, as `pressed` does
today (SL-002 DEC-009). Reconcile reads the seat and asks L1 what to send.

<!-- doctrine:section sec-02 -->
## Keymaps with mode options

A keymap stays an immutable value (SL-002 DEC-004). It gains the options
that say how it behaves as a mode. The options are ignored while the
keymap is root: root has no exit rule, no cancel keys and eats nothing
(DEC-054).

**L1, `src/model/keymap.lisp`.**

```lisp
(defstruct (keymap (:constructor %make-keymap
                       (entries &key (exit :one-shot) (held 0)
                                     (cancel-p t) (eats-p t))))
  (entries '() :type list :read-only t)
  (exit :one-shot :type (member :one-shot :sticky :release) :read-only t)
  (held 0 :type (unsigned-byte 32) :read-only t)  ; modifier bits; nonzero iff :release
  (cancel-p t :read-only t)                       ; cancel keys are injected
  (eats-p t :read-only t))                        ; unbound keys are eaten
```

- `keymap-bind` and `keymap-unbind` keep the options. They build the new
  value with `copy-keymap`-style construction, so `bind` into a mode at
  the REPL does not reset its exit rule.
- `(parse-exit-rule designator)` → `(values exit held)`. Designators:
  `:one-shot`, `:sticky`, `(:release "Super" …)`. Modifier names resolve
  with `modifier-bits`. Anything else signals an error naming the
  designator, before anything changes (as invalid keys do, DEC-013).
- `(keymap-with-cancel-keys keymap cancel-keys target)` → the keymap a
  mode actually binds. Each cancel key, with `held` ORed into its
  modifiers, is bound to TARGET unless KEYMAP binds that key already.
  When `cancel-p` is false it returns KEYMAP. In an on-release keymap
  for Super, Escape becomes Super+Escape, because river matches
  modifiers exactly (DEC-054).

**L2, the effective keymap.** One function decides which keys a seat
holds and what a press of each does, so reconcile and dispatch cannot
disagree:

```lisp
(defvar *cancel-keys* (list (parse-key "Escape") (parse-key "Ctrl+g"))
  "Keys injected into every mode that does not opt out; each leaves the mode.")

(defun seat-mode-keymap (seat)
  "The keymap value of SEAT's mode, or NIL at root or once removed.")

(defun seat-active-keymap (seat)
  "The keymap SEAT's keys are looked up in now: the root keymap at root,
the mode keymap with cancel keys injected in a mode, the empty keymap once
removed.")
```

The injected target is `leave-keymap` (§ Mode transitions).
`*cancel-keys*` holds parsed keys, not strings: reconcile runs inside a
manage sequence, and an unparseable cancel key there would break every
mode's escape route. A unit test binds it with `let`. A headless test
cannot: the WM runs on its own thread, which sees the global value, not
the test's binding. It sets the global and restores it (§ Verification).

`reconcile-bindings` uses `(keymap-keys (seat-active-keymap seat))`
where it now reads the seat's keymap directly. `press-binding` uses
`keymap-lookup` on the same value.

**L4, `defkeymap` syntax (`src/session/keymaps.lisp`).** The name may carry options, in the
style of `defstruct`. A bare name keeps today's meaning, with default
options:

```lisp
(defkeymap *root-keymap* ...)                       ; options ignored at root
(defkeymap (*resize-keymap* :exit :sticky)
  ("Left" grow-left) ("Right" grow-right))
(defkeymap (*switcher-keymap* :exit (:release "Super"))
  ("Super+Tab" switch-next) ("Super+Shift+Tab" switch-previous))
(defkeymap (*passthrough-keymap* :exit :sticky :cancel nil :eat nil)
  ("Super+Escape" leave-keymap))
```

`:exit` is taken literally when it is a `(:release NAME...)` list, as in the
switcher above; any other form is evaluated. Either way it is parsed with
`parse-exit-rule`. `:cancel` and `:eat` are evaluated. All of it happens before
anything changes, as keys are.

**Defaults.** A keymap without `:exit` is one-shot. A prefix key is the
common case, and Emacs and StumpWM treat a prefix keymap the same way.
Cancel injection and eating default on (DEC-054, DEC-056).

Example values:

| defkeymap options | exit | held | cancel-p | eats-p | keys a seat holds in the mode |
|---|---|---|---|---|---|
| none | `:one-shot` | 0 | t | t | own keys, Escape, Ctrl+g |
| `:exit :sticky` | `:sticky` | 0 | t | t | own keys, Escape, Ctrl+g |
| `:exit (:release "Super")` | `:release` | 64 | t | t | own keys, Super+Escape, Super+Ctrl+g |
| `:exit :sticky :cancel nil :eat nil` | `:sticky` | 0 | nil | nil | own keys only |

<!-- doctrine:section sec-03 -->
## Mode transitions

A seat's mode is its existing active-keymap symbol (DEC-053). Root is
`*root-keymap*`; any other symbol is a mode. Entering a keymap replaces
the mode, from root or from another mode. Every exit sets it back to
root. There is no stack.

**State on the seat (L2, `src/wm/seat.lisp`).** New slots, all owned by
the WM thread:

| slot | holds | written by |
|---|---|---|
| `keymap` (exists) | active keymap symbol; NIL once removed | `enter-mode`, `leave-mode`, seat removal |
| `switch` | the pending switch, or NIL (§ The switcher) | `enter-mode`, `leave-mode`, seat removal |
| `modifiers` | last `new` bits from `modifiers_update`; starts 0 | the modifiers message |
| `watched` | the mask last sent with `modifiers_watch`; starts 0 | `reconcile-xkb-seats` |
| `known` | the bits whose state `modifiers` can vouch for; starts 0 | the modifiers message; `reconcile-xkb-seats` |
| `eating-p` | whether the last eat request sent was `ensure` | `reconcile-xkb-seats` |
| `xkb-seat` | the `river_xkb_bindings_seat_v1` proxy, or NIL | `reconcile-xkb-seats`, `reap-removed-seats` |

**The two transitions (L2, new `src/wm/mode.lisp`).**

```lisp
(defun enter-mode (seat keymap-symbol &optional switch)
  "Make KEYMAP-SYMBOL SEAT's mode. Signal an error, changing nothing, when
KEYMAP-SYMBOL is not a symbol whose value is a keymap. A pending switch is
discarded first; SWITCH, when given, becomes the new one. *ROOT-KEYMAP* is
an exit: SEAT leaves its mode, discarding, and SWITCH is ignored. When the new
mode exits on release of modifiers SEAT knows are up, leave at once,
committing. Does nothing once SEAT is removed.")

(defun leave-mode (seat &key commit)
  "Return SEAT to root. With COMMIT, store SEAT's effective history;
otherwise drop the pending switch. Does nothing when SEAT has no mode: at
root, or once removed.")
```

Every way out of a mode calls `leave-mode`, so the pending switch is
settled in one place (DEC-058). Only release passes `:commit t`.

`enter-mode` validates first (`target-kind` is `:keymap`) because the
seat's symbol is read by every later reconcile and press. An invalid
symbol stored there would make each manage sequence fail and take away
the cancel keys. A key binding's keymap target passes by construction;
the check guards `enter-keymap` at the REPL. A rejected entry leaves the
mode and any pending switch as they were.

**The decisions (L1, new `src/model/mode.lisp`).** Each takes the mode
keymap value, or NIL for root, so root needs no special case:

```lisp
(defun leaves-on-command-p (mode-keymap))  ; one-shot: leave before the target runs
(defun leaves-on-unbound-p (mode-keymap))  ; one-shot: leave on ate_unbound_key
(defun released-p (mode-keymap modifiers known)
  "True when MODE-KEYMAP exits on release, every held modifier is in
KNOWN, and one of them is up in MODIFIERS.")
```

**What orrery knows about modifiers.** A watch is a subscription, not a
sample: river sends no snapshot when it starts (river 0.5.2 `KeyboardGroup.zig:433-440`).
Each `modifiers_update` is a sample: its `new` carries every modifier bit
as it is at that moment. A bit stays true to the sample while it is
watched, because river reports its next change. So:

- a `modifiers_update` sets `known` to the mask watched then;
- a changed watch narrows `known` to the bits that stay watched. A bit
  that is dropped and later watched again stays unknown until the next
  update.

An unknown bit is neither up nor down. `released-p` needs every held
modifier known, so an on-release mode whose modifier is unknown stays,
and leaves by its release (once watched, the next change is reported) or
by a cancel key (DEC-055).

| case | `known` has Super? | entering a Super-release mode |
|---|---|---|
| startup, no update yet | no | stays; the release is reported once watched |
| Super watched since root, update said down | yes, down | stays |
| Super watched, update said up | yes, up | leaves at once, committing |
| Super dropped by a sticky mode, released, watched again in root | no | stays; leaves by a cancel key (an update arrives only on the next change) |

**Events and what they do.** One row per path into or out of a mode.
The press rows run as the message that `pressed` posts today; the river
rows run as messages their handlers post (§ The bindings-seat).

| event | at root | in a mode |
|---|---|---|
| press, target is a keymap | `enter-mode` | one-shot: leave, then enter; otherwise enter (replaces) |
| press, target is a command | run it | one-shot: `leave-mode`, then run it; otherwise run it |
| press of a cancel key | — (not bound) | the injected `leave-keymap` runs: `leave-mode` |
| `ate_unbound_key` | — (not armed) | one-shot: `leave-mode`; otherwise stay |
| `modifiers_update` with new bits | record bits | record bits; if `released-p`: `leave-mode :commit t` |
| `enter-keymap` / `leave-keymap` commands | enter / nothing | enter (replaces) / leave |
| seat removed (river) | keymap NIL | keymap NIL, switch dropped |
| `end-session` | — | `leave-mode` (§ Stopping) |

A one-shot mode leaves *before* its command runs, so the command may enter
another mode (DEC-054). A cancel key is bound in the mode, so it is a
command press, not an unbound key, and is never eaten.

```mermaid
stateDiagram-v2
  [*] --> Root
  Root --> Mode: press of a keymap target / enter-keymap / a command that enters
  Mode --> Mode: press of another keymap target (replace)
  Mode --> Root: one-shot: any command, or an unbound key
  Mode --> Root: cancel key / leave-keymap
  Mode --> Root: release of held modifiers (commits a pending switch)
  Mode --> Root: end-session
  Root --> Removed: seat removed
  Mode --> Removed: seat removed (switch dropped)
  Removed --> [*]
```

Purpose: every path into and out of a mode. All exits land on Root, and
only the release edge commits.

**Dispatch (L2, `src/wm/bindings.lisp`).** `press-binding` keeps
resolving the target at press time, from `seat-active-keymap`.
`run-target` loses its KEY argument, which served only the warning, and
becomes:

```lisp
(defun run-target (seat target)
  (unless (seat-removed-p seat)
    (when (leaves-on-command-p (seat-mode-keymap seat))
      (leave-mode seat))
    (ecase (target-kind target)
      (:keymap (enter-mode seat target))
      (:command (let ((*seat* seat)) (funcall target))))))
```

The one-shot check reads the seat's mode when the message runs. River
does not let a second key overtake the first: after a bound press it
holds further input until the manage sequence is over
(§ The bindings-seat, *River holds input*).

**Commands (L2, `src/wm/mode.lisp`).** Commands are WM-thread functions,
called at the REPL through `call-in-wm` like every other command:

```lisp
(defun enter-keymap (keymap-symbol)
  "Make KEYMAP-SYMBOL the current seat's mode.")
(defun leave-keymap ()
  "Return the current seat to root, discarding a pending switch.")
```

`enter-keymap` takes an argument, so a key binds a keymap target instead
(DEC-004); it exists for the REPL and for commands. `leave-keymap` is the
injected cancel target and passthrough's exit key. DEC-053 named these
two and said they act through `call-in-wm`; they need no wrapper,
because `call-in-wm` on the WM thread just calls its function.

<!-- doctrine:section sec-04 -->
## The bindings-seat: eating and modifier watching

Eating unbound keys and seeing modifier releases both need one river
object per seat, `river_xkb_bindings_seat_v1` (here *the bindings-seat*).
orrery does not ask for it today.

**Lifecycle (DEC-055).**

- *Create.* A new reconcile step, `reconcile-xkb-seats`, sends `get_seat`
  for each live seat whose `xkb-seat` is NIL. That is the first manage
  sequence after river announces the seat. Nothing else creates one: a
  second `get_seat` on a live seat is a protocol error that kills the
  connection (research Q2).
- *Destroy.* `reap-removed-seats` destroys a removed seat's bindings-seat
  just before the seat proxy, keeping "bindings first, seat proxy last"
  (SL-002 DEC-007). river has already made it inert, and `destroy` is the
  only request it honours then. No cancel is sent: the eat flag lives on
  river's seat, which is going away.
- Both run inside the stop guard in `manage` (ISS-005).

**The reconcile step (L2, `src/wm/bindings.lisp`).** It runs right after
`reconcile-bindings`, so it sees the mode that this sequence's messages
left:

```lisp
(defun reconcile-xkb-seats (wm)
  "For each live seat of WM: make its bindings-seat if it has none, send
modifiers_watch when the derived mask changed, and send the eat request
EAT-REQUEST asks for.")
```

The manage order becomes:

```
mailbox → [leave-for-stop, when a stop is requested] → reap closed windows
        → adopt → reconcile-bindings → reconcile-xkb-seats
        → reap removed seats → arrange → send-focus
```

§ Stopping gives the whole two-sequence stop; `leave-for-stop` runs before
every ordinary step so none can hold up the cancel.

**Eating (DEC-056).** The pure decision (L1, `src/model/mode.lisp`):

```lisp
(defun eat-request (eats-p armed-p)
  "What to send: :ensure when the mode eats (every sequence), :cancel when
it does not but the last request was ensure, else NIL.")
```

`eats-p` is true when the seat has a mode keymap whose `eats-p` is set.
`armed-p` is the seat's `eating-p`. Sending `ensure_next_key_eaten` in
every sequence re-arms after any key: river disarms on every non-modifier
press, bound or unbound (research Q4). The request takes effect at
`manage_finish`, and the last one in a sequence wins. A mode that ends
sends `cancel_ensure_next_key_eaten` in the same sequence that destroys
its bindings.

**Watching modifiers (DEC-055, DEC-061).** The mask is derived each
sequence, and `modifiers_watch` is sent only when it changes:

```lisp
(defun watched-modifiers (mode-keymap active-keymap)
  "The HELD bits of MODE-KEYMAP when it exits on release, ORed with the
HELD bits of every on-release keymap that a binding of ACTIVE-KEYMAP
enters.")

(defun entered-keymap (command)
  "The keymap symbol COMMAND declares it enters, or NIL. A trait stored on
the command's symbol, as rule traits are (PRD-002).")
(defun (setf entered-keymap) (keymap-symbol command))
```

A binding *enters* a keymap when its target is a keymap, or a command
whose `entered-keymap` trait names one. In root, Super+Tab is bound to
`switch-window`, which declares `*switcher-keymap*`. So Super is watched
before the switcher is entered, and a fast Super+Tab tap is seen.
Watching only these modifiers keeps Shift and Ctrl from starting a manage
sequence, which re-proposes every window's size (DEC-055).

**Handlers (L3, `src/river/river.lisp`).** Each finds its seat and posts a
message, as `pressed` does:

```lisp
(defmethod river-xkb-bindings-seat-v1-ate-unbound-key ((proxy river-xkb-bindings-seat-v1))
  ;; posts (lambda () (unbound-key seat))
  )
(defmethod river-xkb-bindings-seat-v1-modifiers-update ((proxy river-xkb-bindings-seat-v1) old new)
  ;; posts (lambda () (modifiers-changed seat new))
  )
```

`unbound-key` and `modifiers-changed` (L2, `src/wm/mode.lisp`) do what the
event table in § Mode transitions says; `modifiers-changed` also sets
`known` to the seat's `watched`. `reconcile-xkb-seats` narrows `known`
with `logand` when it sends a new mask. Posting keeps river's event order.
At manage start river sends the bindings-seat's `ate_unbound_key` and
`modifiers_update` before any binding's `pressed`: `Seat.manageStart`
calls the bindings-seat's `manageStart` (river 0.5.2 `Seat.zig:807`,
`XkbBindingsSeat.zig:102-118`) before its `pressed` loop
(`Seat.zig:940-969`). River also holds input between sequences (below),
so a modifier change and a press rarely share one; if they do, the seat
records the modifiers before the press runs. river sends at most one
`modifiers_update` per sequence.

A prefix key, end to end:

```mermaid
sequenceDiagram
  participant K as keyboard
  participant R as river
  participant O as orrery (WM thread)
  K->>R: Super+x (bound in root to *prefix-keymap*)
  R->>O: pressed, manage_start
  O->>O: message: enter-mode *prefix-keymap*
  O->>R: reconcile: destroy root keys, create prefix keys + Escape, Ctrl+g
  O->>R: ensure_next_key_eaten, manage_finish
  K->>R: q (unbound in the prefix)
  R-->>K: q eaten, never reaches the window
  R->>O: ate_unbound_key, manage_start
  O->>O: message: unbound-key → leave-mode (one-shot)
  O->>R: reconcile: destroy prefix keys, create root keys
  O->>R: cancel_ensure_next_key_eaten, manage_finish
```

Purpose: the order of requests around one mode. The eat flag is armed and
cancelled in the same sequences that create and destroy the mode's
bindings.

**River holds input while a manage sequence is pending.** River queues
keyboard events per seat and processes them only while no manage sequence
is due (river 0.5.2 `Seat.zig:479-505`). A bound press schedules one
(`XkbBinding.zig:138-145`), and so do a watched modifier change and an
eaten key (`KeyboardGroup.zig:354-357, 433-440`, river 0.5.2). So the key after a mode
key is processed only once that sequence has finished: the mode's
bindings exist and eating is armed. No key slips past a mode change, and
a fast Super+Tab tap arrives as three sequences, not one. Research X1
assumed otherwise; DEC-056 carries a note withdrawing that consequence.

**Boundary conditions.**

- An unknown modifier (§ Mode transitions) keeps an on-release mode until
  release or cancel. This happens at startup, or after a mode drops the
  bit from the watch.
- A command that enters an on-release keymap without declaring the trait
  gets no early watch. The trait's docstring says so (DEC-061).
- **One keyboard group per seat.** River gives each virtual keyboard, and
  each physical keyboard with its own configuration, its own keyboard
  group with its own modifier state (`Keyboard.zig:110-129`).
  `modifiers_update` does not say which group changed. orrery treats the
  last update as the seat's state. With Super held on one keyboard,
  pressing and releasing Super on another commits the switch. The
  switcher supports one keyboard group holding the modifier; this is
  documented, not detected.

<!-- doctrine:section sec-05 -->
## The switcher

Hold Super and press Tab to step back through the seat's focus history;
Shift+Tab steps forward. Focus and layout follow the candidate as you
step. Releasing Super commits; a cancel key discards (DEC-058, IMP-006's
worked example).

**The pending switch (L1, new `src/model/switch.lisp`).** A *pending
switch* is a snapshot of the seat's focus history, taken when the switch
starts, and a position in it. The window at the position is the
*candidate*. The snapshot fixes only the order of candidates; it is never
written back.

```lisp
(defstruct (pending-switch (:constructor %make-pending-switch (snapshot position)))
  (snapshot '() :type list :read-only t)
  (position 1 :type (integer 0) :read-only t))

(defun start-switch (history)
  "A pending switch over HISTORY at position 1, the previous window; NIL
with fewer than two windows.")
(defun switch-step (switch direction)
  "SWITCH moved one place, :next (older) or :previous, wrapping over the
snapshot.")
(defun switch-candidate (switch) "The window at SWITCH's position.")
(defun switch-forget (switch window)
  "SWITCH without WINDOW. The position follows its candidate; if WINDOW was
the candidate, the next window takes its place, wrapping. NIL once the
snapshot is empty.")
(defun effective-history (history switch)
  "HISTORY with SWITCH's candidate raised; HISTORY itself when SWITCH is
NIL.")
```

**The effective history.** While a switch is pending, a seat's focus
history *reads as* its effective history: the live stored history with
the candidate raised. `seat-focus-history` returns
`(effective-history stored switch)`. Every reader follows the candidate
with no change of its own: `seat-focus`, `send-focus`, the plan inputs
and so the active child of each container (ADR-004 §5). Writers keep
writing the stored history.

The effective history is built from the *live* stored history, not the
snapshot. A window adopted during the switch is raised in the stored
history by `adopt-window` (`src/wm/wm.lisp`). On commit it stays,
second after the candidate, instead of being erased by a stale snapshot
(Codex warm-up 3).

**Commit and discard.** `leave-mode` settles the switch, as § Mode
transitions says. With `:commit t` (release) it stores the effective
history. Any other exit stores nothing. Either way the switch becomes NIL.
A closing window leaves the snapshot too: `forget-window` also applies
`switch-forget` to the seat's switch.

**Hidden tabs.** The plan is evaluated from the primary seat's history
(`plan-inputs`, `src/wm/wm.lisp`). So on the primary seat the
preview reveals a candidate in a hidden tab. A secondary seat's preview
moves that seat's focus only (Codex warm-up 4). This slice does not
change which seat the plan follows.

**Commands and keymap (L5, `src/commands/commands.lisp`).**

```lisp
(defun switch-window ()
  "Start a pending switch on the current seat at its previous window, and
enter *switcher-keymap*. Does nothing with fewer than two windows.")
(setf (entered-keymap 'switch-window) '*switcher-keymap*)

(defun switch-next () "Move the current seat's pending switch to the next older window.")
(defun switch-previous () "Move it back towards the newest window.")

(defkeymap (*switcher-keymap* :exit (:release "Super"))
  ("Super+Tab" switch-next)
  ("Super+Shift+Tab" switch-previous))
```

`switch-next` and `switch-previous` call an L2 helper,
`(step-switch seat direction)`, which replaces the seat's switch with
`switch-step`'s result. They do nothing without a pending switch. The
injected cancel keys in this keymap are Super+Escape and Super+Ctrl+g.
Root binds Super+Tab to `switch-window`. Super+Tab is bound in both
keymaps, so its river object survives the switch (SL-002 DEC-003) and
each press reads its target from the active keymap. `focus-last` stays
as a command but is no longer bound by default.

The gesture with three windows, most recent first A, B, C:

```mermaid
sequenceDiagram
  participant U as user
  participant S as seat
  U->>S: Super down (watched since root, DEC-061)
  U->>S: Tab → switch-window
  Note over S: snapshot (A B C), position 1<br/>effective (B A C): focus and plan show B
  U->>S: Tab → switch-next
  Note over S: position 2: effective (C A B)
  U->>S: Super up → modifiers_update → released-p
  Note over S: leave-mode :commit t<br/>stored history becomes (C A B)
```

Purpose: what the user sees at each step. With a cancel key instead of
the release, `leave-mode` drops the switch and the stored (A B C) shows
again: focus returns to A.

**Fast tap.** River holds input while a sequence is pending
(§ The bindings-seat), so Super down, Tab and Super up arrive in three
sequences: Super is recorded down, Tab enters the switcher at position
1, and the release commits. The result is a toggle to the previous
window, as `focus-last` gives today (DEC-055, DEC-058). Should a release
and a press ever arrive in one sequence, the release message runs first
(river sends `modifiers_update` before `pressed`), `enter-mode` sees
`released-p`, and commits at once: the same result.

<!-- doctrine:section sec-06 -->
## Passthrough mode and the defaults

**Passthrough mode (DEC-057).** A *passthrough mode* lets every key reach
the focused window, so an application can use keys orrery binds (a nested
compositor, a VM, a game). It is an ordinary keymap with options; the mode
logic has no special case for it:

```lisp
(defkeymap (*passthrough-keymap* :exit :sticky :cancel nil :eat nil)
  ("Super+Escape" leave-keymap))
```

In passthrough the seat holds one binding object, Super+Escape. Every
root binding object is destroyed by reconcile, so those keys reach the
window. Nothing is eaten, and there are no cancel keys, so Escape and
Ctrl+g reach the window too. Only Super+Escape leaves.

Super+Escape is also the switcher's injected cancel, but only inside the
switcher keymap. A key is looked up in the active keymap only, so the two
never meet.

**Root defaults (`src/commands/commands.lisp`).** Two root bindings change:

| key | before | after |
|---|---|---|
| Super+Tab | `focus-last` (placeholder) | `switch-window` |
| Super+Escape | unbound | `*passthrough-keymap*` |

`*switcher-keymap*` and `*passthrough-keymap*` are defined before
`*root-keymap*` in the same file. They are defaults like the root
keymap: the user may rebind or redefine them. No test reads them
(§ Verification).

<!-- doctrine:section sec-07 -->
## Stopping

**The problem.** An eat request lives on river's seat, not on orrery's
objects. If orrery stops while a mode has eating armed, the next window
manager's first key is eaten. A cancel sent in the same manage sequence as
`stop` is lost: river handles `stop` by making every seat inert before
`manage_finish`, which drops the bindings-seat's buffered requests (river
0.5.2 `WindowManager.zig:137-170`; Codex warm-up 2).

**The rule (DEC-062).** Every stop takes two manage sequences. The first
returns every seat to root and sends the cancel where eating was armed;
the cancel lands at that sequence's `manage_finish`. The second sends
`stop` and nothing after it (ISS-005).

The cancel must not depend on the ordinary steps. A step before
`reconcile-xkb-seats` can fail: `inject-keymap-failure` (`t/headless.lisp`) makes
`reconcile-bindings` fail on purpose, and river.lisp's `skip-event`
restart still sends `manage_finish`. If the cancel waited behind that
step, the sequence would finish without it and the next would stop with
eating armed. So the first stop sequence leaves every mode and cancels
eating *before* any ordinary step, then asks for the second.

**State (L2, `src/wm/wm.lisp`).** The boolean `stopping-p` becomes a
phase:

| `stopping` | meaning |
|---|---|
| NIL | running |
| `:requested` | `end-session` has run; modes are not yet left |
| `:leaving` | modes left and cancels sent (or attempted); the next sequence stops |
| `:stopped` | `stop` has been sent; nothing more is sent |

```lisp
(defun end-session (wm)
  "Ask to end window management: mark WM :requested. MANAGE does the rest
over two sequences. A second call changes nothing."
  (unless (wm-stopping wm)
    (setf (wm-stopping wm) :requested)))

(defun leave-for-stop (wm)
  "Return every live seat to root and send the eat cancel each needs. An
error in either is reported as a warning. Then mark WM :leaving and request
the sequence that stops."
  (run-contained (list (lambda () (leave-every-mode wm))
                       (lambda () (cancel-eating wm))))
  (setf (wm-stopping wm) :leaving)
  (river-window-manager-v1-manage-dirty (wm-manager wm)))

(defun manage (wm)
  (let ((phase (wm-stopping wm)))          ; as it was before this sequence
    (run-contained (take-all (wm-mailbox wm)))
    (case phase
      (:leaving
       (river-window-manager-v1-stop (wm-manager wm))
       (setf (wm-stopping wm) :stopped))
      (:stopped)
      (t                                   ; NIL or :requested
       (when (eq (wm-stopping wm) :requested)
         (leave-for-stop wm))
       (reap-closed-windows wm) (adopt-new-windows wm)
       (reconcile-bindings wm) (reconcile-xkb-seats wm)
       (reap-removed-seats wm) (arrange wm) (send-focus wm)))))
```

`cancel-eating` (`src/wm/bindings.lisp`, beside the applier) calls
`(apply-xkb-state seat (seat-watched seat) nil)` for each live seat whose
`eating-p` is set. The applier writes `eating-p` before it sends
`cancel_ensure_next_key_eaten`, so a failed send is not tried again; a
caller must not clear the flag itself, or the applier sees no change and
sends nothing. Each seat is contained on its own (`run-contained`), so one
failed send cannot leave another armed seat to wait behind the ordinary
steps. Later in the sequence `reconcile-xkb-seats` sees every seat at root
and not eating, and sends no eat request; it may still send
`modifiers_watch` 0 for a seat that was in an on-release mode.

`leave-for-stop` runs after the whole mailbox, so a message later in the
same mailbox that entered a mode is undone too. In the stopping sequence
a message may still change a mode, but no reconcile runs, so nothing
reaches river.

**If the cancel itself fails.** The stop goes ahead (user,
2026-12-04). `leave-for-stop` contains the error with `run-contained`,
the helper that already contains failing mailbox items. It reports the
error as a warning and does not pass it on. The error must not reach
river.lisp's `skip-event` restart: with nobody to pick that restart, the
WM thread would wait in the debugger and the stop would never arrive.
The cost is bounded: if a seat had eating armed, river eats the next
non-modifier key once. Refusing to stop would turn the same bug into a
stop that never succeeds, and killing orrery to get out would leave the
flag armed anyway. This path needs a fault in `leave-every-mode` or
`cancel-eating` themselves; a failure in any ordinary step can no longer
skip the cancel.

The ordinary steps still run after a contained failure. If
`leave-every-mode` failed for a seat, that seat is still in its eating
mode, so `reconcile-xkb-seats` re-arms eating later in the same
sequence. The outcome is the same bounded cost: one key eaten once.

`run-contained` lives in `src/model/mailbox.lisp`. Its warning says
"mailbox item ~S failed"; it becomes "~S failed", since it now contains
more than mailbox items.

`manage_dirty` during a manage sequence starts another one when the
current one finishes (river 0.5.2
`river-window-management-v1.xml:199-204`). `stop` from a REPL thread
already reaches `end-session` through `call-in-wm`, and a command calls
it on the WM thread; neither caller changes.

```mermaid
sequenceDiagram
  participant O as orrery
  participant R as river
  R->>O: manage_start (n)
  O->>O: message: end-session → :requested
  O->>O: leave-for-stop: leave every mode
  O->>R: cancel_ensure_next_key_eaten, manage_dirty
  O->>R: ordinary steps (reconcile: root keys), manage_finish (cancel applied)
  R->>O: manage_start (n+1)
  O->>R: stop, manage_finish
  R->>O: finished
```

Purpose: why the cancel survives. It is sent before any ordinary step
and applied at sequence *n*'s `manage_finish`, before `stop` makes the
seats inert in *n+1*.

**Who else reads the flag.** Only `end-session` and `manage` read
`stopping-p` before this slice (`src/wm/wm.lisp`). The rename touches nothing
else.

<!-- doctrine:section sec-08 -->
## Verification

Most of this slice is pure decisions, so most of its tests are tables in
L1. River is needed only for the protocol objects, eating, modifier
release and stop (DEC-059).

**Rule: no test depends on the default config** (user, DEC-059 note;
IMP-036). Every test below builds its own keymaps and commands. Unit
tests bind `*cancel-keys*` with `let`. Headless tests cannot, because
the WM thread sees only the global value. They use a fixture,
`with-saved-values`, which generalises `with-saved-root-keymap`: it sets
named globals and restores them after orrery has stopped. Their cancel
key is a non-default key (F12), so a pass cannot come from the shipped
setting. None reads `*root-keymap*`,
`*switcher-keymap*` or `*passthrough-keymap*` as shipped. The one
exception is code, not config: a test that `switch-window` declares the
keymap it enters (DEC-061).

**L1 tables (unit).**

| file | cases |
|---|---|
| `t/keymap.lisp` | `bind`/`unbind` keep every option; `parse-exit-rule` for `:one-shot`, `:sticky`, `(:release "Super")`, `(:release "Super" "Alt")` and the refusals (unknown modifier, unknown keyword, empty release list); `keymap-with-cancel-keys`: keys injected, held bits ORed in, the mode's own binding of a cancel key kept, `cancel-p` NIL injects nothing |
| `t/mode.lisp` (new) | `leaves-on-command-p` and `leaves-on-unbound-p` per exit rule and for root (NIL); `released-p` per exit rule × held up/down × known/unknown; `watched-modifiers` from a keymap target, from a test command with the trait, from a function target (none), and in root; `eat-request` over its four inputs |
| `t/switch.lisp` (new) | `start-switch` with 0, 1, 2 and 3 windows; `switch-step` both ways with wrap; `switch-forget` of a window before the position, of the candidate, after it, and of the last one; `effective-history` with NIL, and with a window adopted mid-switch kept second |

**L2 on hand-built seats (unit, `t/seat.lisp` style).** No compositor;
seats and binding proxies are made by the existing fixtures
(`seat-holding`, `fresh-binding-proxy`, `make-test-wm`).

- *a keymap target enters its mode* — replaces
  `press-of-keymap-target-warns-and-runs-nothing` (`t/seat.lisp`).
- *a one-shot mode leaves before its command runs* — the command sees root
  and may enter another mode.
- *a sticky mode stays after a command*.
- *seat-active-keymap injects cancel keys in a mode, not at root*.
- *an unbound key ends a one-shot mode, not a sticky one*.
- *modifier release ends an on-release mode and commits the switch*.
- *a cancel key and leave-keymap discard the switch*.
- *entering an on-release mode whose known modifier is up leaves at
  once*; *an unknown one stays*.
- *`known`*: startup (nothing known); an update makes the watched bits
  known; dropping a bit from the watch and adding it back leaves it
  unknown, so a stale "down" cannot hold a mode (the four rows of the
  table in § Mode transitions).
- *fast tap as one batch*: a modifiers message reporting Super up and a
  press of the entry command posted to one mailbox commit at once. This
  drives the co-delivered path directly; river's input holding makes it
  rare in practice.
- *enter-keymap with a symbol that is not a keymap signals and changes
  nothing*: the mode and a pending switch survive, at a live seat in a
  mode and at root.
- *preview while pending*: on a test WM with an output and a tabbed
  container whose second window is hidden, a pending switch to that
  window makes the fresh plan show it and `seat-focus` return it, while
  the stored history is unchanged. A mutant that applies the effective
  history only on commit fails this test.
- *seat removal drops a pending switch*.
- *forget-window removes a closing window from the switch*.
- *leave-every-mode returns each live seat to root*; *cancel-eating sends
  a cancel only for seats with eating armed*.
- *switch-window declares *switcher-keymap** (DEC-061).

**Headless river (integration, new `t/modes.lisp`).** One wtype run per
gesture. A new helper `gesture` takes steps, `(:hold "Super")`,
`(:key "Tab")`, `(:release "Super")`, and maps them to wtype's `-M`,
`-k` and `-m`, keeping the leading `-s 100`. It needs no pauses between
steps: river holds each step until the manage sequence the previous one
started is over (§ The bindings-seat). `press` becomes a one-key gesture,
so there is one place that builds wtype arguments. Every gesture is one
wtype run, so one keyboard group (§ The bindings-seat, boundary
conditions).

| test | shows | negative control |
|---|---|---|
| prefix key | a command bound in a one-shot mode runs, and the next key goes to the window | the key typed after the mode's command reaches the window |
| cancel by two test cancel keys (F12, Ctrl+F12) | the seat is back at root | a root-bound test key runs afterwards |
| eating | an unbound key in a mode does not reach the recording window | a bound key in the same mode runs (guards against wtype's dropped first key, SL-002 review) |
| switcher commit | Super, Tab, Tab, release → the third window in history has focus and is stored first | one Tab gives the second window |
| switcher cancel | Super, Tab, the test cancel key (Super+F12), release → focus unchanged | the commit case above |
| passthrough | a root-bound test key does not fire; text reaches the window; the toggle key leaves | the same key fires at root |
| stop while eating | enter an eating mode, stop without typing; start a second orrery on the same river; type into a fresh recording window; the text arrives | without the two-phase stop the first key is eaten |
| stop while eating, ordinary step failing | as above, with `reconcile-bindings` made to fail during the stop (the `inject-keymap-failure` fixture, `t/headless.lisp`) and errors skipped; the text still arrives | with the cancel behind reconcile, the first key is eaten |
| stop with the cancel failing | enter a sticky eating test mode (it watches no modifiers); in one WM call, replace the seat's bindings-seat proxy with a stand-in that is not a proxy (`(make-symbol "NOT-A-PROXY")`, as `inject-keymap-failure` does for keymaps) and call `end-session`. Not NIL: NIL means "not yet created", and `reconcile-xkb-seats` would send a second `get_seat`, which kills the connection (research Q2). The cancel send fails. River's `finished` event arrives (the headless observer records it, as it counts manage sequences, `t/headless.lisp`), so the stop was graceful, not a disconnect; and `skipped-errors` (`t/headless.lisp`) is empty: no error reached `skip-event` | with `leave-for-stop` passing the error on, `skipped-errors` holds it and `finished` does not arrive |

The first run also confirms that `wtype -m` yields `modifiers_update`
(ASM-001). The test commands and
keymaps are the switcher's and passthrough's shapes, built in the test:
an entry command with the trait, an on-release keymap, and a sticky
keymap with no cancel keys and no eating.

**Restarting orrery inside one river.** The harness already does it:
`keymap-survives-restart` (`t/bindings.lisp`) nests two
`with-orrery` blocks in one `with-headless-river`. The stop test needs a
recording window and so `*session-directory*`. `call-with-session`
splits into its river, orrery and directory parts, so a test can hold the
directory across two orrery runs.

**Tests this slice breaks, and their fix.** Changing Super+Tab breaks two
tests that read the shipped root keymap: `default-keys`
(`t/bindings.lisp`) and the key count in `t/commands.lisp` (now
`default-table-names-commands`).
Under the rule above they were written wrong. They are rewritten here to
bind their own keys; the rest of IMP-036 stays with IMP-036.

**Manual check (VH).** In a nested river with a physical keyboard:
switcher feel, the fast tap, and recovery from a stuck mode by a cancel
key. Recorded in the slice notes (RSK-005).

**Gates.** `just test`, `just lint` (zero warnings, including the layer
check; POL-001), `just integration`. Each new test has a negative control,
or a reason it needs none.

<!-- doctrine:section sec-09 -->
## Code impact

| path | layer | change |
|---|---|---|
| `src/model/keymap.lisp` | L1 | keymap options (`exit`, `held`, `cancel-p`, `eats-p`); `bind`/`unbind` keep them; `parse-exit-rule`; `keymap-with-cancel-keys` |
| `src/model/mode.lisp` (new) | L1 | `leaves-on-command-p`, `leaves-on-unbound-p`, `released-p`, `watched-modifiers`, `entered-keymap` trait, `eat-request` |
| `src/model/switch.lisp` (new) | L1 | pending switch: `start-switch`, `switch-step`, `switch-candidate`, `switch-forget`, `effective-history` |
| `src/wm/seat.lisp` | L2 | seat slots `switch`, `modifiers`, `watched`, `known`, `eating-p`, `xkb-seat`; `seat-focus-history` reads the effective history; `forget-window` updates the switch; `reap-removed-seats` destroys the bindings-seat first |
| `src/wm/mode.lisp` (new) | L2 | `*cancel-keys*`, `seat-mode-keymap`, `seat-active-keymap`, `enter-mode` (validates first), `leave-mode`, `leave-every-mode`, `unbound-key`, `modifiers-changed`, `step-switch`; commands `enter-keymap`, `leave-keymap` |
| `src/wm/bindings.lisp` | L2 | reconcile and press read `seat-active-keymap`; `run-target` enters modes and leaves one-shot modes, loses KEY; new `reconcile-xkb-seats`, `apply-xkb-state` and `cancel-eating`; the "DISABLE is unused" comment goes (DEC-052) |
| `src/wm/wm.lisp` | L2 | `stopping-p` → `stopping` phase; `end-session`, `leave-for-stop`, two-phase `manage`; `reconcile-xkb-seats` in the manage order |
| `src/model/mailbox.lisp`, `t/mailbox.lisp` | L1, unit | `run-contained`'s warning no longer says "mailbox item"; its test checks the new text |
| `src/river/river.lisp` | L3 | handlers for `ate_unbound_key` and `modifiers_update`; seat removal drops the switch |
| `src/session/keymaps.lisp` | L4 | `defkeymap` accepts `(name &key exit cancel eat)` |
| `src/commands/commands.lisp` | L5 | `switch-window` (with trait), `switch-next`, `switch-previous`; `*switcher-keymap*`, `*passthrough-keymap*`; root Super+Tab and Super+Escape |
| `src/packages.lisp`, `t/layers.lisp` | — | new exports, and the facade list (`*facade-exports*`) for the REPL-facing names |
| `orrery.asd` | — | new source and test files |
| `t/keymap.lisp`, `t/mode.lisp`, `t/switch.lisp`, `t/seat.lisp` | unit | § Verification |
| `t/headless.lisp`, `t/modes.lisp` | integration | `gesture` helper, `press` through it, session split, `with-saved-values` (generalising `with-saved-root-keymap`); the observer records river's `finished` event; mode tests, reusing `inject-keymap-failure` from `t/arrangement.lisp` (moved to `t/headless.lisp`) |
| `t/bindings.lisp`, `t/commands.lisp` | tests | `default-keys` and the key count stop reading the shipped keymap |
| `t/fixtures.lisp`, `t/package.lisp` | tests | the request recorder and `make-test-wm`'s stand-in manager and bindings objects; `*test-keymap*` serves as a mode target too |
| `t/arrangement.lisp`, `t/chrome-headless.lisp`, `t/cell.lisp`, `t/chrome-applier.lisp`, `t/session.lisp` | tests | helpers moved to `t/headless.lisp` or `t/fixtures.lisp` (`inject-keymap-failure`, the request observer, `warnings-from`, `lookup`), and fixtures adjusted to the stand-in manager |
| `README.md` | docs | the Super+Tab and Super+Escape lines of the default keys |
| `t/shutdown.lisp`, `src/session/session.lisp` | tests, L4 | comments and the `stop` docstring that describe a one-sequence stop now say two sequences; the tests' assertions stand |

Generated protocol names (`river-xkb-bindings-v1-get-seat`,
`river-xkb-bindings-seat-v1-ensure-next-key-eaten`, and so on) follow the
existing pattern; ASM-002 is checked after the first build.

**Records this design touches (DEC-060).** Now: RSK-005 (stuck key-eating
mode), mitigated by cancel injection, the early watch and the two-phase
stop; a note on DEC-056 (done) withdrawing its research X1 consequence,
since river holds input while a manage sequence is pending. At
reconcile: a PRD-001 revision moving binding modes out of §2
*Later*; notes on SL-002 DEC-004, DEC-005 and DEC-010; a PRD-002 revision
adding the six terms of § Overview and making *focused window* the head
of the effective history. At close: IMP-006 fulfilled.

