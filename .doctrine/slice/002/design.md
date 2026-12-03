<!-- doctrine:section sec-1 -->
## Overview

This slice gives orrery key bindings. A user writes a key such as
`"Super+Return"` and a target, a command (a function name) or a keymap. Pressing
the key on any seat runs the command on the WM thread. Bindings can be added,
changed and removed from the REPL while the WM runs (REQ-004 criteria 1–2,
REQ-001).

river delivers keys through `river-xkb-bindings-v1`. The WM asks for one
*binding object* per (seat, keysym, modifiers) and enables it. river then sends
`pressed` and `released` on that object, with no arguments, and follows each
with a manage sequence. Keys that fire a binding do not reach the focused
window.

**Current behaviour.** orrery is one package, `orrery`, of six files loaded in
order. It has no bindings. It keeps the first seat river announces and ignores
the others. One global focus slot (`wm-focus`) holds the most recent new
window; when that window closes, focus falls to the last window in the list.
Mailbox closures run with a bare `mapc`, so one failing closure drops the rest
and enters the debugger.

**Target behaviour.**

- The source is split into six layer packages plus an `orrery` facade
  (ADR-003, DEC-014). `just lint` fails on a reference from a lower layer to a
  higher one.
- Keys are parsed in the caller's thread through libxkbcommon; a bad key is an
  error there and nothing reaches the WM thread (DEC-012, DEC-013).
- Keymaps are immutable values that map keys to targets (DEC-003, DEC-004).
  `bind`, `unbind` and `defkeymap` replace a keymap through `call-in-wm`
  (DEC-006).
- orrery tracks every seat. Each seat has an active keymap (always the root
  keymap in this slice, DEC-005), a map from key to live binding object, and a
  most-recently-used (MRU) focus history (DEC-007, DEC-008).
- One manage step reconciles each seat's live binding objects with its active
  keymap. It is the only code that creates or destroys binding objects
  (DEC-006).
- `pressed` posts the key's target to the mailbox. It runs in the following
  manage sequence with `*seat*` bound. Every mailbox item runs contained: an
  error is reported and the remaining items still run (DEC-009).
- Three default bindings: Super+Return opens a terminal, Super+Tab focuses the
  previous window, Super+Shift+Q closes the focused window (DEC-011).

**Boundary.** orrery is a Wayland client of river. river owns input devices,
the xkb keymap, key matching and repeat. orrery owns the keymaps, decides which
binding objects should exist, and decides what a press does. libxkbcommon is
used only to translate between keysym names and numbers. It holds no keyboard
state.

How a key press becomes a command (new parts in bold):

```mermaid
sequenceDiagram
  participant U as REPL thread
  participant W as WM thread (orrery)
  participant R as river
  U->>U: **bind: parse "Super+Return" (libxkbcommon)**
  U->>W: call-in-wm: replace root keymap
  R->>W: manage_start
  W->>W: run mailbox (contained)
  W->>R: **reconcile: get_xkb_binding + enable**
  W->>R: manage_finish
  Note over R: user presses Super+Return
  R->>W: **pressed (binding object)**
  W->>W: **post target to mailbox**
  R->>W: manage_start
  W->>W: **run target with *seat* bound**
  W->>R: requests the command made (focus, close)
  W->>R: manage_finish
```

The REPL thread never touches WM state. It parses, then hands a closure to the
WM thread (ADR-002). The press handler does no window management itself; it
queues work for the manage sequence river always sends next.

Out of scope (slice non-goals): modes and key chords (IMP-006),
`river_xkb_bindings_seat_v1`, key repeat, the action catalogue (REQ-004
criterion 3), and fixing ISS-003 (DEC-015).

<!-- doctrine:section sec-2 -->
## Layers and packages

ADR-003 orders the source in six layers. A file may use its own layer and the
layers below it. This section fixes how orrery realises that: packages,
directories, the facade, and the lint check. Everything later in the design
names the layer each piece lives in.

### Packages

One package per layer, defined together in `src/packages.lisp`, so the whole
layering and every layer's exports are visible in one file. Each layer package
`:use`s the layer packages below it and `cl`. A layer exports what higher
layers and the facade need; everything else stays internal.

```mermaid
flowchart BT
  F["orrery.foreign (L0)<br/>libxkbcommon"] --> M["orrery.model (L1)<br/>pure"]
  M --> W["orrery.wm (L2)<br/>state, manage, render"]
  W --> R["orrery.river (L3)<br/>event handlers"]
  R --> S["orrery.session (L4)<br/>runtime API"]
  S --> C["orrery.commands (L5)<br/>commands, default keymap"]
  C --> O["orrery (facade)<br/>REPL API"]
  P["cl-wayland-client +<br/>protocol packages"] -.-> W
  P -.-> R
  P -.-> S
```

An arrow points from a package to the one that uses it. The generated
protocol packages are not layers: L2, L3 and L4 `:use` them, because each
sends requests or defines event methods. L0 and L1 do not.

