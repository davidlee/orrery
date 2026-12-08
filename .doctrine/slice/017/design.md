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
    restore["settle-restore"]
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
- `settle-restore` and `publish-state` run on the WM thread, inside `manage`.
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
  W->>W: manage: settle-restore, adopt the rest, arrange, focus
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
| drain | how `manage` runs the mailbox: one item at a time, so an item that unwinds loses only itself; when an item's run leaves abnormally with items still queued, it calls `on-stranded` if it was given one; `manage` gives one that asks for one more sequence, except in a sequence that started `:stopped` (§ The publish point) |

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
  saved -->|"settle-restore (L2, WM thread)"| wm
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
  values (ADR-004), so taking a snapshot walks no tree, except one
  iterative membership walk for a window still marked new (§ The publish
  point).
- `window-facts` copies the window's facts. The saver thread therefore reads
  no slot of a window struct: it finds a leaf's identifier through the
  snapshot's `windows`, by `eq` on the window.
- There are facts for every open, adopted window that has an identifier,
  whether or not a cell holds it, and for a window still marked new that a
  cell already holds (an interrupted adoption, § The publish point). A window in no cell (an orphan, after a
  detach) keeps its id and facts across the restart and stays an orphan.
- `focus` is the primary seat's *stored* history, each occurrence
  `(cell . window)` mapped to `(context-id . window)`.
- Strings and param values are held by reference, under the tree's existing
  rule that stored values are never modified.

**Text.** One file, two forms: a header, then the body. Both are plain data:
lists, strings, integers, ratios, finite floats, keywords, `t` and `nil`.
Two bounds hold for every file: at most `+restart-state-max-bytes+` (16 MiB)
of text, and trees at most `+restart-state-max-depth+` (64) containers deep.
Live state stays far inside both; they exist so that reading a file has a
known cost (§ The codec, Reading).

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

- A child is `(weight marks item)`. An item is an identifier string, the
  keyword `:gone`, or a `(:container id rule params children)` list.
  `:gone` stands where a tree held a window that has no facts (below).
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
;; => the container tree, the notes, and true when it dropped a leaf or a
;; container fell back to the default rule.
(defun floating-from-saved (saved-entries resolve-window) ...)

(defun snapshot-equal (a b) ...)   ; § The publish point
```

> Note (2026-12-08, SL-019 reconcile, REV-024): SL-019 bumped `+restart-state-format+` to 2: params became one entry per rule.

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
of these characters outside strings.

The standard reader still recurses once per level of list nesting. A file
nested a few hundred thousand levels deep exhausts the control stack inside
`read`, and the condition SBCL signals then is a `storage-condition`, not a
reader error. So the session's reader (§ Degraded starts) refuses a file over
the size bound before it reads, and treats any `restart-state-fault` (every
`serious-condition` but an interrupt) signalled while reading or decoding as
an unreadable file. The codec does not try to
bound the reader's recursion itself.

**One domain, two users.** What may be written and what is accepted on
reading are one set of predicates in the codec: `restart-datum-p` (a plain
datum, as above), `param-entry-p` (a keyword key and a plain datum value),
and the bounds. The encoder filters with them and the decoder checks with
them, so the two cannot drift apart.

**Encoding** runs on the saver thread. It is total, and it says what it
leaves out:

- A window with no facts has no key: river gave it no identifier, or it
  has closed and not yet been reaped (a `:leaving` or failed sequence
  publishes before `reap-closed-windows` would run). Its leaves, its
  floating entries and its focus entries are left out, **but a leaf of it
  in a tree is written as `:gone`**, keeping its place. The encoder does not
  prune or normalise: normalising reads each rule's traits, which are
  mutable WM state, and the encoder runs on the saver thread (ADR-002). The
  restore drops a `:gone` leaf as it drops an unmatched one, so its rule
  (normalise when it dropped something, § Building trees) runs on the WM
  thread with live traits, and the tree comes back as reaping would have
  left it.
- A param entry that fails `param-entry-p` (a function value, an infinite
  float, a symbol value that is not a keyword, or a key that is not a
  keyword, such as a user rule's `cl-user::gap`) is left out, and noted with
  its key.
- A rule that has no home package cannot be named. It is written as `nil`,
  which restores as the default rule, and noted.

What the encoder cannot filter entry by entry (a tree deeper than the bound,
a text over the size bound, a state that some step left inconsistent) is
caught by the saver, which decodes each text before it writes it
(§ The file and the saver). Every file the saver writes therefore decodes.

**Decoding** never signals past the reader. The session's reader wraps the
read in `handler-case` for `restart-state-fault` (§ Degraded starts); the
decoder itself checks what was read and returns a saved state or a problem
string. It checks:

- *atoms*: any symbol other than a keyword, `t` or `nil` is a problem;
- *contexts*: at least one; each has a string id, a positive integer
  ordinal, a string or nil name, and a policy that is nil or satisfies the
  type `new-window-policy`; no two share an id or an ordinal, and no two
  named ones share a name (any number may be unnamed);
- *trees*: each is a `:container` list with a string id, a rule that is nil
  or two strings, a params plist whose every entry passes `param-entry-p`,
  and well-formed children, at most `+restart-state-max-depth+` deep; each
  child's item is an identifier string, `:gone`, or a container; each
  weight is a positive rational; marks satisfy `marks-p`;

  > Note (2026-12-08, SL-019 reconcile, REV-024): since SL-019, params are nested, a plist of
  per-rule entries: `params-problem` requires the `params` type and, per
  entry, keyword keys and plain-data values. The encoder filters per param
  inside each entry, reporting a dropped param with its rule's key.

- *membership*: within one context, no identifier appears twice across the
  tree and the floating list; every identifier in a tree or a floating list
  has window facts; every identifier in a floating list has a box;
- *windows*: each has a string identifier and id, a box that is nil or four
  rationals with positive width and height, attributes that pass
  `attribute-record-p`, and boolean flags; no two share an identifier or an
  id;
- *ids*: each is a string in the minter's alphabet (the decoder is the
  second holder of the id format, DEC-090), and no id appears twice across
  contexts, containers and windows;
- *focus*: a list of `(string . string)`.

`new-window-policy` is a new type, `(member :first :last :after-focused)`,
defined beside `policy-position` (`src/model/tree.lisp:351`), which is the
one place that lists the policies today.

> Note (2026-12-08, SL-019 reconcile, REV-024): SL-019 adds `:first-in-focused` to the type (CHR-024).

`attribute-record-p` is new, in `src/model/attributes.lisp`, because no
existing check fits a record. `attribute-value-p` checks the wire form, where
an array is a vector, so it refuses a record's list value.
`within-record-bounds-p` checks only the size. The new predicate takes a
record as the window holds it: an alist whose keys pass `attribute-key-p`
and are distinct, whose values are a string or a list of strings within the
same length bounds, and which passes `within-record-bounds-p`.
`attribute-value-p` is restated over the shared string and list checks, so
the grammar keeps one home.

One problem makes the whole file a problem. The decoder does not repair. A
focus entry that names a context or window the state does not hold is not a
problem; it is dropped at restore, like one whose window has closed.

**Building trees** happens at restore, through two functions the caller
supplies:

- `resolve-window`: identifier → window, or nil. A leaf whose identifier
  resolves to nil is dropped, and so is every `:gone` leaf.
- `resolve-rule`: package name and symbol name → symbol, or nil. A container
  whose rule resolves to nil takes the default rule and adds a note.

`tree-from-saved` returns a tree with its saved container ids, its notes,
and whether it dropped a leaf or gave a container the default rule. The
caller stores it through the cell, whose `stamp-ids` leaves existing ids
alone. **It normalises the tree only when something was dropped or fell
back.** A tree that comes back whole is stored exactly as saved: a live tree
need not be in normal form (not every edit normalises, for example
`remove-window` and the moves in `src/model/direction.lisp`), so normalising
it would collapse a one-child transparent container that the user had, with
its id, rule and params. A tree that lost a leaf or a rule is normalised
once, as `remove-windows` normalises when windows close in a live session,
so the restore treats a window that closed while no orrery ran as the live
WM would have. Membership and order always survive.

### Format version

The header carries `:format`. A file whose format is not
`+restart-state-format+` is discarded with a report, and orrery starts fresh.
No migration exists. When a format change comes that is worth carrying state
across, it is written as a pure function from format N to N+1 over the read
data. Every change to the shapes above bumps the number.

### Invariants

- A snapshot is never modified after it is built, and holds no mutable struct
  except window objects used as `eq` keys.
- For a snapshot in which every window a cell holds is open and has an
  identifier, every param is
  plain data and every rule has a package: `decode` of `encode`, rebuilt with
  a one-to-one window mapping, gives equal contexts, trees (ids, rules,
  params, weights, marks, order), floating lists, window facts and focus.
- The encoder's filter and the decoder's checks are the same predicates.
- Every file the saver writes, `decode` accepts, whatever the snapshot was.
- The codec shares no code with `src/model/control.lisp`. The socket's JSON is
  a public, lossy view; this is a private, exact one.

### Tests this section owes

Pure, in `t/restart-state.lisp`, over literals built by a `saved-state`
fixture builder and a snapshot builder (`t/fixtures/`):

- *a snapshot round-trips*: nested containers, every built-in rule, ratio
  and float params, ratio weights, marks on tiles and floats, named contexts
  and two unnamed ones, a per-context policy, `visited-p` both ways.
- *window facts round-trip*: box, attributes with a list value, both request
  flags, true and false.
- *a window without facts is left out of the facts, floats and focus, and
  its leaf in a tree is written as `:gone`*: once for a window without an
  identifier, once for a closed window not yet reaped.
- *a param entry outside the domain is left out and noted, and the text
  decodes*: one case each for a function value, an infinite float, a
  non-keyword symbol value, and a non-keyword key with a ratio value (a user
  rule's private key). *A rule with no package is written as nil and noted*.
- *attribute records*: `attribute-record-p` accepts a list value and refuses
  a bad key, a duplicate key, an empty list, an over-long string and a record
  over the bounds; `attribute-value-p` still accepts and refuses what it does
  today.
- *an unknown rule falls back to the default rule and is noted*; membership
  and order are kept.
- *a leaf with an unknown identifier is dropped*; the rest of the tree stands.
- *each malformed shape is a problem*: one case per check listed above, plus
  a truncated file.
- *the reader refuses `#` forms*: `#S(...)`, `#1=`, `#.` each give a problem
  and run nothing.
