<!-- doctrine:section sec-overview -->
## Overview

Today a restart of orrery loses every context, name, layout tree and
membership. river keeps running through the restart and keeps its windows, so
the new orrery takes over the windows and puts them all in one fresh context.
This slice makes orrery come back as it was. It implements REQ-039.

Only a restart of orrery under a running river is covered. A restart of river
itself ends the session, and a state saved in an earlier session is never
restored (IDE-014 covers that case, after v1).

### What changes

- **A window has a key that survives the restart.** river gives each window an
  *identifier*: a string that is unique, never reused, and sent again to the
  next window manager. orrery records it on the window.
- **The WM's state has a saved form.** The *restart state* is the part of the
  WM's state that neither river nor the init file gives back: contexts, trees,
  floating lists, a few facts per window, and the focus history. It is written
  to one file per river session.
- **State changes are published.** At the end of each manage sequence the WM
  thread builds a *snapshot* of the restart state from immutable values and
  hands it to subscribers when it differs from the last one. This is the one
  point the later state feed (IMP-008) will also subscribe to.
- **A saver thread writes the file.** It takes the newest snapshot, waits
  about 1 s for more changes, and replaces the file atomically. The WM thread
  never waits for it.
- **`main` restores at start.** It reads and checks the file, hands the
  saved state to the WM as its *pending restore*, loads the init file, and
  then lets the WM apply the restore in a manage sequence, where river's
  windows are known.
- **A bad file never stops a start.** Each bad case is reported once and
  becomes a fresh start, or a partial one.

### The parts and their layers

The diagram shows who owns each part and which thread runs it. Arrows are
calls or data handed over; the layers are ADR-003's.

```mermaid
flowchart TB
  subgraph L4["orrery.session (L4)"]
    main["main"]
    reader["read-restart-state"]
    saver["saver thread"]
    file[("orrery-DISPLAY.state")]
  end
  subgraph L2["orrery.wm (L2), WM thread"]
    restore["apply-restore"]
    publish["publish-state"]
    wmstate["contexts, cells, windows, seats"]
  end
  subgraph L1["orrery.model (L1), pure"]
    codec["restart-state codec"]
    handoff["handoff: one slot"]
  end
  main --> reader --> codec
  reader -. reads .-> file
  main -->|"saved state as pending restore"| restore
  restore --> wmstate
  wmstate --> publish
  publish -->|"snapshot, when changed"| handoff
  handoff -->|"newest snapshot"| saver
  saver --> codec
  saver -. "writes, renames" .-> file
```

- The codec and the handoff are pure model code: they name no window, cell or
  file. The codec turns a snapshot into text and text into a saved state.
- `apply-restore` and `publish-state` run on the WM thread, inside `manage`.
  They are the only code that reads or builds WM structs for this feature.
- The saver, the reader and the path are session code. Only `main` composes
  them; a bare `start` neither restores nor saves (DEC-203).
- The handoff is the one new object two threads share. It carries only
  immutable values (see § The publish point).

### One restart, end to end

The sequence shows the order that the rest of the design depends on: the file
is read before the WM thread starts, the restore waits for the init file, and
nothing is saved until the restore is over.

```mermaid
sequenceDiagram
  participant M as main thread
  participant W as WM thread
  participant R as river
  participant S as saver thread
  M->>M: read file, check header, decode
  M->>S: start saver
  M->>W: start, with the pending restore, the hold on, the saver subscribed
  R->>W: windows with identifiers, seats, manage_start
  W->>W: manage: no adoption, no publish
  M->>M: load init file
  M->>W: release the hold (a mailbox item)
  W->>W: manage: apply-restore, adopt the rest, arrange, focus
  W->>S: publish-state puts a snapshot
  S->>S: wait 1 s, encode, write, rename
  Note over W,S: each later change repeats the last two steps
  M->>W: join at stop
  M->>S: stop: write what is left, join
```

### Names used throughout

| name | meaning |
|---|---|
| identifier | river's key for a window (`river_window_v1.identifier`, protocol v4) |
| orrery id | the id orrery mints for a window, context or container (DEC-085) |
| restart state | the saved part of the WM's state (§ The restart state) |
| snapshot | one immutable value of the restart state, built on the WM thread |
| saved state | what the codec returns from a file: the restart state with identifier strings where windows were |
| pending restore | a saved state the WM holds until it applies it |
| hold | `main`'s bar on applying the restore, and on adopting windows, until the init file has loaded |
| handoff | the one-slot object that passes the newest snapshot to the saver |

### Boundaries

- Nothing derived is saved: no plan, geometry or chrome. Nothing river sends
  again is saved: titles, app ids, sizes.
- No keymap, mode, style or other configuration is saved. The init file
  rebuilds those.
- A window that a client closed and opened again has a new identifier. It
  joins as a new window. Rules that would place it (IMP-033) are not part of
  this slice.
- The file is private to orrery. Its format carries no promise to other
  readers, and it is not the control socket's JSON.
- Only the primary seat's focus history is saved. A second seat starts with
  an empty history.

### Sequencing

SL-016 (floating windows) changes the cell and the window. This design is
written against SL-016's locked design: a cell is a tree and a floating list,
and a window has a floating box. SL-017 is implemented after SL-016 lands.

<!-- doctrine:section sec-state -->
## The restart state

This section says what is saved, in which shapes it travels, and how it
becomes text and comes back. Decisions: DEC-193, DEC-194, DEC-201.

### What is saved

| owner | fact | why it cannot be rebuilt |
|---|---|---|
| context | id, ordinal, name, new-window policy, `visited-p` | made by the user's acts |
| context | its place in the most-recently-used order | says which context is current |
| cell | the tree: per container its id, rule, params; per child its weight and marks; leaves name windows | the layout |
| cell | the floating list: per entry its window, weight and marks | SL-016's floats |
| window | identifier, orrery id | the id is held by control-socket clients (DEC-092) |
| window | floating box, attributes | set by the user or by clients of the socket |
| window | the client's fullscreen and maximise requests | river sends each once and not again (DEC-201) |
| primary seat | its stored focus history | focus, each container's active child, float stacking |

Not saved, and why:

- **Derived:** plans, geometry, chrome.
- **Sent again by river:** title, app id, size.
- **Rebuilt by the init file:** keymaps, style, the default policy, rules.
- **Transient:** modes, the selection, drags, the lock, and every "last
  sent" slot (`informed-zoom`, `sent-focus`). Two have a visible
  consequence:
  - *A pending switch.* The stored history is saved, not the candidate. A
    crash in the middle of a switch restores the focus from before it.
  - *The insertion hint.* A `split` that waits for the next window is
    forgotten by a restart.
- **The minter's issued set.** The minter is seeded with the ids read back
  (DEC-085). An id of a window closed before the restart may in principle be
  issued again; the odds are negligible (DEC-193).

Every saved list is bounded by live state. The file does not grow with the
age of the session.

### Three shapes

The same content exists in three shapes. Each has one maker, and the two
in-memory shapes are different types, so one cannot be passed for the other.

```mermaid
flowchart LR
  wm["WM structs"] -->|"state-snapshot (L2, WM thread)"| snap["snapshot"]
  snap -->|"encode (L1)"| text["text in the file"]
  text -->|"decode (L1)"| saved["saved state"]
  saved -->|"apply-restore (L2, WM thread)"| wm
```

All the types live in `orrery.model`. Every slot is read-only.

```lisp
;; Facts that mean the same in both shapes.
(defstruct context-facts id ordinal name policy visited-p)
(defstruct window-facts
  identifier id box attributes fullscreen-requested-p maximize-requested-p)

;; Snapshot: live values. Windows are opaque objects, compared with EQ.
(defstruct snapshot
  contexts    ; live-contexts, most recently used first
  windows     ; ((window . window-facts) ...)
  focus)      ; ((context-id . window) ...), most recent first
(defstruct (live-context (:include context-facts))
  tree        ; the cell's container
  floating)   ; the cell's floating list: a list of child

;; Saved state: what a file decodes to. Windows are identifier strings.
(defstruct saved-state
  contexts    ; saved-contexts, most recently used first
  windows     ; window-facts
  focus)      ; ((context-id . identifier) ...)
(defstruct (saved-context (:include context-facts))
  tree        ; a saved tree: validated list data, rules still names
  floating)   ; saved floating entries
```