| Layer | Package | Directory | Files |
|---|---|---|---|
| L0 | `orrery.foreign` | `src/foreign/` | `xkb` (new) |
| L1 | `orrery.model` | `src/model/` | `geometry`, `layout`, `mailbox`; new `keys`, `keymap`, `reconcile`, `focus-history` |
| L2 | `orrery.wm` | `src/wm/` | `wm` (state, manage, render); new `seat`, `bindings` |
| L3 | `orrery.river` | `src/river/` | `river` (handlers, incl. new seat and binding handlers) |
| L4 | `orrery.session` | `src/session/` | `session`; new `keymaps` (`bind`, `unbind`, `defkeymap`) |
| L5 | `orrery.commands` | `src/commands/` | `commands` (new) |
| — | `orrery` | `src/packages.lisp` | facade |

Directories are ASDF modules, loaded in layer order. A file's layer is its
directory, and its `in-package` names the same layer.

### The facade

`orrery` is what the REPL and the docs name. It `:use`s every layer package and
exports a curated public API: the session (`start`, `stop`, `refresh`,
`call-in-wm`, `spawn`, `*wm*`), layouts (`*layout*`, `master-stack`, `rect` and
its readers, `split-evenly`), keys (`bind`, `unbind`, `defkeymap`,
`*root-keymap*`, `parse-key`, `invalid-key`), the default commands, and the
read-only WM state the REPL inspects today (`wm-windows`, `wm-area`,
`window-rect`, `window-width`, `window-height`). It has no code of its own.
Its package docstring carries the reload guidance (DEC-015):

- Pick up code changes by reloading `orrery`, never a protocol system.
- A reload re-evaluates `defkeymap`, so the root keymap returns to its
  defaults and keys bound at the REPL are dropped (§ Keys and keymaps).
- Once, after the split lands: start a fresh Lisp image. An image that
  loaded the old single `orrery` package holds symbols such as
  `orrery::start` that conflict with the layer packages' symbols of the
  same names when the new facade is defined. README and
  `project-orientation.md` say the same.

Tests live in `orrery/tests`, which `:use`s the facade and the layer packages.
ADR-003 exempts `t/` from the layer rule.

### Moving the existing code

The existing files move without behaviour change:

| Today (`src/`) | Becomes |
|---|---|
| `package.lisp` | `packages.lisp` (seven packages) |
| `geometry.lisp`, `layout.lisp`, `mailbox.lisp` | `model/` |
| `wm.lisp` | `wm/wm.lisp` |
| `river.lisp` | `river/river.lisp`, including `window-of` and `output-of`, which only handlers use |
| `session.lisp` | `session/session.lisp` |

The current files already respect the order: `wm.lisp` uses only geometry,
layout and the mailbox; the handlers call `manage` and `render`; the session
builds a `wm` and posts to its mailbox. The split is therefore
behaviour-preserving and can land on its own, with the current tests green,
before any binding code.

### The layer check

The compiler already catches most upward references. In a lower package an
unqualified higher-layer name is a fresh symbol, SBCL warns of an undefined
function or variable, and `just lint` fails under POL-001. A new
`scripts/layers.lisp` closes the two holes ADR-003 names. It defines package
`orrery/layers`, ASDF system `orrery/layers`, with pure functions over an
explicit layer table, so tests can run it on fixture packages:

```lisp
(defparameter *layers*
  '(("ORRERY.FOREIGN" . 0) ("ORRERY.MODEL" . 1) ("ORRERY.WM" . 2)
    ("ORRERY.RIVER" . 3) ("ORRERY.SESSION" . 4) ("ORRERY.COMMANDS" . 5)
    ("ORRERY" . 6))
  "Package name to layer. The facade sits above every layer.")

(defun package-violations (layers)
  "List (PACKAGE . SOURCE) for each layer package that uses, or imports a
symbol from, a package in LAYERS with a higher layer.")

(defun source-violations (layers file-layer text)
  "List each `orrery.<name>:` or `orrery.<name>::` reference in TEXT whose
package in LAYERS has a layer above FILE-LAYER.")
```

- Packages not in the table (cl, protocol packages, tests) are ignored on
  either side.
- `source-violations` scans text, not forms, so reading a file cannot intern
  anything. It matches single and double colons: an exported higher-layer
  symbol named with one colon compiles silently too.
- `scripts/lint.lisp` loads `orrery/layers` after compiling, runs both checks
  over the loaded packages and every file under `src/<layer>/`, and counts
  each violation like a warning.

Known gap (ADR-003): a `defmethod` in a lower layer on an unqualified
higher-layer generic function name silently defines a new generic function.
Review and the failing behaviour catch it.

<!-- doctrine:section sec-3 -->
## Keys and keymaps

A *key* is a keysym number plus a set of modifier bits. A *keymap* maps keys
to targets. This section covers how keys are written and parsed, what a keymap
is, and how the REPL changes one.

### libxkbcommon (L0, `src/foreign/xkb.lisp`)

Three CFFI functions, loaded the way cl-wayland-client loads libwayland
(`vendor/cl-wayland-client/core.lisp:15-18`). The flake already puts
libxkbcommon on `LD_LIBRARY_PATH`; `orrery` gains a direct `cffi` dependency.