- *a leaf without facts is written as `:gone`*: a two-child `share-h`
  container with a param, one child a window without facts, is written
  whole with `:gone` in that child's place; decoded and rebuilt, it is the
  tree `tree-remove-windows` would leave (the container collapsed, the
  other leaf kept), and the rebuild reports that it dropped a leaf.
- *encoding reads no rule traits*: changing a rule's transparency after the
  snapshot is taken does not change the text it encodes to.
- *a tree one level deeper than the bound is a problem*; one at the bound
  decodes.
- *the ids of a saved state* include every context, container and window id.

<!-- doctrine:section sec-publish -->
## The publish point

Every change to WM state happens inside a manage sequence (ADR-002). So one
step at the end of the sequence sees every change, whichever code made it.
That step is `publish-state`. Persistence is its first subscriber; the state
feed (IMP-008) will be the second. Decisions: DEC-196, DEC-202, DEC-204.

### Current and target

Today nothing in `src/` tells other code that state changed, and no list of
subscribers exists. After this slice:

```lisp
(defun manage (wm)
  (let ((phase (wm-stopping wm)))
    (unwind-protect                   ; new
         (progn
           (clear-ended-drags wm)
           (settle-restore wm)        ; new, § Restore
           (drain (wm-mailbox wm)     ; new, below
                  :on-stranded (unless (eq phase :stopped)
                                 (lambda ()
                                   (call-guarded "the drain's request"
                                     (lambda () (send-manage-dirty wm))))))
           (case phase
             (:leaving ...)           ; unchanged
             (:stopped)               ; unchanged
             (t ... the ordinary steps ...)))  ; adoption only when not held, § Restore
      (publish-state wm))))           ; new: every sequence, however it ends
```

**Why at the exit of every sequence.** A control command is acknowledged
when its mailbox item returns (`call-in-wm`, `src/session/session.lisp:205`).
The steps after the mailbox may then not reach an ordinary end:

- In the `:leaving` sequence, a command that arrived after the `:requested`
  sequence still runs, and no ordinary step follows.
- A step after the mailbox can fail. river's handler skips the failed event
  and the session goes on (`src/session/skipping.lisp`), and a fault that
  recurs (a keymap that `reconcile-bindings` refuses, say) fails every
  sequence the same way.

If the publish sat after the ordinary steps, either case would acknowledge an
edit that no subscriber sees, and under a recurring fault the file would fall
behind without limit. In the cleanup of `unwind-protect` it runs after every
sequence's mailbox, in every stop phase, and whether or not a later step
failed. So every acknowledged edit reaches the subscribers in the sequence
that ran it (DEC-204). A command that arrives after the last sequence never
runs and is never acknowledged. `render` still never publishes.

**What such a snapshot holds.** A sequence that failed, or a `:leaving` one,
publishes state that later steps did not tidy: a closed window not yet
reaped, a context that `tidy-contexts` would drop, or what a failed step left
part done. That is the WM's live state, and the restore already copes with
each case: unknown identifiers are dropped, the next process tidies, and a
state the decoder refuses is never written (the saver's check, § The file and
the saver).

The publish now follows `send-exit-session` in the last sequence. It sends
nothing to river, so `request-exit`'s rule that nothing orrery sends follows
the exit request still holds.

**A mailbox item that unwinds loses only itself.** Today `take-all` empties
the mailbox before any item runs, and `run-contained` catches only `error`
(`src/model/mailbox.lisp:15-27`). A binding's work is posted directly,
without `call-in-wm`'s guard (`src/river/river.lisp:38-42`). A binding that
exhausts the control stack therefore unwinds the sequence through river's
`skip-event`, and every item after it in the same drain is lost. `drain`
replaces the pair:

- It runs the items that were in the mailbox when it started, oldest first,
  one at a time. Each is contained as `run-contained` contains it, through
  one shared helper.
- An item leaves the mailbox when it starts. If it unwinds, it is gone, and
  the items after it stay in the mailbox, ahead of anything posted since.

Items posted while the drain runs wait for a later sequence, as they do
today. Every post is followed by a sequence: `call-in-wm` and `main`'s
release ask for one, and river follows each event whose handler posts with
a `manage_start` (for a key binding, `river-xkb-bindings-v1.xml:153`). That
is read from the protocol text; the headless binding tests already rely on
it. A drain that leaves abnormally can leave items queued with no
sequence to come. So `drain` takes an `on-stranded` function and calls it
once, as it unwinds, when control leaves an item's run abnormally and the
mailbox is not empty. An item's run is the item and its containment, so
this covers an item that unwinds, and also an item's contained error whose
report escapes: the report uses `warn`, and an outer warning handler can
signal past it. A fault in the drain's own bookkeeping, outside any item,
requests nothing. `drain` stays in the model layer and
knows nothing of river.

`manage` passes a function that calls `send-manage-dirty` inside
`call-guarded`. It runs while a condition unwinds the sequence, as the
publish does, and it is one constant-depth send. `send-manage-dirty` sends
`manage_dirty` directly, as every manage step sends, and `leave-for-stop`
uses it too. It is not the session layer's `request-manage`, which other
threads call through the gate. `manage` passes NIL when the sequence
started `:stopped`: such a sequence follows the one that sent river's stop.
river then starts another sequence once this one ends (protocol,
`manage_dirty`), as `leave-for-stop` already relies on. `main`'s release
relies on it (§ Restore).