**Snapshot.**

- It holds the cell's tree and floating list by reference. Both are immutable
  values (ADR-004), so taking a snapshot walks no tree.
- `window-facts` copies the window's facts. The saver thread therefore reads
  no slot of a window struct: it finds a leaf's identifier through the
  snapshot's `windows`, by `eq` on the window.
- There are facts for every adopted, open window that has an identifier,
  whether or not a cell holds it. A window in no cell (an orphan, after a
  detach) keeps its id and facts across the restart and stays an orphan.
- `focus` is the primary seat's *stored* history, each occurrence
  `(cell . window)` mapped to `(context-id . window)`.
- Strings and param values are held by reference, under the tree's existing
  rule that stored values are never modified.

**Text.** One file, two forms: a header, then the body. Both are plain data:
lists, strings, integers, ratios, finite floats, keywords, `t` and `nil`.

```lisp
(:orrery-restart-state :format 1 :session (38 1042 1796629000 512000000))

(:contexts
 ((:id "k3m9q2x" :ordinal 2 :name "mail" :policy :last :visited t
   :tree (:container "p7w4n8d" ("ORRERY.MODEL" "MASTER-STACK") (:ratio 3/5)
          ((1 () "a1b2c3d4e5f6")
           (2 (:maximized :on) "0f9e8d7c6b5a")
           (1 () (:container "h5t2v6c" ("ORRERY.MODEL" "TABBED") ()
                  ((1 () "77aa88bb99cc"))))))
   :floating ((1 (:fullscreen :off) "deadbeef0001")))
  (:id "b8r5y3z" :ordinal 1 :name nil :policy nil :visited t
   :tree (:container "m2k7j4g" ("ORRERY.MODEL" "MASTER-STACK") () ())
   :floating ()))
 :windows
 ((:identifier "a1b2c3d4e5f6" :id "q6n3w9e" :box nil :attributes ()
   :fullscreen-requested nil :maximize-requested nil)
  (:identifier "deadbeef0001" :id "t4v8c2m" :box (1/4 1/4 1/2 1/2)
   :attributes (("role" . "scratch")) :fullscreen-requested t
   :maximize-requested nil)
  ...)
 :focus (("k3m9q2x" . "0f9e8d7c6b5a") ("k3m9q2x" . "deadbeef0001")
         ("k3m9q2x" . "a1b2c3d4e5f6") ("k3m9q2x" . "77aa88bb99cc")))
```

- A child is `(weight marks item)`. An item is an identifier string or a
  `(:container id rule params children)` list.
- A rule is written as two strings, `(package-name symbol-name)`. It is not
  read as a symbol, so a package that is missing after an upgrade cannot make
  the file unreadable, and no package or symbol name can be mistaken for
  another.
- A box is `(x y width height)` in fractions, as the window holds it.
- The header's `:session` is the identity of river's socket file (§ The file
  and the saver).

**Saved state.** What `decode` returns. Trees stay as validated list data:
rules are resolved, and leaves bound to windows, only when the restore
applies, because user rules exist only after the init file has loaded
(DEC-200).

### The codec

A new file, `src/model/restart-state.lisp`, in `orrery.model`. It imports
nothing above the model and opens no file.

```lisp
(defconstant +restart-state-format+ 1)

(defun encode-restart-state (snapshot session stream) ...)
;; Write the header for SESSION and the body for SNAPSHOT to STREAM.
;; Return the notes: a list of strings, one per value it left out.

(defun read-restart-header (stream) ...)
;; => (values format session), or (values nil nil problem)

(defun decode-restart-state (stream) ...)
;; Read the body that follows the header.
;; => a saved-state, or (values nil problem)

(defun saved-state-ids (saved-state) ...)
;; Every orrery id in it: contexts, containers, windows. Seeds the minter.

(defun tree-from-saved (saved-tree resolve-rule resolve-window) ...)
;; => the container tree, and the notes.
(defun floating-from-saved (saved-entries resolve-window) ...)

(defun snapshot-equal (a b) ...)   ; § The publish point
```

**Printing.** Inside `with-standard-io-syntax`, with `*package*` bound to
the `KEYWORD` package. A keyword then prints as `:RATIO`, and `nil` and `t`
print as `COMMON-LISP:NIL` and `COMMON-LISP:T`. (The example above writes
them bare for legibility.)

**Reading.** Inside `with-standard-io-syntax`, with `*package*` bound to
`KEYWORD`, `*read-eval*` nil, and a *restricted readtable*: a copy of the
standard one in which `#`, quote, backquote and comma signal a reader error.
The standard reader would otherwise run a structure's constructor for `#S`
and build a circular list for `#n=`, even with `*read-eval*` nil; a
validating walk over a circular list would not end. The encoder writes none
of these characters outside strings, so every file it writes reads back.

**Encoding** runs on the saver thread. It is total, and it says what it
leaves out:

- A window with no facts (river gave it no identifier) has no key. Its
  leaves, its floating entries and its focus entries are left out.
- A param value that is not plain data (a function, an infinite float, a
  symbol that is not a keyword) is left out with its key, and noted.
- A rule that has no home package cannot be named. It is written as `nil`,
  which restores as the default rule, and noted.

**Decoding** never signals past the reader. `main` wraps the read in
`handler-case` for stream and reader errors; the decoder itself checks what
was read and returns a saved state or a problem string. It checks:

- *atoms*: any symbol other than a keyword, `t` or `nil` is a problem;
- *contexts*: at least one; each has a string id, a positive integer
  ordinal, a string or nil name, and a policy that is nil or satisfies the
  type `new-window-policy`; no two share an id, an ordinal or a name;
- *trees*: each is a `:container` list with a string id, a rule that is nil
  or two strings, a params plist with keyword keys, and well-formed
  children; each weight is a positive rational; marks satisfy `marks-p`;
- *membership*: within one context, no identifier appears twice across the
  tree and the floating list; every identifier in a tree or a floating list
  has window facts; every identifier in a floating list has a box;
- *windows*: each has a string identifier and id, a box that is nil or four
  rationals with positive width and height, attributes that pass the
  attribute record's own check, and boolean flags; no two share an
  identifier or an id;
- *ids*: each is a string in the minter's alphabet (the decoder is the
  second holder of the id format, DEC-090), and no id appears twice across
  contexts, containers and windows;
- *focus*: a list of `(string . string)`.

`new-window-policy` is a new type, `(member :first :last :after-focused)`,
defined beside `policy-position` (`src/model/tree.lisp:351`), which is the
one place that lists the policies today.

One problem makes the whole file a problem. The decoder does not repair. A
focus entry that names a context or window the state does not hold is not a
problem; it is dropped at restore, like one whose window has closed.

**Building trees** happens at restore, through two functions the caller
supplies:

- `resolve-window`: identifier → window, or nil. A leaf whose identifier
  resolves to nil is dropped.
- `resolve-rule`: package name and symbol name → symbol, or nil. A container
  whose rule resolves to nil takes the default rule and adds a note.

`tree-from-saved` returns a tree with its saved container ids. The caller
normalises it and stores it through the cell, whose `stamp-ids` leaves
existing ids alone. Membership and order always survive. A container that
fell back to the default rule is subject to normalisation like any other:
with one child and a transparent rule it is collapsed into its parent.

### Format version

The header carries `:format`. A file whose format is not
`+restart-state-format+` is discarded with a report, and orrery starts fresh.
No migration exists. When a format change comes that is worth carrying state
across, it is written as a pure function from format N to N+1 over the read
data. Every change to the shapes above bumps the number.