```lisp
(define-foreign-library libxkbcommon
  (:linux (:or "libxkbcommon.so.0" (:default "libxkbcommon")))
  (t (:default "libxkbcommon")))
(use-foreign-library libxkbcommon)

(defun keysym-from-name (name)
  "The keysym NAME denotes, matched case-sensitively, or NIL.")
(defun keysym-name (keysym)
  "The canonical name of KEYSYM, e.g. \"Return\".")
(defun keysym-to-lower (keysym)
  "The lower-case keysym of KEYSYM; KEYSYM itself if it has none.")
```

They wrap `xkb_keysym_from_name` (flags 0; NoSymbol, 0, becomes NIL),
`xkb_keysym_get_name` and `xkb_keysym_to_lower`. These are pure table lookups
with no keyboard state, so any thread may call them (DEC-013).

### Keys (L1, `src/model/keys.lisp`)

```lisp
(defstruct (key (:constructor make-key (keysym modifiers)))
  (keysym 0 :type (unsigned-byte 32) :read-only t)
  (modifiers 0 :type (unsigned-byte 32) :read-only t))  ; river_seat_v1.modifiers bits

(define-condition invalid-key (error)
  ((text :initarg :text) (token :initarg :token) (reason :initarg :reason)))

(defun parse-key (designator) ...)  ; string or key -> key; signals invalid-key
(defun key-string (key) ...)        ; key -> "Super+Shift+q"
```

Keys compare with `equalp`. A key is its identity (DEC-003): two strings that
resolve to the same keysym and bits are the same key.

**Syntax (DEC-012).** Modifier names, then a keysym name, joined by `+`.
Modifier names are case-insensitive; the keysym name is case-sensitive.

| Modifier names | Bit (wm-xml:1801-1807) |
|---|---|
| `Shift` | 1 |
| `Ctrl`, `Control` | 4 |
| `Alt`, `Mod1` | 8 |
| `Mod3` | 32 |
| `Super`, `Mod4` | 64 |
| `Mod5` | 128 |

The bits are the protocol's own values, kept as a constant table in L1 so the
model does not depend on the generated protocol package. The generated
request takes the integer as is.

**Parsing.** Split on `+`. Every token but the last must be a modifier name;
the last must resolve through `keysym-from-name`. A repeated modifier is
harmless. Then normalise: when Shift is among the modifiers, replace the
keysym with `keysym-to-lower`, so `"Super+Shift+Q"` and `"Super+Shift+q"` are
one key. river matches the base-level keysym with exact modifiers first, so
`(Q, Super+Shift)` would never fire (mem.fact.river.xkb-binding-matching).
Shifted symbols cannot be normalised without the layout. The docstring says to
write `"Super+exclam"` or `"Super+Shift+1"`, and `"Super+plus"` for the `+`
key.

**Errors (DEC-013).** Each failure signals `invalid-key` naming the whole
string, the offending token and the reason:

| Input | Reports |
|---|---|
| `"Super+Retrun"` | unknown keysym `"Retrun"` |
| `"Hyper+x"` | unknown modifier `"Hyper"` |
| `""`, `"Super+"`, `"Super++x"` | empty token |
| `42` | not a key designator |

**Printing.** `key-string` writes modifiers in a fixed order (Super, Ctrl,
Alt, Shift, Mod3, Mod5), then the keysym name. A key prints as
`#<KEY Super+Return>`. `(parse-key (key-string k))` is `equalp` to `k`.

### Keymaps (L1, `src/model/keymap.lisp`)

A keymap is an immutable value. Changing one returns a new keymap and leaves
the old one intact, so the WM thread can read a keymap with no lock.

```lisp
(defstruct (keymap (:constructor %make-keymap (entries)))
  (entries '() :type list :read-only t))  ; alist key -> target, insertion order

(defun empty-keymap ())
(defun keymap-bind (keymap key target))   ; -> keymap; replaces KEY's target
(defun keymap-unbind (keymap key))        ; -> keymap; no-op if unbound
(defun keymap-lookup (keymap key))        ; -> target or NIL
(defun keymap-keys (keymap))              ; -> list of keys
(defun target-kind (target))              ; -> :keymap or :command
```

**Targets (DEC-004).** A target is a non-NIL symbol or a function object.
A symbol whose value (read through `symbol-value`) is a keymap is a keymap
target; any other target is a command. A command symbol is called through its name each time it runs, so
redefining the function at the REPL changes what the key does without
rebinding. `keymap-bind` rejects any other target, NIL included, with a
`type-error`.

Keymaps are named by special variables. The root keymap is
`orrery.wm:*root-keymap*`, defined empty in L2 because seat records refer to
it, and filled by `defkeymap` in L5. A seat's active keymap is a symbol (for
now always `*root-keymap*`, DEC-005), read through `symbol-value` at each
use.

### Changing keymaps from the REPL (L4, `src/session/keymaps.lisp`)

```lisp
(defun bind (key target &key (keymap '*root-keymap*)) ...)
(defun unbind (key &key (keymap '*root-keymap*)) ...)
(defmacro defkeymap (name &body bindings) ...)  ; bindings: (key target)...
```