The request is bounded by progress. It follows only an item's run, and
that item has already left the mailbox, so a run of
requests is no longer than the queue it drains. That rests on one premise:
no mailbox item posts to the mailbox. None does today: every `post` is in
an event handler or on another thread (`src/river/river.lisp`,
`src/session/session.lisp`). A fault that recurs in every sequence before
the drain (in `clear-ended-drags`, say) requests nothing, so it does not
spin the WM; the queued items wait for river's next sequence, as they do
today. The same holds for the follow-up the drain requested: if it faults
before its drain, or another item ahead of them unwinds, the items it was
meant to run keep their place and wait for a later drain to reach them. The
request buys one sequence, not a run of the items. The drain runs before the branches that send `exit_session` and
river's stop, so nothing orrery sends follows either of them.

**Not covered: a stop stranded by an unwind.** If a `:requested` or
`:leaving` sequence unwinds before it sends its wakeup or river's stop, the
stop waits for river's next sequence, as it does today. The drain's request
covers queued items only: when items remain queued, the sequence it brings
also carries the stop on, but nothing promises that. Recovering the stop needs its own shape (ISS-021).

### What it does

```lisp
(defun publish-state (wm)
  "Hand subscribers the old and new snapshot when the state changed."
  (call-guarded
   "publishing state"
   (lambda ()
     (unless (restore-unsettled-p wm)
       (let ((old (wm-published-state wm))
             (new (state-snapshot wm)))
         (unless (and old (snapshot-equal old new))
           (setf (wm-published-state wm) new)
           (dolist (subscriber (wm-state-subscribers wm))
             (call-guarded "a state subscriber"
                           (lambda () (funcall subscriber old new))))))))))

(defun call-guarded (what function)
  "Call FUNCTION. A serious condition it signals is reported by
REPORT-GUARDED; nothing escapes."
  ...)

(defun report-guarded (what condition)
  "Write one line on *ERROR-OUTPUT* by FORMAT: WHAT and CONDITION's type
name, never its text. The write is itself guarded: nothing escapes."
  ...)
```

**`publish-state` signals nothing, whatever fails inside it.** It runs in a
cleanup, often while another condition is unwinding the sequence, and a
signal from it would replace that condition. So the whole publish, the
snapshot, the comparison and each subscriber, runs inside `call-guarded`.
`run-contained` would not do: it catches `error` only, and it reports with
`warn`.

**The report does not use `warn`.** `warn` runs the warning handlers bound
outside `manage`, and a handler runs with the handler bindings of the place
it was bound, not those of the guard. An outer handler that signals would
escape every guard, replace the step's condition, and stop the subscribers
that follow. So `report-guarded` writes its one line to `*error-output*` with
`format`, as `skipping-debugger-hook` does (`src/session/skipping.lisp:48`),
inside `handler-case` for `serious-condition`. No handler runs during the
report. A failure before the slot is written publishes nothing in that
sequence; a failing subscriber stops neither the others nor the sequence.

**Its control-stack use is bounded by a constant.** A step that exhausts the
control stack is unwound to `manage`'s frame before the cleanup runs, and
SBCL's guard page is not re-armed until then: a second deep recursion in the
cleanup would be fatal. So nothing in the cleanup recurses over data:

- `publish-state` makes one pass over the contexts, windows and history and
  compares trees with `eq`;
- the membership lookup for a window still marked new (below) walks the
  tree with an explicit list of containers to visit, not by recursion;
- the report prints no condition. It writes WHAT and the condition's type
  name, a symbol. A condition's text comes from its `:report` function,
  which is arbitrary code that print limits do not bind, so it could recurse
  without bound. A developer who needs the text runs with
  `*skip-wm-errors*` off and reads it in the debugger;
- subscribers must return at once (§ Subscribing). A subscriber that
  recurses deeply breaks that contract.

- **`restore-unsettled-p`** is true while the WM holds a pending restore or
  `main`'s hold is on (§ Restore). Nothing is published then: the state before
  a restore is not real state, and publishing it would let the saver replace
  the file the restore is about to read from memory (DEC-202).
- **`state-snapshot`** (in `src/wm/`) builds a `snapshot`:
  - one `live-context` per context, in `wm-contexts` order, with the cell's
    tree and floating list by reference;
  - one `window-facts` entry per window in `wm-windows` that is not closed,
    has an identifier, and is adopted or already in a cell, found in one
    pass over that list. "Or already in a cell" covers an adoption that
    placed the window and then failed before it cleared the new mark
    (`adopt-new-windows` resumes such an adoption without placing again).
    Left out, its leaves would be dropped and the restart would adopt it
    anew into whatever context is current. Only a window still marked new
    pays for the membership lookup, `cell-holds-window-p`, an iterative walk
    of each cell's tree and floating list (`window-contexts` reaches the
    recursive `tree-windows`, which the cleanup must not call);
  - the primary seat's stored history, each occurrence's cell replaced by its
    context's id. With no live seat the focus is empty. An occurrence whose
    cell belongs to no context (one a failed step left behind) is dropped,
    so the build is total over any state a step can leave.
- **`snapshot-equal`** (in `src/model/`) compares two snapshots: trees
  and floating lists with `eq`; context scalars, window facts and the focus
  list by value.
- **Subscribers** are called in the order they were added, each inside
  `call-guarded`.

Cost per sequence: one pass over the contexts, the windows and the focus
history, and no recursive walk; a window still marked new costs one
iterative membership walk. A typical session has tens of each. A sequence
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
- **A subscriber must not exit nonlocally**: no `throw`, `go` or
  `return-from` out of it, and no restart invoked. `call-guarded` contains
  conditions, not transfers of control. A subscriber that exits this way
  skips the later subscribers and the rest of the publish. The published
  slot already holds the new snapshot, so a skipped subscriber's next `old`
  is one it never received. If it happens while a step's error is unwinding
  the sequence, the throw replaces that error, and the error's report is
  lost. WM state stays consistent. This is a documented limit, not guarded
  (QUE-010).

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

- Exactly one call of `publish-state` per manage sequence, after every step
  the sequence ran, in every stop phase, whether or not a step failed.
- A sequence that ran an acknowledged edit publishes the state it ends
  with, unless a restore is unsettled or the snapshot could not be built
  (reported).
- No publish while a restore is unsettled.
- A mailbox item is lost only when it unwinds itself. The items after it
  keep their order and run when a later drain reaches them. In a sequence
  that started `:stopped`, river's stop has been sent, nothing is
  requested, and they never run.
- Apart from `leave-for-stop`'s wakeup in a stop, a sequence requests
  another only from the drain, when an item's run left abnormally and items
  remain queued, and never when it started `:stopped`. Each such request
  follows an item that left the mailbox, and no item posts to the mailbox,
  so a recurring fault cannot spin the WM.
- `publish-state` never signals, runs no warning handler, and its
  control-stack use is bounded by a constant.
- `wm-published-state` is the last snapshot handed out, or NIL before the
  first. Only `publish-state` writes it.
- A subscriber's signalled failure never reaches `manage`. A nonlocal exit
  is outside this guarantee (§ Subscribing).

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
  sequence completes. *Subscribers run in the order they were added.*
- *nothing is published while a restore is unsettled*; the first publish
  after it carries the restored state.
- *an edit in the stop's last sequence is published*: request a stop and run
  the `:requested` sequence; post a rename; run the `:leaving` sequence. The
  subscriber sees the new name. A `:leaving` or `:stopped` sequence that ran
  no edit publishes nothing.
- *an edit in a failing sequence is published*: make every sequence fail
  after the mailbox, as `inject-keymap-failure` (`t/headless.lisp:897`) does
  under river; post a rename; run a sequence and let it signal.
  The subscriber sees the new name, and the condition that reaches the
  caller is the step's, not one from the publish.