### Invariants

- A snapshot is never modified after it is built, and holds no mutable struct
  except window objects used as `eq` keys.
- For a snapshot in which every window has an identifier, every param is
  plain data and every rule has a package: `decode` of `encode`, rebuilt with
  a one-to-one window mapping, gives equal contexts, trees (ids, rules,
  params, weights, marks, order), floating lists, window facts and focus.
- Every file `encode` writes, `decode` accepts.
- The codec shares no code with `src/model/control.lisp`. The socket's JSON is
  a public, lossy view; this is a private, exact one.

### Tests this section owes

Pure, in `t/restart-state.lisp`, over literals built by a `saved-state`
fixture builder and a snapshot builder (`t/fixtures/`):

- *a snapshot round-trips*: nested containers, every built-in rule, ratio
  and float params, ratio weights, marks on tiles and floats, a named and an
  unnamed context, a per-context policy, `visited-p` both ways.
- *window facts round-trip*: box, attributes with a list value, both request
  flags, true and false.
- *a window without an identifier is left out*: leaf, float, facts and focus.
- *a param that is not plain data is left out and noted*; *a rule with no
  package is written as nil and noted*.
- *an unknown rule falls back to the default rule and is noted*; membership
  and order are kept.
- *a leaf with an unknown identifier is dropped*; the rest of the tree stands.
- *each malformed shape is a problem*: one case per check listed above, plus
  a truncated file.
- *the reader refuses `#` forms*: `#S(...)`, `#1=`, `#.` each give a problem
  and run nothing.
- *the ids of a saved state* include every context, container and window id.

<!-- doctrine:section sec-publish -->
## The publish point

Every change to WM state happens inside a manage sequence (ADR-002). So one
step at the end of the sequence sees every change, whichever code made it.
That step is `publish-state`. Persistence is its first subscriber; the state
feed (IMP-008) will be the second. Decisions: DEC-196, DEC-202.

### Current and target

Today nothing in `src/` tells other code that state changed, and no list of
subscribers exists. After this slice:

```lisp
(defun manage (wm)
  ...
  (case phase
    (:leaving ...)                    ; unchanged: no publish
    (:stopped)                        ; unchanged: no publish
    (t                                ; NIL or :REQUESTED
     ... the ordinary steps ...
     (send-focus wm)
     (publish-state wm)               ; new
     (when (wm-exit-requested wm)
       (send-exit-session wm)))))
```

`publish-state` runs in a sequence that started in phase NIL or `:requested`.
The `:requested` sequence is the last one that can change state, so the stop
path publishes the final state without a step of its own. The `:leaving` and
`:stopped` sequences, and `render`, never publish.

### What it does

```lisp
(defun publish-state (wm)
  "Hand subscribers the old and new snapshot when the state changed."
  (unless (restore-unsettled-p wm)
    (let ((old (wm-published-state wm))
          (new (state-snapshot wm)))
      (unless (and old (snapshot-equal old new))
        (setf (wm-published-state wm) new)
        (run-contained
         (mapcar (lambda (subscriber)
                   (lambda () (funcall subscriber old new)))
                 (wm-state-subscribers wm)))))))
```

- **`restore-unsettled-p`** is true while the WM holds a pending restore or
  `main`'s hold is on (§ Restore). Nothing is published then: the state before
  a restore is not real state, and publishing it would let the saver replace
  the file the restore is about to read from memory (DEC-202).
- **`state-snapshot`** (in `src/wm/`) builds a `snapshot`:
  - one `live-context` per context, in `wm-contexts` order, with the cell's
    tree and floating list by reference;
  - one `window-facts` entry per window in `wm-windows` that is adopted, not
    closed, and has an identifier, found in one pass over that list;
  - the primary seat's stored history, each occurrence's cell replaced by its
    context's id. With no live seat the focus is empty.
- **`snapshot-equal`** (in `src/model/`) compares two snapshots: trees
  and floating lists with `eq`; context scalars, window facts and the focus
  list by value.
- **Subscribers** are called in the order they were added, each inside
  `run-contained`, so a subscriber that signals is reported as a warning and
  stops neither the others nor the sequence.

Cost per sequence: one pass over the contexts, the windows and the focus
history, and no tree walk. A typical session has tens of each. A sequence
that changes nothing saved (pointer motion, a title) allocates the snapshot,
finds it equal, and drops it.

The focus list is compared by value, not with `eq` as DEC-196 says of
histories. The mapped list is a new list in every snapshot, and `mru-raise`
makes a new stored history even when the order is unchanged
(`src/model/lists.lisp:32`), so `eq` would publish, and write the file, on
every focus act that changes nothing.

### Subscribing

```lisp
(defun add-state-subscriber (wm function) ...)
(defun remove-state-subscriber (wm function) ...)
```

- A subscriber is a function of `(old new)`. `old` is NIL on the first
  publish.
- Both functions run on the WM thread; another thread uses `call-in-wm`. The
  list is WM state like any other (ADR-002).
- A WM can also be made with subscribers (`start :subscribers`). The saver is
  given this way, so it is in place before the first sequence and needs no
  call that could fail if river finishes early.
- **A subscriber added after a publish is called once, at once, with
  `(nil last)`**, where `last` is the last published snapshot. Without this a
  subscriber that registers after the first sequence could wait for a change
  that never comes. The state feed will register this way.
- A subscriber must return at once and do no I/O. It runs on the manage path
  (REQ-023). The persistence subscriber does one `put` into the handoff.

### What a subscriber may read

A snapshot is safe to read on any thread:

- its records are immutable;
- its trees and floating lists are immutable values;
- its window objects are keys only. A reader compares them with `eq` and
  reads none of their slots. Each window's facts are in the snapshot's `windows`.

A fact that is not in the snapshot does not reach persistence or the feed. A
later slice that adds such a fact adds it to the snapshot and to
`snapshot-equal`.

### Invariants

- At most one publish per manage sequence, after every state-changing step.
- No publish while a restore is unsettled.
- `wm-published-state` is the last snapshot handed out, or NIL before the
  first. Only `publish-state` writes it.
- A subscriber's failure never reaches `manage`.

### Tests this section owes

On a WM without river (`t/fixtures/wm.lisp`), driving `manage`:

- *a change is published once*: an edit to a tree, then a sequence, calls the
  subscriber once with the old and the new snapshot.
- *no change, no publish*: a second sequence with nothing changed calls
  nothing. A focus act that leaves the order as it was calls nothing.
- *each saved fact triggers a publish*: a rename, a policy change, a context
  switch, a window's box, an attribute write, a client zoom request, a focus
  change.
- *a late subscriber gets the last snapshot*.
- *a failing subscriber is contained*: the next subscriber still runs and the
  sequence completes.
- *nothing is published while a restore is unsettled*; the first publish
  after it carries the restored state.
- *the `:leaving` and `:stopped` sequences publish nothing*; the `:requested`
  one does.
- *a snapshot does not change when the WM does*: after a later edit, the old
  snapshot still holds the old tree.

<!-- doctrine:section sec-saver -->
## The file and the saver

This section covers where the file is, how a file is tied to one river
session, and the thread that writes it. Decisions: DEC-197, DEC-198, DEC-203,
and the set-aside half of DEC-202.

### The path

The file sits beside the control socket:

```
$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock    control socket (today)
$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state   restart state
$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state.tmp.XXXXXX   being written (mkstemp)
$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state.bad   set aside (§ Degraded starts)
```

```lisp
(defun runtime-file-path (xdg-runtime-dir wayland-display extension) ...)
;; "DIR/orrery-DISPLAY.EXTENSION", or NIL when either variable is unset or
;; empty. The same string DEFAULT-SOCKET-PATH builds today.

(defun default-state-path (xdg-runtime-dir wayland-display) ...)
```