All three parse their keys first, in the caller's thread, so an invalid key
is an error at the REPL and nothing is posted (DEC-013). Then they call one
function:

```lisp
(defun update-keymap (name function)
  "Set NAME's keymap to FUNCTION applied to it, on the WM thread when orrery
is running, else directly. FUNCTION must return a keymap: anything else
signals a TYPE-ERROR and leaves NAME as it was."
  (flet ((update ()
           (let ((new (funcall function (symbol-value name))))
             (check-type new keymap)
             (setf (symbol-value name) new))))
    (handler-case (call-in-wm #'update)
      (not-running () (update)))))
```

- `bind` returns once the keymap has changed. River receives the binding
  requests before `manage_finish` of the same manage sequence, because
  reconciliation runs after the mailbox (DEC-006).
- Called on the WM thread, from a command, `call-in-wm` runs the update
  directly. The manage step after the command reconciles it.
- orrery is *running* while `*wm*` is set: from `start` until the WM thread
  has stopped dispatching and released the connection. The WM thread ends
  after `stop`, and also when river ends the session by itself. Its last
  step clears `*wm*`, as does a `stop` that has joined it. So after river
  ends the session, `start` works without a `stop` first.
- When orrery is not running, `call-in-wm` signals ISS-001's NOT-RUNNING
  and `update-keymap` sets the variable directly. This also covers a WM
  thread that stops dispatching before it runs the update: the update is
  abandoned there, so running it in the caller is safe. Keymaps survive
  `stop`, `start` and the end of a session, and reconciliation applies them
  when seats arrive.
- `bind`, `unbind` and `defkeymap` can still signal ISS-001's NO-ANSWER: the
  WM thread is dispatching but did not start the update within the timeout
  (5 s). The update is abandoned and the variable is unchanged.
- `defkeymap` expands to a `defvar` of NAME (initially empty) and an
  `update-keymap` that replaces the whole keymap. Like `defparameter`,
  re-evaluating it resets the keymap, so reloading `orrery` restores the
  default root keymap and drops keys bound at the REPL. Its keys are parsed
  when the form is evaluated, not compiled; parsing at compile time stays a
  deferred option (DEC-013).
- Each `defkeymap` binding is `(KEY TARGET)`. KEY is evaluated. A symbol
  TARGET is taken literally; any other TARGET form, such as `(lambda () ...)`
  or `#'f`, is evaluated. All keys are parsed before anything changes, so an
  invalid key leaves an existing NAME as it was. A new NAME is left bound to
  an empty keymap, because the `defvar` has already run.

Only these three functions and the WM thread write keymap variables.
`update-keymap` checks the type: a value that is not a keymap signals a
`type-error` in the caller and the variable keeps its old value. A REPL
`setf` skips that check. It is safe only for a keymap value, since
symbol-value writes are atomic and keymaps are immutable. A `setf` of
anything else stops reconciliation until the variable holds a keymap again.

<!-- doctrine:section sec-4 -->
## Seats, reconciliation and dispatch

This section covers how keymaps become river binding objects, per seat, and
how a press becomes a command run.

### State (L2)

```lisp
(defstruct (seat (:constructor make-seat (proxy)))   ; src/wm/seat.lisp
  proxy                                  ; river-seat-v1
  (keymap '*root-keymap*)                ; active keymap symbol; NIL once removed
  (bindings (make-hash-table :test 'equalp))  ; key -> river-xkb-binding-v1
  (focus-history '() :type list)         ; MRU windows, see Focus
  (removed-p nil))
```

The `wm` class loses `seat` and `focus` and gains:

- `seats`: seat records in arrival order. The first live one is the *primary
  seat* (DEC-008).
- `xkb-bindings`: the `river_xkb_bindings_v1` global proxy.

`binding-of (wm proxy)` returns the seat and key a binding object belongs to.
It is DEC-003's reverse map, computed by searching the seats' `bindings` tables. There are few seats and few keys,
so a second, reverse table is not worth keeping in step.

### The manage sequence

```mermaid
flowchart LR
  A[run mailbox,<br/>contained] -- not stopping --> B[reap closed<br/>windows] --> C[adopt new<br/>windows] --> D["**reconcile<br/>bindings**"] --> E["**reap removed<br/>seats**"] --> F[arrange] --> G["**send focus<br/>per seat**"]
```

Bold steps are new. Order matters in four places:

- Reconcile runs after the mailbox, so a `bind` from the REPL, or a command
  that changed a keymap, reaches river in the same sequence (DEC-006).
- Reap removed seats runs after reconcile, so a removed seat's binding
  objects are destroyed before its seat proxy (DEC-007).
- Send focus runs last, so a command's focus change and the fallback after
  a closed window are both sent in the same sequence.
- `stop` asks river to end window management from the mailbox step: it
  posts `end-session`, which sends river's `stop` at most once and marks the
  WM as stopping. The rest of that manage sequence then sends nothing. river
  makes the seats inert at `stop` (river `XkbBindings.zig:57`), so a binding
  object created after it is never created on river's side, and enabling it
  is a protocol error (ISS-005). River events already in flight when `stop`
  is sent, such as a new window, are not verified.