- *a snapshot that fails to build is contained*: with the build made to
  signal, the sequence ends as it would have, one line naming the
  condition's type is written, and nothing is published.
- *the step's condition survives a failing publish*: a step fails after the
  mailbox, and inside the publish a subscriber signals a non-`error`
  serious condition while a warning handler that signals is in force. The
  condition that leaves `manage` is the step's.
- *a publish after stack exhaustion*: a step exhausts the control stack
  after a rename in the mailbox; the subscriber sees the rename, the
  condition that leaves `manage` is the stack exhaustion, and a second
  sequence that does the same also returns (the image survives both). The
  test catches and fails on any escaping `serious-condition` itself.
- *a window placed by an adoption that then failed is saved*, for each
  point of failure after the tree write: the greeting, and
  `window-arrived` inside `place-in-context` (`src/wm/context.lisp:254`).
  The window is in context A and still marked new; switch to B; the
  published snapshot has the window's facts and its leaf in A. A placement
  that fails before the tree write leaves the window in no cell, and it is
  correctly left out.
- *the cleanup survives a deep report*: a step exhausts the control stack,
  then a subscriber signals a condition whose `:report` function recurses
  without bound, and another with a 400,000-level list among its arguments.
  The image survives, each report names the condition's type, and the
  step's condition leaves `manage`.
- *an outer warning handler cannot break the publish*: with a `warning`
  handler that signals bound outside `manage`, a step fails, the first
  subscriber signals, and the second subscriber still runs; the condition
  that leaves `manage` is the step's.
- *an item after one that unwinds still runs*: post three items; the second
  exhausts the control stack, and the test lets it unwind `manage` as
  `skip-event` would. The first ran; the third runs in the next sequence,
  before an item posted after the unwind; the second does not run again;
  the drain sent `manage_dirty` once.
- *no request after the stop is sent*: the same unwind in a sequence that
  started `:stopped` leaves the items queued and sends nothing.
- *an unwind that leaves nothing queued requests nothing*: a sequence whose
  only item unwinds sends no `manage_dirty`.
- *a fault before the drain requests nothing*: with an item queued, a step
  before the drain unwinds in each of several sequences; none sends
  `manage_dirty`, and the item is still queued.
- *no retry after a drain that returned*: a sequence that sends
  `exit_session` while an item is posted from another thread sends nothing
  after it; a sequence whose drain returned normally sends no
  `manage_dirty` unless it runs `leave-for-stop`.
- *a report that escapes still requests*: with an outer `warning` handler
  that signals, an item signals an `error` and two items stay queued; the
  drain sends `manage_dirty` once.
- *an occurrence in a cell of no context is dropped from the focus*.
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
;; => (device inode seconds nanoseconds) of the socket DIR/DISPLAY names,
;; following links, from one statx(2) call; NIL when the call fails or what
;; it finds is not a socket
```

- The header's `:session` holds these four integers. At start, `main`
  compares them with the socket's current values using `equal`.
- **The identity is the socket's, as `connect` reaches it.** libwayland
  connects to `DIR/DISPLAY` by path (`src/session/session.lisp:59`), and
  `connect` follows symbolic links. So the identity follows them too, and
  requires the file it ends at to be a socket (`stx_mode`). Read without
  following, a stable link `DIR/DISPLAY` to river's socket keeps its own
  device, inode and ctime while one river replaces another behind it, and a
  file from the first river would be restored under the second.
- **An inherited connection has no identity.** When `WAYLAND_SOCKET` is present,
  libwayland ignores the display name and uses the descriptor it names, which
  may lead to another compositor than `DIR/DISPLAY` does. orrery cannot tell
  which, so `restart-store` gives no store whenever `WAYLAND_SOCKET` is
  present in the environment, whatever its value. Present and empty is not
  the same as unset: libwayland then fails to connect at all, so a store
  would read and prepare a file for a connection that never happens. river starts its init command with `WAYLAND_DISPLAY` only
  (`river/main.zig:172`), so the session as shipped is not affected.
- With no identity there is no usable store: `restart-store` reports why and
  runs without the feature, as for a missing path (§ Degraded starts).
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

1. Encode the header and the snapshot to a string (the codec). **Check it:**
   the text must be within the size bound, and must read back, through the
   same restricted reader, `read-restart-header` and `decode-restart-state`,
   to a saved state, inside `handler-case` for `serious-condition`. A text
   that fails is not written. It is reported like a failing write (once, and
   once on recovery, with the decoder's problem), and the last good file
   stays. This is what makes "every file the saver writes decodes" hold for
   any snapshot, including one a failed sequence published (§ The publish
   point).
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

**Failures.** Any `serious-condition` in a write is caught in the loop. It
is reported on
`*error-output*` once when writes start failing and once when they succeed
again, through one function, `report-restart-state`, shared with the reader.
The saver keeps running; the WM thread never learns of it. The codec's notes
(a param it could not write) are reported when the set of notes changes.

### Who starts and stops it

Only `main` (DEC-203). The order, shown in full in § Restore:

1. `start-restored`, which `main` calls, starts the saver and then the WM,
   which is made with `saver-subscriber` among its subscribers. If the WM
   fails to start, `start-restored` stops the saver before it signals.
2. When the WM thread has ended, `main` calls `stop-saver`. Every sequence
   publishes as it ends (§ The publish point), so the last one, the
   `:leaving` or `:stopped` sequence included, has already put the final
   snapshot, and the saver's final write writes it.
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
- Every file the saver writes decodes, within both bounds.
- A write replaces `PATH` by rename. It never opens `PATH` for writing.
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

Session identity, in a temporary directory with real Unix listeners:

- *a listener replaced behind a stable link changes the identity*: bind a
  listener at a target, link `DISPLAY` to it, take the identity; close and
  unlink the listener, bind a new one at the target; the identity differs.
  The same steps read without following the link give equal identities,
  which is the incorrect candidate this test rejects.
- *a path that is not a socket has no identity*: a regular file, a
  directory, a dangling link.

The saver, in a temporary directory with a short delay
(`t/saver.lisp`, fixture `with-saver` taking a per-test path):

- *a put is written after the delay*, and the file decodes to the same state.
- *a burst is one write of the last state*.
- *stop writes at once what is left*; *stop with an empty slot writes
  nothing*.
- *the codec's notes are reported when their set changes*: two writes with
  the same left-out param report once; a write without it reports nothing
  new.
- *the file and the temporary file have mode 0600*.
- *a failing write is reported once, and once on recovery*: the directory is
  removed, then restored.
- *set aside*: with the mark set, the next write leaves the old bytes at
  `.bad` and the new state at the path; *a set-aside that fails is reported
  and the state is still written*.
- *a failed write is retried*: after one failure and no further put, the
  file appears once the directory is back.
- *stop writes an unwritten snapshot* left by a failed write.
- *a write replaces the file*: after a write, `PATH` has a new inode, and a
  descriptor opened on the old file before the write still reads the old
  bytes whole. A writer that truncates and rewrites `PATH` in place fails
  both checks.
- *a snapshot whose text does not decode is not written*: given a snapshot
  that encodes to a text the decoder refuses (a tree one level past the
  depth bound), the old file stays, the failure is reported once, and a
  later good snapshot is written and reported as recovery.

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
       (set-aside (and saver (lambda () (saver-set-aside saver))))
       (saved (and path (read-restart-state path session set-aside)))
       (wm (start :display display
                  :restore saved
                  :hold t
                  :subscribers (and saver (list (saver-subscriber saver)))
                  :on-restore-failed set-aside)))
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
  NIL. On an unreadable or malformed file it calls its set-aside function,
  which marks the saver to set the file aside: `start-restored` passes one
  that calls `saver-set-aside`, so session code reads no saver. § Degraded
  starts lists every outcome.
- **`start`** gains four keyword arguments and passes them to the WM. It
  seeds the minter through `restored-minter`, which makes a minter that has
  already issued every id in `saved-state-ids` of the saved state, before
  anything is minted (DEC-085), so no id made in this process can collide
  with a saved one. `start` itself reads no file.
- **`release-restore-hold`** posts one item to the WM's mailbox and requests
  a manage sequence. It does not go through `call-in-wm`, whose caller may
  abandon the call after a timeout; the release must never be dropped. If the
  WM has already stopped, it does nothing. It is posted once: if an earlier
  item in the same drain unwinds, the release keeps its place in the
  mailbox, and the drain requests one more sequence. The release runs when
  a later drain reaches it; another fault ahead of it can delay that
  (§ The publish point).

### The hold

The WM has two new slots:

| slot | value | written by |
|---|---|---|
| `pending-restore` | a saved state, `:applying`, or NIL | construction; `settle-restore` sets `:applying` while it applies, then clears it once the outcome is committed |
| `held-p` | true from construction until released | construction; `release-restore` clears it |

`restore-unsettled-p` is true when `held-p` is true or `pending-restore` is not NIL, `:applying` included.

```mermaid
stateDiagram-v2
  [*] --> HeldPending: main, file read
  [*] --> Held: main, no usable file
  [*] --> Pending: bare start, given a state
  [*] --> Settled: bare start
  HeldPending --> [*]: stop first; a release does nothing
  Held --> [*]: stop first
  Pending --> [*]: stop first
  HeldPending --> Settled: release, restore installed or build failed
  Held --> Settled: release
  Pending --> Settled: first manage, restore installed or build failed
  HeldPending --> Stuck: release, the restore was interrupted
  Pending --> Stuck: first manage, the restore was interrupted
  Settled --> [*]
  Stuck --> [*]: unsettled until the process ends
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