- `default-socket-path` (`src/session/control.lisp:79`) builds the same
  string today. It is changed to call `runtime-file-path`, so the naming rule
  has one home. Its results do not change for any input.
- There is no environment override for the state path. The reader and the
  saver take the path as an argument; tests pass their own.
- With no path, `main` reports once, reads nothing and starts no saver.
  orrery runs as it does today.
- The directory must pass the control socket's existing check
  (`directory-problem`: owned by the user, mode 0700). A directory that fails
  it is treated as no path, with the reason reported. A display name that is
  itself a path gives a state path in a directory that does not exist, and
  ends here.

### Session identity

A file must be restored only by an orrery running under the river that wrote
it. river makes its Wayland socket anew at each start, so the socket file's
identity names the session.

```lisp
(defun session-identity (xdg-runtime-dir wayland-display) ...)
;; => (device inode seconds nanoseconds) of DIR/DISPLAY, not following a
;; link, from one statx(2) call; or NIL
```

- The header's `:session` holds these four integers. At start, `main`
  compares them with the socket's current values using `equal`.
- The change time has nanoseconds (DEC-198). `sb-posix` exposes only whole
  seconds, and a socket unlinked and bound again within one second can keep
  its device, inode and second. So all four values come from one alien call
  to `statx(2)`, and so from one moment. orrery runs only on Linux.
- The identity is read before `start` connects. A river replaced between the
  read and the connect is not guarded against: orrery runs under the river
  it connects to, and ends with it.
- A change to the socket file's metadata within a session (a `chmod`, say)
  changes its ctime. The cost is one fresh start, which is the safe direction.

**Assumption, verified by the integration test and not by reading:**
libwayland unlinks and binds the socket file at each compositor start, so a
new river's socket differs from the old one in at least one of the four
values. The test starts two headless rivers in turn and checks that a file
from the first is refused under the second.