### Reconciliation (DEC-003, DEC-006)

The decision is pure, in L1 (`src/model/reconcile.lisp`):

```lisp
(defun binding-plan (live desired)
  "Operations that turn the LIVE keys into the DESIRED keys: a list of
(:destroy . key) then (:create . key). Keys compare with EQUALP.")
```

The L2 applier (`src/wm/bindings.lisp`) gathers inputs, calls it, and sends
requests:

```lisp
(defun reconcile-bindings (wm)
  (dolist (seat (wm-seats wm))
    (let ((keymap (if (seat-keymap seat) (symbol-value (seat-keymap seat)) (empty-keymap))))
      (loop for (op . key) in (binding-plan (hash-table-keys (seat-bindings seat))
                                            (keymap-keys keymap))
            do (ecase op
                 (:destroy (river-xkb-binding-v1-destroy (gethash key (seat-bindings seat)))
                           (remhash key (seat-bindings seat)))
                 (:create (let ((binding (river-xkb-bindings-v1-get-xkb-binding
                                          (wm-xkb-bindings wm) (seat-proxy seat)
                                          (make-instance 'river-xkb-binding-v1)
                                          (key-keysym key) (key-modifiers key))))
                            (river-xkb-binding-v1-enable binding)
                            (setf (gethash key (seat-bindings seat)) binding))))))))
```

- Only this step creates, enables or destroys binding objects.
- A changed target on an unchanged key produces an empty plan and no
  protocol traffic. The press handler looks the target up at press time.
- It runs every manage sequence, for every seat. An unchanged keymap gives
  an empty plan, so no dirty flag is needed.
- Destroys come before creates. No key appears in both, so this guards
  nothing today; it keeps the order safe for IMP-006, where a mode switch
  may reuse keys.
- `disable` is not used. It becomes useful when IMP-006 switches modes.

### Seat lifecycle (DEC-007)

```mermaid
stateDiagram-v2
  [*] --> Live: seat event (record appended, keymap root)
  Live --> Live: manage — reconcile to active keymap
  Live --> Removed: removed event (removed-p, keymap NIL)
  Removed --> [*]: manage — reconcile to empty, then reap (destroy seat proxy, drop record)
```

The `river-window-manager-v1-seat` handler appends a seat record. The
`river-seat-v1-removed` handler only sets `removed-p` and clears the keymap;
river always follows removal with `manage_start`. Then reconcile destroys
every binding object, and `reap-removed-seats` destroys the seat proxy and
drops the record, as `reap-closed-windows` does for windows. Binding-object
`destroy` has no manage-sequence restriction (river-xkb-bindings-v1.xml:102-107),
and after `removed` river honours only `destroy` (wm-xml:1586-1594).

After `stop`, river leaves the seats inert (`XkbBindings.zig:57`) and
creates no new binding objects for them. Reconcile therefore does not run
after `stop` in the same sequence; see § The manage sequence.

The bindings global is bound in `connect`, before the first manage sequence,
so seats never arrive before it (research Q4). If binding a global fails,
`connect` destroys the manager, if bound, and disconnects, so a failed
`start` leaves nothing behind. `run` destroys the bindings global on exit,
before the window manager proxy.

### Dispatch (DEC-003, DEC-009, DEC-010)

```lisp
;; L3, src/river/river.lisp
(defmethod river-xkb-binding-v1-pressed ((proxy river-xkb-binding-v1))
  (let ((work (press-binding *wm* proxy)))
    (when work (post (wm-mailbox *wm*) work))))

;; L2, src/wm/bindings.lisp
(defun press-binding (wm proxy)
  "Work for a press of PROXY: a thunk that runs the target its key has now in
its seat's active keymap, or NIL when the key has none."
  (multiple-value-bind (seat key) (binding-of wm proxy)
    (let ((target (and seat (seat-keymap seat)
                       (keymap-lookup (symbol-value (seat-keymap seat)) key))))
      (when target
        (lambda () (run-target seat key target))))))

(defun run-target (seat key target)
  "Run TARGET for a press of KEY on SEAT, with *SEAT* bound, unless SEAT has
been removed since."
  (unless (seat-removed-p seat)
    (ecase (target-kind target)
      (:command (let ((*seat* seat)) (funcall target)))
      (:keymap (warn "orrery: ~A is bound to keymap ~S; modes are not supported yet."
                     (key-string key) target)))))
```

- The target is selected when river reports the press (DEC-003). The
  handler runs on the WM thread, so it reads the keymap safely. A rebind
  already queued in the mailbox when the press arrives does not change what
  that press runs. A command symbol is still called by name, so redefining
  its function at the REPL takes effect.
- The handler does no window management. It queues work; river always sends
  `manage_start` after `pressed` (xkb-xml:153-155), so no `request-manage`.
- A seat removed between press and run runs nothing.
- Commands run inside a manage sequence. They may send manage-only requests
  (`close`, `focus_window`) and change any WM state. Reconcile, arrange and
  send focus then see the change.