**Changes to WM state made while held are replaced by the restore.** That
covers init forms and control-socket commands alike: the socket starts
before the init file loads, and a command that runs while held is
acknowledged, then discarded when a saved state applies, without a report.
A context the init file makes or names is discarded the same way. The
window runs until the release has run and the saved state has applied: the
init file's load time, then until a drain reaches the release. That is
normally the next sequence, but a fault can delay it (§ The publish point).
The README's init-file section says so, with the release as the boundary.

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
    (unwind-protect                            ; § The publish point
         (progn
           (clear-ended-drags wm)
           (settle-restore wm)                 ; new: before the mailbox
           (drain (wm-mailbox wm)              ; § The publish point
                  :on-stranded ...)
           (case phase
             ...
             (t
              ...
              (reap-closed-windows wm)
              (unless (wm-held-p wm)           ; new condition
                (adopt-new-windows wm))
              (tidy-contexts wm)
              ...)))
      (publish-state wm))))

(defun release-restore (wm)                    ; the mailbox item main posts
  (unless (wm-stopping wm)
    (setf (wm-held-p wm) nil)
    (settle-restore wm)))

(defun settle-restore (wm) ...)                ; § Applying a restore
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

A restore has two halves. `build-restore` makes everything as new values.
The only WM state it touches is the minter: the new cells take ids from it,
and a build that fails leaves those ids issued and unused, which is harmless.
`build-restore` returns the built values or signals; it never returns NIL.
`install-restore` writes the built values into the WM.
`settle-restore` runs them in order:

```lisp
(defun settle-restore (wm)
  (let ((saved (wm-pending-restore wm)))
    ;; NIL: nothing to apply. :APPLYING: interrupted earlier; never again.
    (when (and (typep saved 'saved-state)
               (not (wm-held-p wm))
               (not (wm-stopping wm)))
      (setf (wm-pending-restore wm) :applying)
      (handler-case (build-restore wm saved)
        (restart-state-fault (condition)
          ;; on-restore-failed sets the saver's mark: first
          (let ((mark (wm-on-restore-failed wm)))
            (when mark (funcall mark)))
          (setf (wm-pending-restore wm) nil)
          ;; then the report
          (report-guarded "restart state: restoring the saved state" condition))
        (:no-error (built)
          ;; runs after the handler is gone: outside it
          (install-restore wm built)
          (setf (wm-pending-restore wm) nil))))))
```

A `:no-error` clause runs once the build has returned and the handler is no
longer in force, so the install is outside it, and the only way to the
install is a build that returned. `on-restore-failed` must not signal: the
one `main` passes is a slot write (`saver-set-aside`).

`restart-state-fault` (orrery.model) is any `serious-condition` but SBCL's
interrupts, `sb-sys:interactive-interrupt` and `sb-ext:timeout`. An interrupt
says that orrery was stopped, not that the saved state is bad.

**Only the build can fail cleanly.** The handler covers the build alone, so
a build that exhausts the stack counts as a failed restore, as an error
does, and a failed restore has installed nothing. A condition from the
install is not handled here: it leaves `settle-restore` like any other
escape (below). No condition caught by this handler can come from a WM that
the install has partly written. An interrupt is not a failed build: it is not
a `restart-state-fault`, so it leaves `settle-restore` with the slot at
`:applying`, as the next paragraphs say.

**The slot is cleared only once the outcome is committed**, because clearing
it reopens publishing (DEC-202): on success, after the install; on failure,
after `on-restore-failed` has set the saver's mark, which is the handler's
first act. The report comes last, through `report-guarded` (§ The publish
point). A report that fails therefore cannot reopen publishing while the
file is unmarked, and the publish in the same sequence's cleanup sees either
a pending restore or a committed outcome.

**No second attempt.** Before the build, `settle-restore` replaces the
slot's saved state with the marker `:applying`, which still counts as
unsettled and which `settle-restore` never applies. It is set before the
build so that anything else that interrupts either half is covered: a
nonlocal exit or an interrupt during the build, or any way out of the
install but returning. The slot then keeps `:applying` for the rest of the
process. The session goes on: later sequences adopt new windows, quietly
only if the install had reached step 10, and nothing about focus is promised
for such a process. Nothing is then
published and the file is left as it was, so the next start restores from
it. The saver's mark is not set: the file is good, and the failure is
orrery's. A retry would be unsafe: once the install has cleared the matched
windows' new marks, a second build would match nothing.

```mermaid
flowchart TB
  A["index river's windows by identifier"] --> B["match saved window facts"]
  B --> C["per saved context: build tree and floating list; drop unmatched; normalise if anything was dropped or fell back; make cell and context"]
  C --> D["map saved focus to occurrences; drop what no cell holds"]
  D --> E{"built without signalling?"}
  E -- no --> F["call on-restore-failed; clear the slot; report; leave the WM as constructed, minter advanced"]
  E -- yes --> G["install: window facts, contexts, primary seat's history"]
  G --> H["greet matched windows"]
  H --> I["mark the sequence's adoption quiet; clear the slot"]
  C -. "a nonlocal exit or interrupt in the build" .-> X
  G -. "anything leaves the install unreturned" .-> X["slot keeps :applying: nothing published, file kept, no retry"]
```

**Build, `build-restore` (no install writes):**

1. **Index.** Every window in `wm-windows` that is new, not closed and has an
   identifier, by identifier.
2. **Match.** Saved window facts whose identifier is in the index are *matched*.
   Facts with no window is a window that closed while no orrery ran.
3. **Contexts.** For each saved context, in saved order (most recently used
   first):
   - `tree-from-saved` with `resolve-window` reading the index and
     `resolve-rule` as below; then, only when it dropped a leaf or a rule
     fell back, `normalise`. That removes containers left empty and
     collapses one-child transparent ones, anywhere in the tree, as
     `tree-remove-windows` does when reaping; the containers it keeps keep
     their ids (§ The restart state, Building trees);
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

**Install, `install-restore` (outside the handler):**

5. Each matched window takes back its saved orrery id, floating box,
   attributes and the two client zoom requests. The id slot gains this one
   writer, `restore-window-id`; nothing else may call it, and it runs only on
   windows that are not yet adopted, so no one has seen the id minted at
   announcement.