The `statx` call is a C binding, so it lives in `src/foreign/statx.lisp`
(ADR-003's lowest layer), beside the existing Linux bindings.

### The handoff

The handoff is how the newest snapshot crosses from the WM thread to the
saver thread. It is model code (`src/model/handoff.lisp`): a mutex, a
condition variable, one slot and a closed flag.

```lisp
(defun make-handoff () ...)
(defun handoff-put (handoff value) ...)      ; replace the slot; wake the taker
(defun handoff-take (handoff) ...)           ; the value or NIL; empties the slot
(defun handoff-wait (handoff &key timeout) ...)
;; Wait until the slot is full or the handoff is closed, or TIMEOUT seconds.
;; => :full, :closed or :timeout
(defun handoff-wait-closed (handoff timeout) ...)   ; true when closed in time
(defun handoff-close (handoff) ...)          ; wake every waiter; puts still store
```

- `handoff-put` replaces an unread value. Only the newest state matters, so
  there is no queue.
- Each operation holds the mutex for a slot read or write and nothing else:
  no I/O, no encoding, no allocation beyond the wake. This is the same kind
  of sharing as the mailbox (`src/model/mailbox.lisp`), which the WM thread
  already locks once per sequence.
- With the mailbox, the gate and reply coordination, the handoff is the
  fourth object two threads share. REQ-027 and SPEC-001 § Concerns name it at
  reconcile.

### The saver

Session code (`src/session/saver.lisp`). It owns a thread, a handoff and the
path.

```lisp
(defun start-saver (&key path session (delay 1)) ...)   ; => saver
(defun saver-subscriber (saver) ...)   ; (lambda (old new) (handoff-put ... new))
(defun saver-set-aside (saver) ...)    ; mark: keep the present file as .bad
(defun stop-saver (saver &key (timeout 2)) ...)
```

The thread's loop:

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Coalescing: a snapshot is put
  Coalescing --> Writing: delay over, or closed
  Writing --> Idle: written, slot empty
  Writing --> Coalescing: a newer snapshot arrived, or the write failed
  Idle --> Final: closed
  Writing --> Final: closed
  Final --> [*]: write the newest snapshot it has, if any
```

- **Idle** waits on the handoff with no timeout.
- **Coalescing** waits `delay` seconds, or less if the handoff closes. A burst
  of changes becomes one write of the last state.
- **Writing** takes the slot and writes the file (below). The saver keeps
  the snapshot as *unwritten* until a write of it, or of a newer one,
  succeeds. After a failed write it waits `delay` and tries again with the
  newest it has. Without this, one transient failure followed by no further
  change would leave the file stale for good.
- **Final** runs once after `stop-saver` closes the handoff. It writes the
  newest snapshot it has, from the slot or still unwritten, at once, and the
  thread ends. `stop-saver` joins it for at most `timeout` seconds and
  reports if it has not ended.

`delay` is a keyword argument, not a global, so it adds no row to the
default-perturbation run (STD-001, POL-002). Tests pass a short delay.

While writes succeed, the file after a crash or a kill is at most `delay`
plus two writes old: a change that arrives during a write waits for that
write, the delay, and its own write. While writes fail, the file is as old
as the last success, and the failure has been reported.

### Writing the file

```lisp
(defun write-restart-state (snapshot session path) ...)
```

1. Encode the header and the snapshot to a string (the codec).
2. Make a temporary file beside `PATH` with `mkstemp` (`PATH.tmp.XXXXXX`).
   It is new, unique to this write, and has mode 0600. No two writers can
   share it: not two orrery processes that overlap for a moment, and not two
   savers in one image.
3. Write the text as UTF-8, `fsync`, close.
4. If the saver is marked to set the present file aside: unlink `PATH.bad`
   if there is one, make it a hard link to `PATH`, and clear the mark. If this fails, report
   it, clear the mark, and go on: a file that cannot be set aside must not
   stop saving.
5. Rename the temporary file to `PATH`. If any step failed, unlink it.

A reader sees the old file or the new one, never part of one, and `PATH`
is never absent between the steps: step 4 adds a second name and removes
none. A kill at any step leaves `PATH` whole. A kill between steps 2 and 5
leaves a temporary file behind; the runtime directory is cleared at logout.
An older writer that finishes after a newer one replaces newer state with
older; that needs two live savers on one path and is not guarded against.

The saver reads the mark after it has taken the snapshot to write. A mark
set on the WM thread before a publish is therefore seen by the write of that
publish.

**Failures.** Any error in a write is caught in the loop. It is reported on
`*error-output*` once when writes start failing and once when they succeed
again, through one function, `report-restart-state`, shared with the reader.
The saver keeps running; the WM thread never learns of it. The codec's notes
(a param it could not write) are reported when the set of notes changes.

### Who starts and stops it

Only `main` (DEC-203). The order, shown in full in § Restore:

1. `start-restored`, which `main` calls, starts the saver and then the WM,
   which is made with `saver-subscriber` among its subscribers. If the WM
   fails to start, `start-restored` stops the saver before it signals.
2. When the WM thread has ended, `main` calls `stop-saver`. The last
   `:requested` sequence has already put the final snapshot.
3. The call sits in `main`'s existing `unwind-protect`, before the control
   socket's stop. If `main` unwinds while the WM thread is still alive (a
   SIGTERM), the saver writes the newest snapshot it has at that moment.
   What the WM thread publishes afterwards is not written. This is an
   unclean end, and the file is as recent as REQ-039 asks of one.

A bare `start` starts no saver and reads no file.

### Invariants

- The WM thread does one `handoff-put` per publish and never waits for a
  write.
- `PATH` always holds a complete file or does not exist.
- The file's mode is 0600 from the moment its bytes exist.
- Only the saver thread writes or renames inside the runtime directory for
  this feature.
- Two things are shared with the saver thread: the handoff, and the
  set-aside mark, a boolean that the main thread or the WM thread sets and
  the saver thread reads and clears.

### Tests this section owes

Pure, the handoff (`t/handoff.lisp`):

- *put then take returns the value and empties the slot*; *a second put
  replaces the first*; *wait returns `:full` after a put from another
  thread*, *`:closed` after close*, *`:timeout` otherwise*.

Pure, paths and identity:

- *the state path for each combination of the two variables*, including a
  display name with a slash; *the socket path is unchanged* by the shared
  helper.

The saver, in a temporary directory with a short delay
(`t/saver.lisp`, fixture `with-saver` taking a per-test path):

- *a put is written after the delay*, and the file decodes to the same state.
- *a burst is one write of the last state*.
- *stop writes at once what is left*; *stop with an empty slot writes
  nothing*.
- *the file and the temporary file have mode 0600*.
- *a failing write is reported once, and once on recovery*: the directory is
  removed, then restored.
- *set aside*: with the mark set, the next write leaves the old bytes at
  `.bad` and the new state at the path; *a set-aside that fails is reported
  and the state is still written*.
- *a failed write is retried*: after one failure and no further put, the
  file appears once the directory is back.
- *stop writes an unwritten snapshot* left by a failed write.

<!-- doctrine:section sec-restore -->
## Restore

This section covers the start of an orrery that finds a file: what `main`
does before the WM thread exists, why the restore waits, and how the WM turns
a saved state back into contexts, cells and window facts. Decisions:
DEC-195, DEC-200, DEC-203, DEC-201.

### Current and target

Today `main` starts the WM thread, the control socket, and then loads the
init file. river's first manage sequence arrives at once, and
`adopt-new-windows` puts every window river has into the one context made at
construction.

After this slice the same first sequence adopts nothing. The restore waits
for the init file, because a saved tree may name a rule the init file
defines. Then one sequence rebuilds the saved contexts around river's
windows, and adopts whatever is left.

### What `main` does

```lisp
(defun start-restored (path session &key (display ...) (delay 1)) ...)
;; Start the saver for PATH, read the file, and start the WM held, with what
;; was read and with the saver subscribed. With a NIL path: a held WM and no
;; saver. If the WM fails to start, stop the saver, then signal.
;; => (values wm saver)

(defun main ()
  (setf *skip-wm-errors* t)
  (start-slynk)
  (multiple-value-bind (wm saver)
      (multiple-value-call #'start-restored (restart-store))
    (let ((server (call-reporting-failure "starting the control socket"
                                          #'start-control-socket)))
      (unwind-protect
           (progn
             (load-init-file)
             (release-restore-hold wm)
             (sb-thread:join-thread (wm-thread wm) :default nil))
        (when saver (stop-saver saver))
        (when server (stop-control-socket server)))
      (sb-ext:exit ...))))
```

`start-restored` is the whole of the composition, so the integration test
calls the same function `main` does, with its own path. Inside it:

```lisp
(let* ((saver (and path (start-saver :path path :session session :delay delay)))
       (saved (and path (read-restart-state path session saver)))
       (wm (start :display display
                  :restore saved
                  :hold t
                  :subscribers (and saver (list (saver-subscriber saver)))
                  :on-restore-failed (and saver
                                          (lambda () (saver-set-aside saver))))))
  (values wm saver))
```

- **`restart-store`** resolves the path and the session identity from the
  environment (§ The file and the saver), as two values. With no usable path
  it reports once and returns NIL: no saver, no restore.
- **The saver starts before the WM**, so the WM can be given a way to mark a
  failed restore and can be made with the saver subscribed. Its thread idles
  until the first put. DEC-197 says "started after the WM"; what that
  protects is unchanged: the saver receives nothing until the WM runs, and
  is stopped after it.
- **`read-restart-state`** opens the file, reads and checks the header,
  decodes the body, and reports the outcome. It returns a saved state or
  NIL. On an unreadable or malformed file it marks the saver to set the file
  aside. § Degraded starts lists every outcome.
- **`start`** gains four keyword arguments and passes them to the WM. It
  seeds the minter with `saved-state-ids` of the saved state before
  anything is minted (DEC-085), so no id made in this process can collide
  with a saved one. `start` itself reads no file.
- **`release-restore-hold`** posts one item to the WM's mailbox and requests
  a manage sequence. It does not go through `call-in-wm`, whose caller may
  abandon the call after a timeout; the release must never be dropped. If the
  WM has already stopped, it does nothing.

### The hold

The WM has two new slots:

| slot | value | written by |
|---|---|---|
| `pending-restore` | a saved state, or NIL | construction; `settle-restore` clears it |
| `held-p` | true from construction until released | construction; `release-restore` clears it |

`restore-unsettled-p` is true when either is set.

```mermaid
stateDiagram-v2
  [*] --> HeldPending: main, file read
  [*] --> Held: main, no usable file
  [*] --> Pending: bare start, given a state
  [*] --> Settled: bare start
  HeldPending --> Settled: release, restore applied or failed
  Held --> Settled: release
  Pending --> Settled: first manage, restore applied or failed
  Settled --> [*]
```

While held:

- manage sequences run as usual, the mailbox included, so a `call-in-wm` from
  the init file does not block;
- **no window is adopted**. Windows stay as river left them, as they were
  while no orrery ran;
- nothing is published (§ The publish point).

`main` always holds, with or without a file. A start is then the same in both
cases: windows are adopted once the init file has loaded, so the policy and
rules it sets apply to them.

**Init forms that change WM state run before the restore and are replaced by
it.** A context the init file makes or names is discarded when a saved state
applies. The README's init-file section says so.

**A stop ends the wait.** Once a stop has been requested (`wm-stopping` is
not NIL), `settle-restore` and `release-restore` do nothing. The restore
stays unsettled, so nothing is published and the file stays as it was: the
next start restores from it. Without this rule a release that arrives in the
`:leaving` sequence would install the restore in a sequence that neither
arranges nor publishes.

**An init file that never returns never releases the hold.** No window is
adopted, and no key is bound either, since bindings come from the same file:
the session is already unusable. No timer bounds the hold. The README says
the init file must return.

### Where the restore runs in a sequence

```lisp
(defun manage (wm)
  (let ((phase (wm-stopping wm)))
    (clear-ended-drags wm)
    (settle-restore wm)                        ; new: before the mailbox
    (run-contained (take-all (wm-mailbox wm)))
    (case phase
      ...
      (t
       ...
       (reap-closed-windows wm)
       (unless (wm-held-p wm)                  ; new condition
         (adopt-new-windows wm))
       (tidy-contexts wm)
       ...))))

(defun release-restore (wm)                    ; the mailbox item main posts
  (unless (wm-stopping wm)
    (setf (wm-held-p wm) nil)
    (settle-restore wm)))

(defun settle-restore (wm)
  "Apply the pending restore unless held or stopping; clear it whether or not
it applied."
  ...)
```

- With no hold (a bare `start` given a state), `settle-restore` applies at
  the start of the first sequence, before the mailbox, so everything queued
  sees restored state (DEC-195).
- With the hold, the release is itself a mailbox item. It clears the hold
  and applies the restore there and then, on the WM thread, inside the
  sequence. Items queued before it ran against the old state; items after it
  see the restored one. The ordinary steps that follow in the same sequence
  (adoption, tidy, arrange, focus, publish) all see restored state.
- Either way the restore applies in a sequence where river has announced its
  windows: river sends every surviving window, with its identifier, and every
  seat before the first `manage_start` after a WM binds
  (`river/WindowManager.zig:334-343`, `river/Window.zig:428-476`).

### Applying a restore

`settle-restore` takes the pending state out of the slot first, then calls
`apply-restore` inside a handler. Whatever happens, the slot is empty
afterwards, so publishing resumes.

`apply-restore` has two halves. The first builds everything as new values and
touches no WM state. The second installs them.

```mermaid
flowchart TB
  A["index river's windows by identifier"] --> B["match saved window facts"]
  B --> C["per saved context: build tree and floating list; drop unmatched; normalise; make cell and context"]
  C --> D["map saved focus to occurrences; drop what no cell holds"]
  D --> E{"built without error?"}
  E -- no --> F["report; call on-restore-failed; leave the WM as constructed"]
  E -- yes --> G["install: window facts, contexts, primary seat's history"]
  G --> H["greet matched windows"]
  H --> I["mark the sequence's adoption quiet"]
```

**Build (no writes):**

1. **Index.** Every window in `wm-windows` that is new, not closed and has an
   identifier, by identifier.
2. **Match.** Saved window facts whose identifier is in the index are *matched*.
   Facts with no window is a window that closed while no orrery ran.
3. **Contexts.** For each saved context, in saved order (most recently used
   first):
   - `tree-from-saved` with `resolve-window` reading the index and
     `resolve-rule` as below; then `normalise`, which removes containers left
     empty and keeps container ids;
   - `floating-from-saved` likewise;
   - a new cell from the WM's minter holding that tree and floating list; a
     new context with the saved id, ordinal, name, policy and `visited-p`.
4. **Focus.** Each saved `(context-id . identifier)` becomes
   `(cell . window)` when the context exists, the window is matched and that
   cell holds it. Others are dropped. Order is kept.

`resolve-rule` finds the package, then the symbol with `find-symbol`, and
accepts it only when it names a function: fbound, and neither a macro nor a
special operator. A name that is still interned but no longer names a
function would otherwise resolve and then fail in every arrange. An unresolved rule takes the default rule, the first of `*rules*`,
as a new cell does, and is reported with the container's id.

**Install (cannot fail part-way, in normal operation):**

5. Each matched window takes back its saved orrery id, floating box,
   attributes and the two client zoom requests. The id slot gains this one
   writer, `restore-window-id`; nothing else may call it, and it runs only on
   windows that are not yet adopted, so no one has seen the id minted at
   announcement.
6. `wm-contexts` becomes the built list. The contexts made at construction
   are dropped; they hold no window, since nothing has been adopted.
7. The primary seat's stored history becomes the mapped focus. Every live
   seat's `sent-focus` is set to a value that equals no window and is not
   NIL, so `send-focus` states the focus in this sequence even when there is
   none. river keeps its own keyboard focus while no WM runs
   (`river/Seat.zig:1016`); without this, a restored current context with no
   window would leave the keyboard on a window that is now hidden.
8. Each matched window's new mark is cleared. This is still a slot write:
   after it, no later step can mistake a matched window for a new one and
   place it.
9. **Greet.** Each matched window then gets what adoption sends a new window
   (`set_tiled`, `use_ssd`, `set_capabilities`), through `greet-window`,
   taken out of `adopt-new-windows`, which now calls it too. A send that
   fails is contained and reported; the arrangement is already installed. A
   matched window is never *placed*: it is already where the saved state put
   it, and a matched window that no cell holds stays an orphan, as it was.
10. **Adopt the rest, quietly.** The windows still marked new are the ones
    that opened while no orrery ran. The sequence's ordinary adoption step
    places them, after `reap-closed-windows` as always, so a window that
    opened and closed during the hold is reaped and never placed.
    `apply-restore` only asks that this one adoption be quiet: it sets
    `wm-quiet-adoption-p`, which `adopt-new-windows` reads and clears. A
    quiet adoption places a window by the context's policy, using the seat's
    focus as the anchor, and then remembers it last in the seat's history
    where an ordinary adoption would focus it. The restored focus stands.
    REQ-039 asks both that focus is as before and that such a window joins
    as a new window; this satisfies both. When the current cell has no
    history at all, the first such window becomes the focus, as the first
    remembered window does today.

The ordinary steps then run. `tidy-contexts` drops an unnamed context that
lost every window. `arrange` shows the zoom that the restored marks and
requests resolve to and informs each client; `informed-zoom` started empty,
so every client is told. `send-focus` sends the restored focus.
`publish-state` publishes the restored state, and the saver writes it.

### What a failed restore leaves

If the build half signals, nothing was written: the WM has the contexts it
was constructed with. `settle-restore` reports the condition, calls
`on-restore-failed` (which marks the saver to set the file aside), and
returns. The same sequence then adopts every window as new, with focus, as a
fresh start does.

The call to `on-restore-failed` happens on the WM thread before the sequence
publishes. The saver therefore sees the mark before it sees the first
snapshot, and keeps the failed file as `.bad` before it writes
(§ The file and the saver, step 4).

### River below protocol v4

A river that binds `river_window_manager_v1` below version 4 sends no
identifiers. The index is empty, so every leaf is dropped: contexts, names,
order and policies are restored; every window joins as new. It is reported
once. Nothing else differs. Saving still works, and writes no leaves.

### The identifier

```lisp
(defmethod river-window-v1-identifier ((proxy river-window-v1) identifier)
  (setf (window-identifier (window-of proxy)) identifier))
```

river sends it once, right after the window is announced and before the
sequence's `manage_start` (protocol l.1085-1106). The slot is written once
and never again.

### Known limits

- **A zoom request made in the gap between announcement and restore is
  overwritten.** If a client asks to leave fullscreen after river has
  announced it to the new orrery and before the restore applies (the init
  file's load time), the saved request replaces the newer one. The user
  toggles fullscreen to correct it.
- **Only the primary seat's history is restored.** river re-announces seats,
  but a second seat has no key that is known to survive (DEC-195).
- **An id of a window that closed before the restart may be reissued**, since
  the minter is seeded only with ids in the file (DEC-193).
- **An edit that runs in the stop's last sequence is not saved.** `manage`
  drains the mailbox before it branches on the stop phase, so a command that
  arrives after the `:requested` sequence still runs, in the `:leaving`
  sequence, which does not publish (DEC-196). The window is the few
  milliseconds between the two sequences of a stop.

### Invariants

- A restore applies at most once per process, on the WM thread, in a manage
  sequence, before any window is adopted.
- After a `settle-restore` that was neither held nor stopped, `pending-restore`
  is NIL.
- A restore either installs every context, fact and the history, or installs
  nothing.
- Every container id and context id in the WM after a restore came from the
  file or from the seeded minter; none appears twice.
- No window is in a cell twice, and no restored occurrence names a window its
  cell does not hold.

### Tests this section owes

On a WM without river (`t/fixtures/wm.lisp`), with windows made by
`identified-window` and a saved state made by the `saved-state` builder:

- *a restore rebuilds contexts*: ids, ordinals, names, policies, `visited-p`,
  the most-recently-used order and the current context.
- *matched windows return to their leaves and floats*, in every context that
  held them; container ids are the saved ones.
- *a matched window takes back its id, box, attributes and zoom requests*.
- *a window that closed in the gap leaves no gap*: its leaf is gone, an
  emptied container is removed, an emptied unnamed context is tidied, a named
  one stays.
- *a window that opened in the gap joins the current context and does not
  take the focus*.
- *a saved orphan stays an orphan* and keeps its id.
- *focus is as before*: the focused window, and the active child of a tabbed
  container, in the current and in a hidden context.
- *a restore into an empty current context clears the seat's focus at river*.
- *an unknown or unbound rule falls back to the default rule*, reported, with
  membership and order kept. The test binds `*rules*` (STD-001).
- *a rule defined after the WM starts and before the release resolves*: the
  reason for the hold.
- *below v4*: no window has an identifier; named contexts return, windows
  join as new.
- *a failing restore leaves the constructed contexts*, calls
  `on-restore-failed` once, and the sequence adopts normally.
- *while held, a sequence adopts nothing*; after release, the restore applies
  in the releasing sequence and adoption follows it.
- *a window that opened and closed during the hold is never placed*.
- *a release after a stop was requested applies nothing and publishes
  nothing*.
- *a greeting that fails leaves the arrangement installed* and places no
  matched window.
- *a release with no pending restore* just starts adoption.
- *the minter never issues a saved id*.

<!-- doctrine:section sec-degraded -->
## Degraded starts

REQ-039 asks that a saved state that is missing, unreadable, incompatible or
from an earlier river session is reported, and that startup never fails
because of it. This section lists every such case in one place. Decisions:
DEC-199, DEC-202.

### The cases

| case | found by | orrery starts | the file | reported |
|---|---|---|---|---|
| No usable path: a variable unset, or a runtime directory that is missing or fails the ownership check | `restart-store` | as today: no restore, no saving | none | once, with the reason |
| No file | `read-restart-state` | fresh | written by the first save | once |
| Unreadable: not a regular file, an I/O error, a reader error, a malformed header or body | `read-restart-state` | fresh | **set aside** as `.bad` | once, with the reason |
| Another format | the header | fresh | replaced by the first save | once, with both numbers |
| Another river session | the header | fresh | replaced by the first save | once |
| The restore's build half signals | `settle-restore` | fresh, with the contexts made at construction | **set aside** as `.bad` | once, with the condition |
| river below protocol v4 | `apply-restore` | partial: contexts, names, order and policies; every window joins as new | saved as usual | once |
| A rule that does not resolve to a function | `tree-from-saved` | restored, that container under the default rule | saved as usual | once per container |
| A write fails | the saver | not affected | the last good file stays | once, and once on recovery |

"Fresh" means what orrery does today: one context, every window adopted into
it. In every case but the first the session then saves, so the next restart
has a file. If the path itself cannot be written (a directory sits there,
say), the saver reports that as a failing write.

### Order of the checks

```mermaid
flowchart TB
  P{"usable path?"} -- no --> N["report; run without the feature"]
  P -- yes --> F{"file exists?"}
  F -- no --> X["report; fresh"]
  F -- yes --> H{"header reads?"}
  H -- no --> B["report; mark set aside; fresh"]
  H -- yes --> V{"format matches?"}
  V -- no --> X
  V -- yes --> S{"session matches?"}
  S -- no --> X
  S -- yes --> D{"body decodes?"}
  D -- no --> B
  D -- yes --> R["pending restore"]
```

The format is checked before the session, and both before the body is read.
A file from another version or another session is never decoded.

### Setting a file aside

Two cases keep the file: an unreadable one, and a readable one whose restore
failed. In both, orrery is at fault or the file is damaged, and its content
is the evidence. The other bad cases are valid files for another session or
version and are not kept.

- The mark is `saver-set-aside`. `read-restart-state` sets it for an
  unreadable file; the WM's `on-restore-failed` sets it for a failed restore.
- The saver acts on the mark just before its next write: it gives the file a
  second name, `PATH.bad`, then renames the new file over `PATH`. If it
  cannot, it reports that and saves anyway.
- `read-restart-state` checks with `lstat` that the path is a regular file
  before it opens it. Opening a FIFO, say, would block the start.
- One `.bad` file is kept. A later one replaces it.
- The report names the `.bad` path.
- Until that first write the file stays under its own name. If orrery ends
  before then, the next start reads the same file and reports it again.

### Reporting

Session code reports through one function, in the manner of
`report-control-socket`:

```lisp
(defun report-restart-state (control &rest arguments) ...)
;; one line on *ERROR-OUTPUT*, beginning "orrery: restart state: "
```

Code on the WM thread (`settle-restore`, `apply-restore`) is below the
session layer and cannot call it (ADR-003). It uses `warn` with the same
prefix, as the WM's other steps do.

Each case is reported once per start. Nothing is reported on a start that
restores cleanly, except the count of windows that did not come back, when
there are any.

### Getting out of a bad state

A saved state that restores without error but misbehaves is restored again on
every restart. The way out is to delete the file and restart orrery. The
README says so, and names the path.

### Tests this section owes

Pure, over `read-restart-header` and `decode-restart-state`:

- *each unreadable shape gives a problem*, never a signal (shared with
  § The restart state).
- *a header of another format, and of another session, is refused before the
  body is read*: the body after it is malformed and is not reported.

Session, in a temporary directory:

- *no path*: with either variable unset, nothing is read or written and one
  line is reported.
- *no file*: fresh, one line.
- *an unreadable file is set aside*: after the first save, `.bad` holds the
  old bytes and the path holds a valid file.
- *a path that is not a regular file* is reported and does not block the
  start.
- *a file of another format or session is replaced*, and no `.bad` appears.
- *a failed restore sets the file aside* (the WM half is in § Restore).

<!-- doctrine:section sec-verification -->
## Verification

Each section above lists the tests it owes. This section says how they are
split, what shared support they need, and what closes the slice.

### Where each kind of behaviour is tested

Decisions are tested as pure functions. One integration test covers what
nothing else can: a real river, a real restart.

| level | what | file |
|---|---|---|
| pure, model | codec round trip, every malformed shape, the restricted reader, rule and window resolution, `snapshot-equal`, the header check | `t/restart-state.lisp` |
| pure, model | the handoff | `t/handoff.lisp` |
| WM without river | `state-snapshot`, `publish-state`, subscribers, the hold, `settle-restore`, `apply-restore`, adoption after a restore | `t/restore.lisp` |
| session, temporary directory | paths, session identity, `read-restart-state` outcomes, the saver's loop and write, set aside | `t/saver.lisp` |
| integration, headless river | one restart, end to end; a second river refuses the first one's file | `t/restart-headless.lisp` |

### The integration test

It follows `keymap-survives-restart` (`t/bindings.lisp:96`), which already
stops and starts orrery under one headless river.

*the arrangement survives a restart*:

1. Under one headless river, call `start-restored` with a path in the test's
   temporary directory and a short delay, then release the hold.
2. Open test windows; make two named contexts; move a window; set a rule and
   a param; float a window; focus a chosen window.
3. Record the arrangement as a saved state: take a snapshot on the WM thread
   and pass it through the codec. A saved state names windows by identifier,
   so it can be compared across the restart, and it holds everything REQ-039
   names: ids, rules, params, weights, marks, boxes, policies, order, focus.
   Also record, read directly from the WM, the context names in order and
   the focused window's identifier, so the check does not rest on the codec
   alone.
4. **Before any stop**, wait for the file and check that it decodes to the
   recorded state. This is the witness that state reaches disk while orrery
   runs, which REQ-039's crash criterion needs.
5. Stop orrery and the saver.
6. Call `start-restored` again with the same path; release the hold.
7. Check that the same recordings, taken again, are equal.

*a file from another river is refused*: write a file under one headless
river, with the identity `restart-store` reads from that river's real
socket. End that river and start a second. Check that the file is valid for
the first identity, that under the second `start-restored` reports another
session and starts fresh. This is the check on the assumption that a new
river's socket differs.

What the integration test does not show: that river applies a `clear_focus`
by taking the keyboard from a hidden window. The WM-level test shows the
request is sent.

### Shared support

Under `t/fixtures/`, one helper per idea (STD-003):

- a **`saved-state` builder**: a saved state from a short literal, with
  defaults for what a test does not care about;
- a **snapshot builder** on a fixture WM;
- **`with-state-path`**: a per-test path in a fresh temporary directory;
- **`with-saver`**: a saver on that path with a short delay, stopped on exit;
- **`with-restored-orrery`**: `start-restored` and its stop, for the
  integration test.

`identified-window` (`t/fixtures/wm.lisp:237`) already makes a window with
an identifier.

### Rules the tests follow

- **STD-001.** No test reads a shipped default. A test that needs the default
  rule binds `*rules*`; one that needs a policy binds
  `*new-window-policy*`.
- **STD-002.** Tests state behaviour: "the arrangement after a restore
  equals the one saved", never the text of the file.
- **No new global.** The delay, the path and the session are arguments. So
  the default-perturbation run gains no row, and must stay green (POL-002).
- **POL-001.** The new files compile with zero warnings.

### Evidence for closure

- every test listed in the sections above, passing: `just gate` and
  `just integration` green;
- `just perturb` green;
- a zero-warning build;
- the existing context-switch timing witness (`t/context-headless.lisp`)
  run with a saver subscribed, still inside REQ-023's bound;
- the layers check (`scripts/layers.lisp`) passing with the new files;
- by hand, once: in the daily session, `(orrery:stop)` and observe the
  arrangement return (REQ-039's own scenario).

<!-- doctrine:section sec-impact -->
## Code impact and governance

### Code impact

Paths and the change each takes. The sections above name the functions; this
table is the index.

| path | change |
|---|---|
| `src/model/restart-state.lisp` (new) | the types (`context-facts`, `window-facts`, `snapshot`, `live-context`, `saved-state`, `saved-context`), `encode-restart-state`, `read-restart-header`, `decode-restart-state`, `saved-state-ids`, `tree-from-saved`, `floating-from-saved`, `snapshot-equal`, the restricted readtable |
| `src/model/handoff.lisp` (new) | the handoff |
| `src/foreign/statx.lisp` (new) | the `statx(2)` binding: device, inode, change time with nanoseconds |
| `src/model/tree.lisp` | the type `new-window-policy`, beside `policy-position` |
| `src/wm/wm.lisp` | window slot `identifier`; the id slot gains its one writer, `restore-window-id`; WM slots `pending-restore`, `held-p`, `on-restore-failed`, `quiet-adoption-p`, `published-state`, `state-subscribers`; `manage` calls `settle-restore` and `publish-state` and adopts only when not held; `greet-window` taken out of `adopt-new-windows`, which skips closed windows and honours a quiet adoption |
| `src/wm/restore.lisp` (new) | `state-snapshot`, `publish-state`, `add-state-subscriber`, `remove-state-subscriber`, `restore-unsettled-p`, `release-restore`, `settle-restore`, `apply-restore` |
| `src/wm/context.lisp` | `place-in-context` gains `:focus`, so a quiet adoption keeps the anchor and remembers the window; a way to make a context with a given id, ordinal and cell |
| `src/wm/cell.lisp` | a cell can be made with a given floating list |
| `src/river/river.lisp` | the `identifier` event handler |
| `src/session/restart-state.lisp` (new) | `runtime-file-path`, `default-state-path`, `session-identity`, `restart-store`, `read-restart-state`, `write-restart-state`, `report-restart-state` |
| `src/session/saver.lisp` (new) | `start-saver`, `saver-subscriber`, `saver-set-aside`, `stop-saver`, the loop |
| `src/session/control.lisp` | `default-socket-path` uses `runtime-file-path` |
| `src/session/session.lisp` | `start` gains `:restore`, `:hold`, `:subscribers`, `:on-restore-failed` and seeds the minter; new `release-restore-hold` |
| `src/session/main.lisp` | `start-restored`; `main` calls it, releases the hold after the init file, and stops the saver |
| `src/packages.lisp`, `orrery.asd` | the new files and names |
| `README.md` | the restart paragraph no longer says the layout is lost; the init-file section says its WM-state changes are replaced by a restore and that it must return; the state file's path, the `.bad` file, and how to start fresh |
| `t/` | per § Verification |

Nothing in `src/commands/` changes. No command, query or key binding is
added.

### How the binding rules are met

| rule | how this design meets it |
|---|---|
| ADR-001: a Common Lisp client of river | one more river event is handled; no new process or protocol |
| ADR-002: the WM thread owns all state | restore and publish run inside `manage`; subscribers are registered on the WM thread; the saver receives immutable snapshots through the handoff and reads no WM struct |
| ADR-003: pure decisions below, thin appliers above | codec, equality, tree building and the handoff are model code; `src/wm/restore.lisp` gathers and installs; files and threads are session code |
| ADR-004: a stored tree, derived geometry | only stored state is saved; no geometry; a rule is saved by name and resolved late |
| ADR-005: a window in many cells | membership is saved per cell; a window's facts are saved once |
| REQ-039 | § The restart state (criteria 1 to 3), § Restore (criterion 4), § Degraded starts (5), § The file and the saver (6, 7) |
| REQ-023: key paths under 50 ms | a publish is one pass over contexts, windows and history, and one slot write; encoding and I/O are on the saver thread |
| REQ-021: bad input is reported, the session goes on | § Degraded starts |
| POL-001, POL-002, STD-001 to STD-003 | § Verification |

### Refinements of the decisions

Drafting changed these details. Each keeps its decision's intent.

| decision | says | this design |
|---|---|---|
| DEC-194 | printed under `with-standard-io-syntax`, read with `*package*` bound to `KEYWORD` | the package is bound on both sides, or `nil` reads back as a keyword; a restricted readtable, since `#S` and `#n=` act even with `*read-eval*` nil; a rule is two strings, not one |
| DEC-195, DEC-200 | restore applies first in the releasing sequence | the release is a mailbox item and applies the restore itself; a matched window is greeted, not placed; windows new since the gap are adopted without taking the focus |
| DEC-196 | histories compared with `eq` | the focus list is compared by value |
| DEC-196 | subscribers added and removed | a late subscriber is called once with the last snapshot |
| DEC-197 | the saver starts after the WM | it starts before, and the WM is made with it subscribed |
| DEC-193, DEC-194 | "the same shapes with identifier strings at leaves" | two types, `snapshot` and `saved-state`, sharing their fact records; the text also admits finite floats and `t` |
| DEC-194 | a fallback rule keeps shape and membership | membership and order; normalisation may collapse the container |
| DEC-195 | unmatched leaves pruned with the existing removal | dropped while the tree is built: an unmatched leaf has no window to remove |
| DEC-196 | leaves read off-thread through `window-id` | no window slot is read off the WM thread; facts are copied into the snapshot |
| DEC-197 | writes a temporary file, renames it | the temporary file is made by `mkstemp`; a failed write is retried |
| DEC-197, DEC-203 | a SIGTERM is covered by the final write | the saver writes the newest snapshot it has when `main` unwinds; later publishes are lost |
| DEC-198 | the socket file's identity | read by one `statx` call |
| DEC-202 | with no file, publishing starts at the first manage | `main` always holds, so publishing starts at the release |
| DEC-200 | the restore applies on release | not once a stop has been requested; the file is then left as it was |
| DEC-202 | a kept file is renamed to `.bad` | it is hard-linked to `.bad`, so the path is never absent |
| DEC-202 | the restore outcome reaches the session layer | through `on-restore-failed`, which sets the saver's mark before the sequence publishes |

### Records to change at reconcile

| record | change |
|---|---|
| ADR-002, REQ-027, SPEC-001 § Concerns | ADR-002 says the mailbox is the only shared state. Name the shared objects as they are: mailbox, gate, reply coordination, the handoff (immutable values only, DEC-197) and the saver's set-aside mark |
| SPEC-001 § Manage sequence | add `settle-restore` at the start, the condition on adoption, and `publish-state` at the end |
| SPEC-001 § Startup, § Shutdown | the read, the hold and its release; the saver's stop |
| DEC-173 (proposed) | its "the feed broadcasts from the write funnel" consequence is superseded by DEC-196 |
| DEC-085, DEC-090 | ids now cross a process boundary; the file is a second holder of the id format |
| DEC-193 to DEC-203 | the refinements above, as notes |
| PRD-001 § 6 Startup and Failure | the restore step and its degraded cases |
| IMP-008 | subscribe to `publish-state`; build no seam of its own |
| REQ-039 | status, with its coverage evidence |

### Open at the end of design

- **A zoom request in the gap** between announcement and restore is
  overwritten by the saved one (§ Restore, Known limits). Accepted as a
  limit; no backlog item.
- **An edit in the stop's last sequence** is not saved (§ Restore, Known
  limits). Publishing in the `:leaving` sequence would close it, against
  DEC-196's wording; left for the review to decide.
- **A second seat's history** is not restored (IMP-075's scope).
- **Persistence at the nested REPL**: a non-exiting use of `start-restored`
  already gives it; no command is added for it.