- `released` and `stop_repeat` keep the generated no-op methods (DEC-010).
- `*seat*` is a special variable in L2, NIL outside a press (see Focus).

### Contained mailbox work (DEC-009)

`manage` today runs `(mapc #'funcall (take-all mailbox))`. One error skips
every later closure and enters the debugger, and with it any `call-in-wm`
caller blocks until its timeout (QUE-001). It becomes:

```lisp
;; L1, src/model/mailbox.lisp
(defun run-contained (thunks)
  "Call each of THUNKS in order. An error in one is reported as a warning and
the rest still run.")
```

The warning names the failed item and the condition. It goes to the WM
thread's `*error-output*`, which is the REPL's output in a SLY session.
`call-in-wm` items already catch their own errors and re-signal them in the
caller, so they behave as before. `dispatch-wayland-event :around` and its
`skip-event` restart remain for errors in event handlers.

<!-- doctrine:section sec-5 -->
## Focus and default commands

### Focus history (DEC-008)

Focus becomes per seat. Each seat holds a most-recently-used (MRU) list of
windows; its head is that seat's focus. The global `wm-focus` slot goes.

The list operations are pure, in L1 (`src/model/focus-history.lisp`):

```lisp
(defun history-raise (history window))   ; -> WINDOW first, no duplicates
(defun history-remove (history window))  ; -> HISTORY without WINDOW
```

L2 reads and writes focus only through accessors (`src/wm/seat.lisp`), so a
later change of scope (for example per (seat, context) under IMP-003) stays
local:

```lisp
(defun seat-focus (seat))              ; head of the history, or NIL
(defun focus-window (seat window))     ; raise WINDOW in SEAT's history
(defun previous-window (seat))         ; second entry, or NIL
(defun forget-window (wm window))      ; drop WINDOW from every seat's history
(defvar *seat* nil)                    ; bound by run-target
(defun current-seat (&optional (wm *wm*))
  "*SEAT* when a binding is running, else the primary seat: the first seat
in WM that is not removed, or NIL.")
```

**Policy, revisited with IMP-003/IMP-004:**

- `adopt-new-windows` focuses a new window on the primary seat only.
- `reap-closed-windows` calls `forget-window` for each closed window.
  A seat that had it in focus falls back to the next window in its own
  history. Today focus falls back to the last window in the list; the MRU
  fallback replaces that.
- Send focus, at the end of manage, sends `focus_window` for every seat that
  has a focus.

Every adopted window enters the primary seat's history, so while that seat
lives, its history holds every live window. Other seats start empty and gain
focus only from commands.

**Unverified (DEC-008):** whether river accepts two seats focusing one
window. Headless river offers one seat, so multi-seat behaviour is covered by
unit tests on the pure parts only.

### Default commands (L5, `src/commands/commands.lisp`; DEC-011)

Commands are functions of no arguments that act on `(current-seat)`. Each
works from the REPL too, through `call-in-wm`, where it acts on the primary
seat.

| Key | Command | Behaviour | What it proves |
|---|---|---|---|
| Super+Return | `spawn-terminal` | `(spawn "foot")` | dispatch of a command that touches no WM state |
| Super+Tab | `focus-previous` | `(focus-window seat (previous-window seat))` when there is one | `*seat*`, the MRU history, a manage-only request from a press |
| Super+Shift+q | `close-window` | asks the focused window to close; nothing without focus | a manage-only request, then the closed → reap → fallback path |

`close-window` calls an L2 wrapper, `request-close (window)`, which sends
`river_window_v1.close`. A client may ignore or delay the request; the window
leaves orrery's state only when river sends `closed`.

The default root keymap:

```lisp
(defkeymap *root-keymap*
  ("Super+Return" spawn-terminal)
  ("Super+Tab" focus-previous)
  ("Super+Shift+q" close-window))
```

Super+Tab is a placeholder: IMP-006's MRU switcher takes the key over.

<!-- doctrine:section sec-6 -->
## Verification

Three levels (DEC-016): unit tests on the pure parts (`just test`),
integration tests against headless river with real foot windows and `wtype`
key presses (`just integration`), and one recorded manual check. `just lint`
(POL-001, with the layer check) closes every phase.

### Unit tests (`orrery/tests`, suite `:unit`)