6. `wm-contexts` becomes the built list. The contexts made at construction
   are dropped; they hold no window, since nothing has been adopted.
7. The primary seat's stored history becomes the mapped focus. With no live
   seat there is no history to write, and the mapped focus is discarded, as
   a snapshot then holds an empty focus (§ The publish point). Every live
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
    `install-restore` only asks that this one adoption be quiet: it sets
    `wm-quiet-adoption-p`, which `adopt-new-windows` reads and clears. A
    quiet adoption places a window by the context's policy, using the seat's
    focus as the anchor, and then remembers it last in the seat's history
    where an ordinary adoption would focus it. The restored focus stands.
    REQ-039 asks both that focus is as before and that such a window joins
    as a new window; this satisfies both. When the current cell has no
    history at all, the first such window becomes the focus, as the first
    remembered window does today. If a step before adoption fails, the flag
    stays set until the next adoption, which then still places windows
    from the gap and should be quiet; a window that opened in between is
    placed quietly too, and does not take the focus.

Every report from the restore (an unresolved rule, a greeting that failed,
a failed restore) goes through `report-guarded`, never `warn`. A
`warn` here would run outer warning handlers. One that signals would carry
an unresolved rule into the build's failure path and set aside a good file,
or carry a contained greeting failure out of the install and leave the
restore unsettled for the rest of the process.

The ordinary steps then run. `tidy-contexts` drops an unnamed context that
lost every window. `arrange` shows the zoom that the restored marks and
requests resolve to and informs each client; `informed-zoom` started empty,
so every client is told. `send-focus` sends the restored focus.
`publish-state` publishes the restored state, and the saver writes it.

### What a failed restore leaves

If the build signals a `restart-state-fault`, nothing was installed: the WM has the contexts it
was constructed with. `settle-restore` calls `on-restore-failed` (which
marks the saver to set the file aside), clears the slot, reports the
condition, and returns. The same sequence then adopts every window as new,
with focus, as a fresh start does.

The call to `on-restore-failed` happens on the WM thread before the slot is
cleared, so before any publish can happen. The saver therefore sees the mark
before it sees the first snapshot, and keeps the failed file as `.bad`
before it writes (§ The file and the saver, step 4).

### River below protocol v4

A river that binds `river_window_manager_v1` below version 4 sends no
identifiers. The index is empty, so every leaf is dropped: contexts, names,
order and policies are restored; every window joins as new. It is reported
once. Nothing else differs. Saving still works, and writes each leaf as `:gone`.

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
- **A control-socket command run while held is acknowledged and then
  replaced** by the restore, without a report (§ The hold). The window
  runs until the release has run.

### Invariants

- A restore applies at most once per process, on the WM thread, in a manage
  sequence, before any window is adopted.
- After a `settle-restore` that was neither held nor stopped, `pending-restore`
  is NIL; if the restore was interrupted (anything but a return from the
  install or a handled condition from the build), it is `:applying` until
  the process ends.
- Publishing reopens after a restore only once the restore has installed or
  the saver's mark is set.
- A saved tree whose every leaf matched and every rule resolved is installed
  exactly as saved, unnormalised.
- A failed restore installs nothing: only the build is handled, and it
  writes nothing but ids taken from the minter. A partial install is never published, since it leaves the
  slot `:applying`, and never marks the file.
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
  take the focus*; *when the current cell has no history, the first such
  window takes the focus*.
- *a focus entry naming a context or window the state does not hold is
  dropped*, and the rest of the history is restored.
- *a saved orphan stays an orphan* and keeps its id.
- *focus is as before*: the focused window, and the active child of a tabbed
  container, in the current and in a hidden context.
- *a restore into an empty current context requests `clear_focus`* for the
  seat. That river then takes the keyboard from the hidden window is checked
  in the integration test.
- *an unknown or unbound rule falls back to the default rule*, reported, with
  membership and order kept. The test binds `*rules*` (STD-001).
- *a rule defined after the WM starts and before the release resolves*: the
  reason for the hold.
- *below v4*: no window has an identifier; named contexts return, windows
  join as new.
- *a failing restore leaves the constructed contexts*, calls
  `on-restore-failed` once, and the sequence adopts normally.
- *a failing report does not open publishing early*: the build fails and a
  warning handler that signals is in force. `on-restore-failed` has been
  called before any subscriber sees a snapshot.
- *a greeting that fails under a signalling warning handler is not a failed
  restore*: the arrangement stays installed, `on-restore-failed` is not
  called, and no `.bad` mark is set.
- *a build that does not return is not retried and not published*: a throw
  out of `build-restore` leaves the slot `:applying`; `on-restore-failed` is
  not called, no `.bad` mark is set, and later sequences publish nothing.
- *an install that does not return is not retried and not published*: for
  each of a nonlocal exit and an `error` signalled after the first install
  write, the slot holds `:applying`, `on-restore-failed` is not called,
  later sequences publish nothing, and nothing is built again.
- *with no live seat, a restore installs no history*: contexts and windows
  return, the slot is cleared, and the first snapshot's focus is empty.
- *a release behind an item that unwinds still applies*: post an item that
  exhausts the control stack, then the release, and let the item unwind
  `manage`. The next sequence runs the release once: the restore applies and
  adoption follows.
- *a command run while held is replaced by the restore*: a rename through
  `call-in-wm` before the release returns success, and after the release
  the saved name stands.
- *a whole tree comes back exactly*: a one-child `share-h` container with a
  param, its window still present, keeps its id, rule and param. With that
  window closed, the tree is normalised as `remove-windows` would.
- *a close in the stop's last sequence restores as reaping would*: a window
  closes, and the `:leaving` sequence publishes before any reap; every other
  leaf is still present at the restart. The restored tree equals the live
  tree after `reap-closed-windows`.
- *a window whose adoption failed after placement comes back where it was*:
  saved in A while still marked new, restored into A with its id, greeted,
  and not adopted again.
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
| No usable store: a variable unset, a runtime directory that is missing or fails the ownership check, a display that names no socket, or an inherited connection (`WAYLAND_SOCKET` present) | `restart-store` | as today: no restore, no saving | none | once, with the reason |
| No file | `read-restart-state` | fresh | written by the first save | once |
| Unreadable: not a regular file, over the size bound, an I/O error, a reader error, any other `serious-condition` but an interrupt while reading or decoding (nesting deep enough to exhaust the stack), a malformed header or body | `read-restart-state` | fresh | **set aside** as `.bad` | once, with the reason |
| Another format | the header | fresh | replaced by the first save | once, with both numbers |
| Another river session | the header | fresh | replaced by the first save | once |
| The restore's build half signals | `settle-restore` | fresh, with the contexts made at construction | **set aside** as `.bad` | once: the WM reports the condition's type, and the saver's set-aside report names the `.bad` path; the file is the evidence |
| The restore is interrupted: a nonlocal exit or interrupt during the build, or anything that leaves the install unreturned | `settle-restore` | as far as the install got; nothing is published for the rest of the process, and the restore is not tried again | **kept** in place, not set aside: the next start restores from it | by how control left, not by where the restore ran: an `error` inside the release item gets the drain's warning; a condition that reaches the event's debugger hook gets the skipped-event line; a throw gets no line. orrery adds none |
| The read is interrupted | `read-restart-state` | does not: the start ends | **kept** in place, not marked | by whatever handles the interrupt; orrery adds none |
| river below protocol v4 | `build-restore` | partial: contexts, names, order and policies; every window joins as new | saved as usual | once |
| A rule that does not resolve to a function | `tree-from-saved` | restored, that container under the default rule | saved as usual | once per container |
| A write fails | the saver | not affected | the last good file stays | once, and once on recovery |