| File, suite | Test | Checks |
|---|---|---|
| `t/keys.lisp`, `keys` | `parses-modifiers-and-keysym` | `"Super+Return"` ⇒ keysym `#xff0d`, bits 64 |
| | `modifier-names-are-aliases` | `Super`/`Mod4`, `Alt`/`Mod1`, `Ctrl`/`Control`, any case ⇒ same bits |
| | `keysym-aliases-are-one-key` | `"Prior"` and `"Page_Up"` (both `#xff55`) ⇒ `equalp` keys |
| | `shift-letter-normalised` | `"Super+Shift+Q"` `equalp` `"Super+Shift+q"`; `"Super+Q"` unchanged |
| | `invalid-key-reports-token` | each row of the error table signals `invalid-key` with that token and reason |
| | `key-string-round-trips` | `(parse-key (key-string k))` `equalp` `k`; modifier order fixed |
| | `parse-key-accepts-a-key` | a key passes through unchanged |
| `t/keymap.lisp`, `keymap` | `bind-then-lookup` | bound target returned; unbound key ⇒ NIL |
| | `bind-replaces-target` | binding a key again replaces its target; one entry |
| | `unbind-removes-and-is-idempotent` | |
| | `keymaps-are-values` | an old keymap is unchanged after `keymap-bind` |
| | `target-kinds` | symbol naming a keymap ⇒ `:keymap`; function name or object ⇒ `:command`; other ⇒ `type-error` from `keymap-bind` |
| `t/reconcile.lisp`, `reconcile` | `creates-missing` | live ∅, desired {a, b} ⇒ create a, b |
| | `destroys-stale` | live {a, b}, desired {a} ⇒ destroy b |
| | `unchanged-is-empty` | live = desired ⇒ no operations (covers a changed target) |
| | `empty-desired-destroys-all` | a removed seat's plan |
| | `destroys-before-creates` | |
| `t/focus-history.lisp`, `focus-history` | `raise-moves-to-front`, `raise-new-window`, `remove-drops-window`, `previous-is-second` | |
| `t/seat.lisp`, `seat` | `current-seat-prefers-bound-seat`, `current-seat-skips-removed`, `closed-window-falls-back-per-seat` | L2 accessors (`current-seat`, `forget-window`) on hand-built records; they send no requests |
| | `press-runs-target-bound-at-press` | `press-binding` with the key bound to A; rebind to B; the thunk runs A (DEC-003) |
| | `press-of-unbound-key-is-nil`, `press-on-removed-seat-runs-nothing` | |
| `t/mailbox.lisp`, `mailbox` | `run-contained-continues-after-error` | three thunks, the second fails: first and third run, one warning |
| `t/layers.lisp`, `layers` | `upward-use-is-a-violation` | fixture packages and a fixture table |
| | `upward-import-is-a-violation` | |
| | `downward-and-unknown-ignored` | |
| | `qualified-upward-reference-found` | `orrery.session:bind` and `::` in L2 text; not in L5 text |
| | `orrery-tree-is-clean` | both checks over the real packages and `src/` |

The unit suite needs libxkbcommon, which the dev shell provides. Seat tests
that call L2 functions on records never send requests.

### Integration tests (`orrery/integration`, `t/bindings.lisp`)

Keys are typed with `wtype` against the headless river's display. Commands are
observed through a test-only recording command that appends `*seat*`'s proxy
to a list, read back through `call-in-wm`.

Keyboard focus is observed from the client side, not from orrery's state.
Each test window is a foot running `cat > FILE`, with its own file. Typing an
unbound key and Return puts the text in the file of the window river gave
focus to. This also establishes the focused-window precondition of
REQ-004 criterion 1, and shows that a bound key does not reach the window
(xkb-xml:88-91).

| Test | Checks | Covers |
|---|---|---|
| `bound-key-runs-command` | with a recording window focused (its file receives typed text), a bound key records once and its text does not reach the file; an unbound key records nothing | REQ-004 c1 |
| `modifiers-must-match` | `Super+x` bound: `x` records nothing, `Super+x` records | REQ-004 c1 |
| `rebind-takes-effect-at-once` | rebinding a key to another command: the next press runs it, and the seat's binding object is the same proxy | REQ-004 c2, REQ-001 c2, DEC-003 |
| `unbind-stops-key` | after `unbind`, a press records nothing | REQ-004 c2 |
| `invalid-key-raises-in-caller` | `(bind "Super+Retrun" …)` signals `invalid-key`; a following `call-in-wm` answers | DEC-013 |
| `failing-command-is-contained` | a key bound to a command that errors; the next press of another key records | DEC-009 |
| `default-keys` | Super+Return adds a window; after Super+Tab, typed text lands in the previous window's file; Super+Shift+q closes the focused window, and typed text then lands in the fallback window's file | DEC-011, DEC-008 |

Closing is observed as river's `closed`, through the window count.

**Assumptions (verify in the first integration red run):**

- `wtype -M shift -k q` reaches the `(q, Super+Shift)` binding through
  river's base-level pass. wtype uploads a one-level keymap, so river's base
  keysym for that key is `q`.
- `cat` in foot writes a typed line to its file once Return is typed
  (terminal line mode), so a test can wait for the file's contents.

### Manual check (recorded in the slice notes)

In `just nested` with a physical keyboard: Super+Shift+q closes the focused
window and Super+Tab switches between the two most recent windows. This
covers the real Shift path, which wtype's one-level keymap cannot.

### Known gaps

- Seat arrival and removal cannot be driven headless: river has one seat,
  which outlives the virtual keyboard (research E2). Unit tests only.
- river's matching rule is verified by source reading
  (mem.fact.river.xkb-binding-matching).
- L2 request ordering is tested only through headless river (ADR-003).

### Test helpers (DEC-016)

The slice reviews the test suite as it goes and acts in refactor steps;
leftovers go to the backlog. Starting candidates, seen in the current tests:

- `with-headless-river` and `with-orrery` always nest; one
  `with-session (display)` fixture.
- `(call-in-wm (lambda () …))` recurs; an `in-wm` macro.
- `press (display key-string)`: turns `"Super+Shift+q"` into `wtype -M logo
  -M shift -k q -m shift -m logo` against DISPLAY. Modifier names map
  Super→logo, Ctrl→ctrl, Alt→alt, Shift→shift.
- A recording-command fixture shared by the binding tests.
- `spawn-recording-window` and `typed-text (window-file)` for the
  client-side focus check.

<!-- doctrine:section sec-7 -->
## Code impact

| Path | Change |
|---|---|
| `src/package.lisp` | removed; replaced by `src/packages.lisp` (six layer packages and the `orrery` facade, with its reload docstring) |
| `src/geometry.lisp`, `src/layout.lisp` | moved to `src/model/`, package `orrery.model`; no change |
| `src/mailbox.lisp` | moved to `src/model/`; add `run-contained` |
| `src/foreign/xkb.lisp` | new: libxkbcommon library, `keysym-from-name`, `keysym-name`, `keysym-to-lower` |
| `src/model/keys.lisp` | new: `key`, `parse-key`, `key-string`, `invalid-key`, modifier table |
| `src/model/keymap.lisp` | new: `keymap`, `empty-keymap`, `keymap-bind`, `keymap-unbind`, `keymap-lookup`, `keymap-keys`, `target-kind` |
| `src/model/reconcile.lisp` | new: `binding-plan` |
| `src/model/focus-history.lisp` | new: `history-raise`, `history-remove` |
| `src/wm.lisp` | moved to `src/wm/wm.lisp`. `wm` drops `seat` and `focus`, gains `seats` and `xkb-bindings`. `manage` gains contained mailbox, reconcile, seat reaping and per-seat focus; `reap-closed-windows` and `adopt-new-windows` use the focus accessors |
| `src/wm/seat.lisp` | new: `seat` record, focus accessors incl. `forget-window`, `*seat*`, `current-seat`, `reap-removed-seats`, `request-close`, `*root-keymap*` |
| `src/wm/bindings.lisp` | new: `reconcile-bindings`, `binding-of`, `press-binding`, `run-target` |
| `src/river.lisp` | moved to `src/river/river.lisp`. Seat handler records every seat; `removed` marks the seat instead of destroying it; new `river-xkb-binding-v1-pressed` |
| `src/session.lisp` | moved to `src/session/session.lisp`. `connect` binds `river_xkb_bindings_v1`; `run` destroys it on exit |
| `src/session/keymaps.lisp` | new: `update-keymap`, `bind`, `unbind`, `defkeymap` |
| `src/commands/commands.lisp` | new: `spawn-terminal`, `focus-previous`, `close-window`, default `*root-keymap*` |
| `orrery.asd` | `orrery` depends on `cffi` and `…protocol/stable/river-xkb-bindings-v1`, components become layer modules. New system `orrery/layers`. `orrery/tests` depends on `orrery/layers`, drops its own xkb-bindings dependency, adds the new test files. `orrery/integration` adds `bindings` |
| `scripts/layers.lisp` | new: `orrery/layers` package and checks |
| `scripts/lint.lisp` | load `orrery/layers` after compiling; count violations with warnings |
| `t/package.lisp` | use the layer packages as well as the facade |
| `t/keys.lisp`, `t/keymap.lisp`, `t/reconcile.lisp`, `t/focus-history.lisp`, `t/seat.lisp`, `t/layers.lisp` | new unit tests |
| `t/mailbox.lisp` | add `run-contained-continues-after-error` |
| `t/bindings.lisp` | new integration tests |
| `t/headless.lisp`, `t/spike.lisp` | test-helper refactor (`press`, session fixture, `in-wm`) |
| `flake.nix` | add `wtype` to the tools |
| `README.md` | file map and design diagram follow the layer directories; key bindings in the live-session walkthrough; reload guidance, incl. the one-time fresh image after the split |
| `.doctrine/project-orientation.md` | Structure follows the layers; REPL guidance: reload `orrery`, never a protocol system (DEC-015); a reload resets the root keymap; fresh image once after the split |

Unchanged: `vendor/`, `justfile`.

The package split carries no behaviour change, so it can land first with the
current tests green (§ Layers and packages).

### Governance

- ADR-002: keymap changes and binding objects stay on the WM thread; the
  REPL reaches them through `call-in-wm`.
- ADR-003 / DEC-014: layer packages and the layer check.
- POL-001: `just lint` stays at zero warnings and now includes the layer
  check.
- ADR-001: the xkb-bindings protocol stays a generated system; nothing
  generated is checked in.
- DEC-003 to DEC-013, DEC-015, DEC-016: as cited in each section.
- ISS-003 stays open; DEC-015 avoids it.

### Open items carried into planning

- wtype's Shift path and `cat`-in-foot line delivery (§ Verification
  assumptions): confirm in the first red integration run.
- DEC-008: river accepting two seats focusing one window stays unverified.
- Leftover test-helper work goes to the backlog (DEC-016).