"Fresh" means what orrery does today: one context, every window adopted into
it. In every case but the first and the two interrupted ones the session
then saves, so the next restart has a file. After an interrupted restore
nothing is saved for the rest of the process, and the next restart reads the
file that was there. If the path itself cannot be written (a directory sits there,
say), the saver reports that as a failing write.

### Order of the checks

```mermaid
flowchart TB
  P{"usable path and identity?"} -- no --> N["report; run without the feature"]
  P -- yes --> F{"file exists?"}
  F -- no --> X["report; fresh"]
  F -- yes --> Z{"regular file, within the size bound?"}
  Z -- no --> B
  Z -- yes --> H{"header reads?"}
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

**No file stops a start.** Everything from the `lstat` to the decoded state
runs inside one `handler-case` for `restart-state-fault` in
`read-restart-state`: every `serious-condition` but an interrupt.
`main` catches only stream and reader errors today, and a file nested deeply
enough exhausts the control stack inside `read`, which signals a
`storage-condition`, neither of those. Escaping, it would end the start
before the file was marked, and the session's restart loop (README) would
read the same file again on every restart. Caught, it is an unreadable file:
reported, set aside, and a fresh start. `call-in-wm` already handles stack
exhaustion this way (`src/session/session.lisp:208`). The size bound, checked
from `lstat` before the open, keeps the read itself to a known cost. An
interrupt still ends the start: it says orrery was stopped, and the file is
kept, not marked.

### Setting a file aside

Two cases keep the file as `.bad`: an unreadable one, and a readable one
whose restore build failed. In both, orrery is at fault or the file is damaged, and its content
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

Code on the WM thread (`settle-restore`, `build-restore`, `install-restore`) is below the
session layer and cannot call it (ADR-003). It reports through
`report-guarded` (§ The publish point) with the same prefix, never
`warn`, so no warning handler runs during a restore (§ Restore). A failed
restore is reported after the saver's mark is set.

Each case in the table is reported once per start, except the interrupted
restore, which orrery does not report: what interrupted it leaves the
sequence, and whatever contains the sequence reports it, if anything does. Nothing is reported on a start that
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
- *a file that exhausts the stack is unreadable*: a valid header, then a
  body nested deeply enough to exhaust the control stack while it stays
  inside the size bound. `read-restart-state` returns, never signals; the
  file is reported, set aside after the first save, and a second read finds
  the new valid file. The test catches any `serious-condition` that escapes
  and fails on it: a `storage-condition` is not an `error`, and the test
  framework would not catch it.
- *a file over the size bound is unreadable* and is not opened.
- *a path that is not a regular file* is reported and does not block the
  start.
- *a display that names no socket*: no store, one line, nothing read or
  written.
- *an inherited connection*: with a valid socket at `DIR/DISPLAY` and a file
  whose header matches it, `WAYLAND_SOCKET` present gives no store, one
  line, and the file is neither read nor replaced. Run once with a
  descriptor number and once with the empty value.
- *a file of another format or session is replaced*, and no `.bad` appears.
- *a runtime directory that fails the ownership check*, and *a display name
  that is a path*: no store, one line with the reason.
- *one `.bad` is kept*: a second set-aside replaces the first, and each
  report names the `.bad` path.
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
| pure, model | `drain`: items run oldest first, one at a time; an item that unwinds loses only itself and the rest stay queued in order; an item posted while the drain runs waits for the next drain; `on-stranded` is called once when an item's run (the item and its containment) leaves abnormally with items still queued, including through the containment's report, and not when none remain; a fault in the drain's own bookkeeping, outside any item's run, calls no `on-stranded` (tested with items queued and the fault before the first item starts: the queue is left as it was) | `t/mailbox.lisp` |
| WM without river | `state-snapshot`, `publish-state`, subscribers, the hold, `settle-restore`, `build-restore`, `install-restore`, adoption after a restore | `t/restore.lisp` |
| session, temporary directory | paths, session identity, `read-restart-state` outcomes, the saver's loop and write, set aside | `t/saver.lisp` |
| integration, headless river | one restart, end to end; focus taken from a hidden window; a second river refuses the first one's file | `t/restart-headless.lisp` |
| integration, a separate orrery process | recent state within a deadline at the production delay; recovery after a kill | `t/session-script.lisp` |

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
   recorded state. This shows that state reaches disk while orrery runs.
   It does not show how soon, or recovery after a kill: those are the
   process test's (below).
5. Stop orrery and the saver.
6. Call `start-restored` again with the same path; release the hold.
7. Check that the same recordings, taken again, are equal.

*a file from another river is refused*: write a file under one headless
river, with the identity `restart-store` reads from that river's real
socket. End that river and start a second. Check that the file is valid for
the first identity, that under the second `start-restored` reports another
session and starts fresh. This is the check on the assumption that a new
river's socket differs.

*a restart into an empty context takes the keyboard from the hidden window*.
This is the case a crash produces when the file lags the session: the saved
current context is empty, and river's keyboard is on a window that the
restore hides.

1. Under one headless river, with a restored orrery as above, make a named
   context with no window current. Wait for the file and copy it aside.
2. Switch to a context holding a recording window (`spawn-recording-window`,
   `t/headless.lisp:996`) and focus it. Type a line and check it reaches the
   window's file: the window has the keyboard.
3. Stop orrery and the saver. Copy the saved file back over the path, so the
   file says the empty context is current.
4. Start again on that path and release the hold. Type a second line.
5. Check that the second line never reaches the recording window's file. A
   restore that does not state the focus (no `sent-focus` reset, § Restore,
   step 7) leaves river's keyboard on the window and fails this check.

*a kill recovers recent state* uses a separate orrery process, since only a
process can die without the saver's final write. It follows
`session-script-exits-when-river-dies` (`t/session-script.lisp`): river's
init command runs `scripts/session`, so the orrery under test is `main` as
shipped, with the production delay.

1. Launch a headless river with a session whose init file writes orrery's
   pid, with `XDG_RUNTIME_DIR` set to the test's directory so the state file
   lands there. Wait for the pid.
2. Make an edit through the control socket (rename the current context).
3. Wait for the state file to decode with the new name. Fail if that takes
   more than 5 s from the edit. REQ-039 asks for "at most a few seconds", and
   § The saver bounds the age at the delay plus two writes. A saver that
   ignores its delay, or one that writes only at stop, misses the deadline.
4. Kill the orrery process with `SIGKILL`. Nothing is written at exit.
5. In the test image, call `start-restored` on the same path and release
   the hold. Check that the current context has the new name.

### Shared support

Under `t/fixtures/`, one helper per idea (STD-003):

- a **`saved-state` builder**: a saved state from a short literal, with
  defaults for what a test does not care about;
- a **snapshot builder** on a fixture WM;
- **`with-state-path`**: a per-test path in a fresh temporary directory;
- **`with-saver`**: a saver on that path with a short delay, stopped on exit;
- **`with-restored-orrery`**: `start-restored` and its stop, for the
  integration test;
- a **session config home** (`t/fixtures/config-homes/`) whose init file
  writes orrery's pid, for the kill test.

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
  run with a saver subscribed, still inside its existing bound. That
  witness measures orrery's share only, from river's key event to orrery's
  `render_finish`. It is a lower bound and does not verify REQ-023 end to
  end, which DEC-107 assigns to IMP-050. Here it shows only that orrery's
  share stays within that bound with a publish and a put in every sequence;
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
| `src/model/restart-state.lisp` (new) | `+restart-state-format+`; the types (`context-facts`, `window-facts`, `snapshot`, `live-context`, `saved-state`, `saved-context`), `encode-restart-state`, `read-restart-header`, `decode-restart-state`, `saved-state-ids`, `restored-minter`, the type `restart-state-fault`, `tree-from-saved`, `floating-from-saved`, `snapshot-equal`, the restricted readtable; the shared domain: `restart-datum-p`, `param-entry-p`, `+restart-state-max-bytes+`, `+restart-state-max-depth+` |
| `src/model/control.lisp` | `clean-line-text` exported, so a session report can clean the text it quotes |
| `src/model/attributes.lisp` | new `attribute-record-p`; `attribute-value-p` restated over the shared string and list checks |
| `src/model/handoff.lisp` (new) | the handoff |
| `src/foreign/statx.lisp` (new) | the `statx(2)` binding, following links: file type, device, inode, change time with nanoseconds |
| `src/model/mailbox.lisp` | `drain`: runs the items present when it starts, one at a time, each leaving the mailbox as it starts, so an item that unwinds loses only itself; calls its `on-stranded` function, if it was given one, when an item's run leaves abnormally with items still queued; it and `run-contained` share one containment helper; `take-all` stays for tests |
| `src/model/tree.lisp` | the type `new-window-policy`, beside `policy-position` |
| `src/wm/wm.lisp` | window slot `identifier`; the id slot gains its one writer, `restore-window-id`; WM slots `pending-restore`, `held-p`, `on-restore-failed`, `quiet-adoption-p`, `published-state`, `state-subscribers`; `manage` calls `settle-restore`, drains the mailbox with `drain`, adopts only when not held, passes `drain` a function that calls `send-manage-dirty` inside `call-guarded`, unless the sequence started `:stopped`, and calls `publish-state` in the cleanup of an `unwind-protect` around the whole sequence; new `send-manage-dirty`, which sends `manage_dirty` directly, as manage steps do (distinct from the session's `request-manage`), and which `leave-for-stop` now uses; `greet-window` taken out of `adopt-new-windows`, which skips closed windows and honours a quiet adoption |
| `src/wm/restore.lisp` (new) | `state-snapshot`, `call-guarded`, `say-guarded`, `report-guarded`, `publish-state`, `add-state-subscriber`, `remove-state-subscriber`, `restore-unsettled-p`, `release-restore`, `settle-restore`, `build-restore`, `install-restore` |
| `src/wm/context.lisp` | `place-in-context` and `window-arrived` gain `:focus`, so a quiet adoption keeps the anchor and remembers the window; the existing `make-context` makes a context with a given id, ordinal and cell |
| `src/wm/cell.lisp` | a cell can be made with a given floating list; `cell-holds-window-p`, an iterative membership test for the publish cleanup, replaces `cell-holds-p` at every caller |
| `src/wm/seat.lisp` | `replace-stored-history`, which the install uses to write the primary seat's history; `sent-focus` may hold `:restored`, which equals no window, so `send-focus` states the focus |
| `src/river/river.lisp` | the `identifier` event handler |
| `src/session/runtime-files.lisp` (new) | `given-string`, `runtime-directory-file`, `runtime-file-path`: the one place that joins the runtime directory and a name, and says an empty string is unset. Its own file, loaded before `control.lisp`, because a home in `restart-state.lisp` would make a serial-load cycle with `control.lisp` |
| `src/session/restart-state.lisp` (new) | `default-state-path`, `session-identity`, `restart-store`, `read-restart-state`, `write-restart-state`, `report-restart-state` |
| `src/session/saver.lisp` (new) | `start-saver`, `saver-subscriber`, `saver-set-aside`, `stop-saver`, the loop |
| `src/session/control.lisp` | `default-socket-path` uses `runtime-file-path`; `path-directory-problem`, shared with `restart-store` |
| `src/session/session.lisp` | `start` gains `:restore`, `:hold`, `:subscribers`, `:on-restore-failed` and seeds the minter through `restored-minter`; new `release-restore-hold` |
| `src/session/main.lisp` | `start-restored`; `main` calls it, releases the hold after the init file, and stops the saver |
| `src/packages.lisp`, `orrery.asd` | the new files and names |
| `README.md` | the restart paragraph no longer says the layout is lost; the init-file section says its WM-state changes are replaced by a restore and that it must return; the state file's path, the `.bad` file, and how to start fresh |
| `t/` | per § Verification; `t/mailbox.lisp` gains the `drain` tests; new files `t/restart-state.lisp`, `t/handoff.lisp`, `t/restore.lisp`, `t/saver.lisp`, `t/restart-headless.lisp` |
| `t/session-script.lisp`, `t/fixtures/config-homes/` | the kill test, and a session config home whose init file writes orrery's pid |
| `t/context-headless.lisp` | the timing witness starts orrery through `start-restored`, so a saver is subscribed while it measures |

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
| REQ-039 | § The restart state (criteria 1 to 3), § Restore (criterion 4), § Degraded starts (5), § The file and the saver (6, 7); criterion 6 is shown by the kill test (§ Verification) |
| REQ-023: key paths under 50 ms | a publish is one pass over contexts, windows and history (plus one iterative membership walk per window still marked new), and one slot write; encoding and I/O are on the saver thread. The evidence is orrery's share only (§ Verification); the end-to-end check stays with IMP-050 (DEC-107) |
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
| DEC-194 | a fallback rule keeps shape and membership | membership and order; normalisation may collapse the container. A tree that comes back whole is not normalised |
| DEC-195 | unmatched leaves pruned with the existing removal | dropped while the tree is built: an unmatched leaf has no window to remove |
| DEC-196 | leaves read off-thread through `window-id` | no window slot is read off the WM thread; facts are copied into the snapshot |
| DEC-197 | writes a temporary file, renames it | the temporary file is made by `mkstemp`; a failed write is retried; a text is written only if it decodes |
| DEC-199 | every bad case becomes a fresh start | a file over the size bound, and any `restart-state-fault` while reading, are unreadable files |
| DEC-197, DEC-203 | a SIGTERM is covered by the final write | the saver writes the newest snapshot it has when `main` unwinds; later publishes are lost |
| DEC-198 | the socket file's identity | read by one `statx` call that follows links; only a socket has an identity, an inherited connection (`WAYLAND_SOCKET` present, any value) has none, and without one there is no store |
| DEC-202 | with no file, publishing starts at the first manage | `main` always holds, so publishing starts at the release |
| DEC-200 | the restore applies on release | not once a stop has been requested; the file is then left as it was |
| DEC-202 | a kept file is renamed to `.bad` | it is hard-linked to `.bad`, so the path is never absent |
| DEC-202 | the restore outcome reaches the session layer | through `on-restore-failed`, which sets the saver's mark before the pending slot is cleared, so before any publish |

### Records to change at reconcile

| record | change |
|---|---|
| ADR-002, REQ-027, SPEC-001 § Concerns | ADR-002 says the mailbox is the only shared state. Name the shared objects as they are: mailbox, gate, reply coordination, the handoff (immutable values only, DEC-197) and the saver's set-aside mark |
| SPEC-001 § Manage sequence | add `settle-restore` at the start, `drain` for the mailbox, the condition on adoption, the drain's request when an item's run leaves abnormally with items still queued, and `publish-state` at the exit of every sequence, however it ends |
| SPEC-001 § Startup, § Shutdown | the read, the hold and its release; the saver's stop |
| DEC-173 (proposed) | its "the feed broadcasts from the write funnel" consequence is superseded by DEC-196 |
| DEC-085, DEC-090 | ids now cross a process boundary; the file is a second holder of the id format |
| DEC-193 to DEC-203 | the refinements above, as notes |
| DEC-196 | note that DEC-204 replaces "never in stop phases": every sequence publishes as it ends |
| PRD-001 § 6 Startup and Failure | the restore step and its degraded cases |
| IMP-008 | subscribe to `publish-state`; build no seam of its own |
| REQ-039 | status, with its coverage evidence |

### Open at the end of design

- **A zoom request in the gap** between announcement and restore is
  overwritten by the saved one (§ Restore, Known limits). Accepted as a
  limit; no backlog item.
- **A second seat's history** is not restored (IMP-075's scope).
- **Persistence at the nested REPL**: a non-exiting use of `start-restored`
  already gives it; no command is added for it.

