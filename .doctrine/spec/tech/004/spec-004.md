# SPEC-004: Restart state

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

The **restart state** is the part of the WM's state that survives an orrery
restart while river keeps running: the contexts, each cell's tree and
floating list, the facts orrery keeps per window, the primary seat's focus
history, and for each monitor (orrery's lasting record of a display) what it
showed: a context it was held on and its pad. orrery saves it to a file as it
changes and
reads it back when it starts again. This spec states what is saved, the file and its
codec, how a file is checked and repaired, how a restore is applied, and how
the state is saved without delaying window management.

It is a component of the WM process (SPEC-001). SPEC-001 places each step in
the process: the restore at manage step 0 (`settle-restore`), `publish-state`
in every sequence's cleanup with its subscriber contract, the startup order
in `main` and the saver stopping last. This spec owns what those steps do.
The restore rebuilds contexts and overlays, which SPEC-003 defines, and
cells, which SPEC-001 defines. PRD-001 REQ-039 gives the product intent: the
arrangement survives a restart within one river session. ADR-004 makes the
saved state printable data. ADR-002 keeps it on the WM thread, apart from
the immutable snapshots handed to the saver.

```
main thread                WM thread                         saver thread
-----------                ---------                         ------------
restart-store
start-saver ─────────────────────────────────────────────▶  idle
read-restart-state ── saved-state
start :restore :hold ───▶  held: no adoption, no publish
load-init-file
release-restore-hold ───▶  default rule to the first roots
                           settle-restore: build, install
                           ... every manage sequence:
                           publish-state ─ snapshot ─▶ handoff ─▶ wait 1 s,
                                                                encode, write
WM thread ends
stop-saver ──────────────────────────────────────────────▶  final write
```

The first context and the pinned one are made before the init file loads. At the
release each of their roots that nothing has edited since takes `*default-rule*`, so a
default set in the init file reaches them (DEC-507). An applied restore then replaces
them; a failed one leaves them with the default. The step is contained: a default that
is no rule is reported and does not delay the restore.

## What is saved

Per context: its id, role, ordinal, name, new-window policy, whether it has
been visited, whether its floats are shown (SPEC-003 § Hidden tiers), its own
style changes (SPEC-003 § Contexts), its extension attributes (SPEC-003
§ The sequence; SPEC-001 § Attribute writes), and
its place in the most-recently-used order, and the monitor it was last used on.
The first sequence context is the shared one, which every output shows unless it
is held. Each context has one cell for each monitor. Per cell: the tree (each
container's
id, rule and params; each child's weight, marks and width; each leaf's window) and
the floating list (each entry's weight, marks, box and item: a window, or a
floating container saved as a tree is), the guests (what it holds that is owed to
another monitor) and the displacement (the tree and floats it had when its output
went; SPEC-003 § Displays come and go). Per window: river's
identifier (`river_window_v1.identifier`, protocol v4), orrery's id, the
box it remembers from its last float, the size its client last reported (river does
not repeat it for a window that is not shown), the attributes, and the client's two zoom requests,
fullscreen and maximise (DEC-193, DEC-201). Per primary seat: its stored
focus history, as entries of a context, a monitor and a window, which also carries
each
container's active child and the float stacking (DEC-195). A window in no
cell keeps its id and facts, unless it waits for a window claim (SPEC-003 §
Window claims): the file leaves that one out (`saved-windows`), and after a
restart it is adopted as a new window. Per monitor, in order of use: its
description and connector, the context it is held on, its host, and its pad:
which, whether it is shown, and whether the primary seat's keyboard was in it
(DEC-290, DEC-530).

Not saved: anything derived (plans, geometry, chrome, classifications), anything
river sends again (title, app id, a monitor's rect and whether it is connected),
anything the init file rebuilds (keymaps,
the global style, rules, defaults), and transient state (modes, selection, drags, the
insertion hint, the last focus and zoom sent to river). The camera is not
saved (DEC-220). Nor is a second seat's history, the minter's issued set,
a pad's summoner, a window claim, or the waits and activations that go with
claims. Every list is bounded by live state,
so the file does not grow with the session's age.

Two values carry this state. `snapshot` holds live objects: the contexts,
each with its cells' trees and floating lists by reference, the monitors, window
facts keyed by
window, and focus by window. It also holds what only the event stream reads
and no file has: each window's title and app id (SL-042), its
classifications and their sources (SPEC-005 § Classifiers), the
windows that wait for a claim, each marked so,
who has the keyboard, each monitor's rect and connection, which keymap the primary
seat is in (a restart starts at
root), when orrery started, loaded its init file and whether it restored
(DEC-297), and the token of its river session (IMP-257; see § Reading at start). `saved-state` is what a file decodes to:
windows named by identifier. A monitor's pad has the same form in both as in the
file. Both are immutable.

## The file

Two forms, each on its own line (the body is wrapped here), under
`$XDG_RUNTIME_DIR`:

```
(:orrery-restart-state :format 15 :session (DEVICE INODE CTIME-S CTIME-NS))
(:monitors (MONITOR ...) :contexts (CONTEXT ...) :windows (WINDOW ...)
 :focus ((CONTEXT-ID MONITOR-ID IDENTIFIER) ...))

MONITOR   (:id :description :connector :held :host :pad)     used last first
          :held is a context's id or nil, :host a monitor's id or nil, :pad a PAD
PAD       (:id CONTEXT-ID :shown BOOLEAN :keyboard BOOLEAN) | nil
CONTEXT   (:id :role :ordinal :name :policy :visited :floats-shown :style :attributes
           :last-monitor :cells (CELL ...))
          :style is a plist of :inner-gap, :nested-gap, :title-bars, any left out
          :attributes is an attribute record, NIL when empty, always written
CELL      (:monitor MONITOR-ID :tree TREE :floating FLOATING :guests (GUEST ...) :displaced DISPLACED)
GUEST     (ITEM MONITOR-ID ...)    a window or an embed, and the monitors it is owed to
DISPLACED (:tree TREE :floating FLOATING) | nil
WINDOW    (:identifier :id :box :size :attributes :fullscreen-requested :maximize-requested)
          :size is (WIDTH HEIGHT), integers, 0 until the client reports one, always written
tree      (:container ID (PACKAGE-NAME SYMBOL-NAME) PARAMS (CHILD ...))
PARAMS    (RULE-KEY (KEY VALUE ...) ...)  VALUE: plain data | (:rule PACKAGE-NAME . SYMBOL-NAME)
CHILD     (WEIGHT MARKS WIDTH ITEM)      WIDTH: ratio | integer | nil
ITEM      identifier | :gone | (:embed CONTEXT-ID MONITOR-ID) | tree
floating  ((WEIGHT MARKS BOX ITEM) ...)   ITEM: identifier | tree, never :gone
          box: (X Y WIDTH HEIGHT); a window's may be nil
```

The codec is pure and lives in L1 (DEC-194). It shares nothing with the
control socket's JSON. The file holds only lists, strings, integers,
ratios, finite floats, keywords, `t` and `nil`. It is printed under
`with-standard-io-syntax` with `*package*` bound to `KEYWORD`. It is read
with `*read-eval*` nil and a restricted readtable, in which `#`, quote,
backquote and comma are reader errors, so no reader macro (`#S`, `#n=`)
runs. A rule is saved as two strings and resolved by `find-symbol` at
restore, never read as a symbol. `restart-datum-p` and `param-entry-p` state
the data domain once, for the encoder's filter and the decoder's check.
The file is at most `+restart-state-max-bytes+` (16 MiB), and a tree nests
at most `+restart-state-max-depth+` (64) containers. Both bounds apply to
the reader and the writer.

Encoding is total and never signals. A param's value may be plain data or a
**saved rule**: a symbol with a home package, such as a strip's `:column-rule`, is
written as its two names under `:rule`, in a dotted list, which no plain data is.
Only a param's whole value is saved so, not a symbol inside a list. Any other
param is dropped, and a rule with no home package is written `nil`; each gives a
note. A leaf whose window has no facts is written `:gone`, inside a floating
container as in a tree, and a plain floating or focus entry whose window has no
facts is left out, without a note. The
encoder neither prunes nor normalises.

**Format.** `+restart-state-format+` is 15. Every change to a saved shape
bumps it (DEC-194). Files of formats 8 to 14 are read too
(`restart-format-readable-p`). `upgraded-body`, a pure function, first checks the
keys it rewrites by the old rules, then gives the body the shape of format 15: one
monitor, of id `"m"` and with no identity, which the first output to be identified
takes; one cell in each context, from its tree and floating list; and the pad and
the focus entries on that monitor, which is also every context's last one. Within
the old formats: a body of format 13 is one of format 14 whose
windows leave out `:size`, a body of format 12 is one of format 13 whose
contexts leave out `:attributes`, a body of format 11 is one of format 12 with no
saved rule in its params, a body of format 10 is one of format 11 with no embed,
a body of format 9 is one of format 10 whose
contexts leave out `:style`, and a body of format 8 is one of format 9 that
floats no container (DEC-353). A file of any other format is reported, with both
numbers, and orrery starts fresh. An orrery from before format 15 does so with a
file of this one, and overwrites it. History: 1 at SL-017; 2 when params became
one entry per rule and
`:first-in-focused` joined the policies (REV-024, DEC-206); 3 when a context
gained its role (DEC-262); 4 when the body gained `:pad` (DEC-290); 5 when
every tree child gained its width (DEC-306); 6 when a context gained
`:floats-shown` (SL-035, DEC-317); 7 when a child's marks could say that it is
minimised (SL-036, DEC-325); 8 when a floating entry gained its box (IMP-094); 9 when a floating entry could
hold a container (SL-038, DEC-353); 10 when a context gained `:style` (IMP-192);
11 when a tree could hold an embed (SL-043); 12 when a param could hold a saved rule (SL-046, DEC-410); 13 when a context
gained `:attributes` (SL-048, DEC-418); 14 when a window gained `:size` (ISS-057);
15 when the body gained `:monitors` and lost `:pad`, and a context got a cell for
each monitor (SL-058, DEC-530).
A width above 2 is valid, since
only its display is capped (SPEC-002). A floating entry has no width. A
saved context may leave out three fields: its role, read as `:sequence`, its
style, read as no changes, and its attributes, read as none, in any readable
format. An embed may leave out its monitor, read as the one of id `"m"`. A window
may leave out its size, read as none reported. A present
attribute record is validated, then stored sorted by key, so a restored
record equals its first snapshot.

## Reading at start

**The store.** `restart-store` answers the path and the river session's
identity, or no store. The path is `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.state`,
beside the control socket, with no override (DEC-198). The identity is the
Wayland socket's `(device inode ctime-seconds ctime-nanoseconds)`, read by
one `statx` that follows links. A new river session gives a new socket, so
the identity tells a restart within the session from a new session. There
is no store when either variable is unset or empty, when `WAYLAND_SOCKET`
is set (an inherited connection has no socket file), when the directory
fails its ownership and mode check, or when the display names no socket.
orrery then runs without saving or restoring, and says so once.

**The token.** The event stream's `snapshot` gives subscribers the same
identity, as an opaque string (`session-token`), or null when there is no store.
It is the value read at start: a socket put at the path later does not change
it. Equal tokens mean one river session, not that the state was restored.

**The checks.** `read-restart-state` takes them in this order, and stops at
the first that fails. It runs `lstat` before opening, so a FIFO cannot
block the start.

| Case | Outcome | Set aside? |
|---|---|---|
| No file | fresh start, reported | no |
| Not a regular file, or over the size bound | fresh start, reported | yes |
| Header unreadable or malformed | fresh start, reported | yes |
| A format other than 8 to 15 | fresh start, reported with both numbers; body not read | no |
| Another river session | fresh start, reported; body not read | no |
| Body unreadable or malformed | fresh start, reported | yes |
| Any other fault while reading | fresh start, reported with the condition's type | yes |
| An interrupt while reading | the start ends; the file is left as it was | no |

A **fault** (`restart-state-fault`) is every serious condition except an
SBCL interrupt or timeout: an interrupt says orrery was stopped, not that
the file is bad. Reports go through `report-restart-state`, one line each,
prefixed `orrery: restart state:`, and never signal.

**Setting aside.** A file kept as evidence is one that is damaged or that
orrery failed on (DEC-202). Another session's or format's file is valid and
is simply replaced. Reading only sets the saver's mark (`saver-set-aside`).
The saver acts on it at its next write: it hard-links the present file to
`PATH.bad`, replacing an older one, then renames the new file over `PATH`.
The path is never absent. A failure to set aside is reported, and the write
goes on.

## Validation, partition and repair

The decoder distinguishes two faults (DEC-262). A **malformed** file is
refused whole: one problem condemns it, and the decoder repairs nothing.
A file that is **sound but cannot be honoured as written** is repaired item
by item, and no window river still has is lost. Each role demotion, rule
fallback and dropped pad gives a note naming the context or container; the
unmatched windows are counted in one line; dropped leaves, floats and focus entries
are not noted.

Malformed: a key missing, unknown or repeated; a value outside its type
(box, rule, params, weight, marks, width, policy, role, ordinal); a tree deeper
than the bound; an id that is not a minted id, or one used twice anywhere
in the file (monitors, contexts, containers and windows share one id space; the
containers of all the displacements have one table of their own, where a live
container's id may recur); no monitor; hosts that go round, or that name no
monitor of the file; a context whose cells are not exactly one for each monitor; a
window or an embed in the live cell of a monitor that has a host; a window
identifier twice in the windows or twice in one cell, or in two cells of the pins
or of one pad; a tree or
floating leaf with no window facts; a float with no box; a floating entry that
holds nothing; no context; two
sequence contexts with one ordinal; two contexts with one name; a monitor's `:pad`
that is neither `nil` nor exactly a minted id and two booleans (DEC-291); a
`:floats-shown` that is not a boolean, or is false for a `:pad` context, whose
flag is always true (SPEC-003); a `:style` that is not a plist of valid values
for its three keys; an `:attributes` outside the attribute grammar or bounds
(SPEC-001 § Attribute writes; a deletion marker is not a record value). The
`:pad` id is a reference, so it does not count as a second use of its id.

Repaired:

- **Roles.** `partitioned-contexts` splits the saved contexts in file order
  into the sequence, the pin and the pads (DEC-262, DEC-285). The pin is
  the first `:pinned` anywhere in the file. A pad is a `:pad` with a
  non-empty name. A second `:pinned`, a nameless pad or an unknown role
  joins the end of the sequence with a fresh ordinal past the largest. Its
  floats are shown whatever the file says: it was hidden as an overlay, not
  as a context. The
  build then makes a blank visited sequence context when none is left, and
  an empty pin, its floats shown, when there is none.
  Tiles saved in an overlay are reported and stay hidden (DEC-257).
- **Windows.** A saved window river no longer has, and a `:gone` leaf, is
  dropped. One line counts the saved windows that did not come back.
- **Rules.** A rule that does not resolve to a function (the package
  exists, the symbol is fbound, and it is neither a macro nor a special
  operator) takes the default rule, `*default-rule*`. Below a root, a floating
  container's included, a root-only default gives way to the share along its axis.
  The report names the container's id and the rule it takes (DEC-194, DEC-507). A param that holds a saved rule which
  does not resolve is left out, with a note, so a strip then follows the default of `:column-rule`.
- **Trees.** A tree is normalised only when something was dropped or a rule
  fell back, so an intact tree comes back exactly as saved, container ids
  included.
- **Focus.** The decoder checks only the focus list's shape. An entry that names a
  context or a monitor not built, a window not matched or a window its cell no
  longer holds is dropped at build.
- **Each monitor's pad.** `restored-pad` keeps the saved value when its id names a
  context restored as a pad. Any other id (unknown, a sequence context, the pin, a
  demoted pad) gives the monitor no pad, hidden (DEC-291).
- **Other references.** A hold, a context's last monitor or an embed that names
  what was not built is dropped by the restore, and a guest's debt to a monitor
  that is not there goes when the displays settle. None gives a note. Orrery
  writes no such file.

## The restore

**The hold.** `main` always starts the WM held, with or without a file, and
releases it after the init file has loaded (DEC-200), so a saved rule
resolves against the user's definitions. While held, manage sequences run
as usual, mailbox included, but adopt no window, and nothing is published.
`release-restore-hold` posts one mailbox item, never dropped, that clears
the hold and settles the restore. `start` seeds the minter with every id
the saved state holds (`restored-minter`, DEC-085), so no id minted later
collides with a restored one. A bare `start` (REPL, tests) restores nothing
unless its caller passes a decoded state (DEC-203).

**Settling.** `settle-restore` acts only when a saved state is pending,
the hold is off and no stop has been requested, and it first marks the
restore `:applying`, so it acts once. `manage` calls it at the start of
every sequence, before the mailbox drains (DEC-195): that applies a restore
handed to a start without a hold. Under `main`'s hold, the release item
calls it during the drain. Items queued before the release ran against the
old state; every later item and step in that sequence, adoption included,
sees the restored one. A stop requested before the release leaves the file
as it was.

**Build, then install.** The build makes values and touches nothing but the
minter, so a failure leaves the WM as `start` made it (DEC-199). It indexes
the WM's new, unclosed windows by identifier, matches the saved windows,
builds the monitors, partitions the contexts, builds each context's cells from
their saved trees and floating lists, and maps the focus. A floating container
that lost windows over
the restart is settled as any edit of the list settles it: one window left is a
plain float in the box (RFC-003 R7). The install then writes, outside any
handler:

1. each matched window's saved id (`restore-window-id`, the one writer
   besides minting), box, attributes and zoom requests, and its size unless
   river has reported one: river reports none for a window that is not shown;
2. `wm-monitors`, `wm-contexts` and `wm-overlays`, replacing what `start` made;
   each monitor's pad slot and flag as saved, or no pad, hidden (DEC-295), and its
   summoner cleared; every window claim, wait and recorded activation dropped;
3. the primary seat's stored history; every live seat's sent focus set
   to `:restored`, which no window equals, so the next focus step states
   focus to river. When the keyboard was in the focused monitor's shown pad, and a
   window that pad owns came back with a saved focus entry, the keyboard starts
   there, on
   the most recent such window (DEC-296). Otherwise it starts in the current
   context's cell, on its most recent saved entry, even when it was on the pin
   (DEC-261). Only the seat's pointer is written, so the saved history keeps
   its order;
4. matched windows lose their new mark and are greeted, never placed;
5. the quiet-adoption flag, so the windows that opened while no orrery ran
   are placed by policy without taking the restored focus.

**Then the displays are settled** (`settle-monitors`; SPEC-003 § Displays come and
go). No built monitor has an output yet, so every output is matched. That covers
an output that came or went while no orrery ran, without a case of its own.

Step 2 writes SPEC-003's state directly, past `add-overlay` and the pad
primitives (§ Concerns).

**Failure.** Only the build is handled. A fault in it calls
`on-restore-failed`, which sets the saver's mark, then clears the pending
restore, then reports. The mark is therefore set before any publish, so
the first write sets the failed file aside. The WM goes on fresh. A
nonlocal exit or an interrupt during the build or install leaves the
restore `:applying` for the rest of the process. No second attempt is made,
nothing is published, and the file is left as it was.

**River below protocol v4** gives no identifiers. Every leaf is dropped,
and contexts, names, order and policies come back. Saving still works and
writes each leaf as `:gone`.

## Saving

**The snapshot.** `state-snapshot` builds one in a single pass, with no
recursion over data, because it runs in `manage`'s cleanup. It holds one
entry per context, the sequence then the overlays (an overlay's ordinal
reads 0). Each entry holds each of its cells' tree and floating list by reference.
Window facts are copied for every unclosed window with an identifier,
except a still-new window no cell holds, so the saver reads no window slot.
The primary seat's history is mapped from cells to context and monitor ids, and an
entry whose cell belongs to no context is dropped. Whether the keyboard is in
the pad is read from the seat's pointer (`seat-stored-cell`), because after a
close the newest history entry can be in another cell. Two comparisons exist.
`same-saved-state-p` compares what a file holds, so it passes over a window that
waits for a claim: trees, floating lists, guests, displacements and windows by
`eq`, monitor, context and window facts by value, and the focus list entry by
entry (ids by value, window by `eq`). A monitor's rect and connection are not
compared, so a display that moves is published and not saved. `snapshot-equal` is
that, every window's facts, the
waiting ones' included, and the facts only the stream reads. It decides whether
to publish: a publish with nothing changed hands nothing on (DEC-196).
Nothing is published while the restore is unsettled
(DEC-202).

**The handoff** (`src/model/handoff.lisp`) is one slot under one mutex and
a condition variable. A put replaces an unread value, so it never queues
and the WM thread never waits for a write. A closed handoff keeps a value
put after the close. No encoding or I/O happens under its lock.

**The saver** is a thread (`orrery saver`) that `main` starts before the
WM and stops after the WM thread ends (DEC-197, DEC-203). Its subscriber
puts a new snapshot in the handoff when it is the first, or when
`same-saved-state-p` says it differs from the last one published. So a title
change is published and not written. River reports a size after the publish, so a
size reaches the file with the next manage sequence; the one that hides a window
saves its last. The saver waits for a value, waits
`delay` (1 s, a keyword argument) or until closed, takes the newest value,
encodes and writes it. A snapshot is kept until it or a newer one is
written, so a failed write is retried after the next delay. A failure is
reported once, and its recovery once. Codec notes are reported when their
set changes. On close it writes what it holds at once. A saved state is at
most `delay` plus two writes old. `stop-saver` waits 2 s for the thread and
reports a timeout. No condition escapes the thread.

**Writing** (`write-restart-state`):

1. Encode, then check the text: within the size bound, and decoding back
   through the same reader. A text that fails is not written, and the last
   good file stays.
2. `mkstemp` a temporary file beside the path, mode 0600.
3. Write UTF-8, `fsync`, close.
4. If the mark is set, set the present file aside as `.bad`.
5. Rename the temporary file over the path.

A write never opens the path itself. A temporary file is unlinked if the
rename did not happen.

## Source boundaries and verification

The anchors cross three layers (ADR-003), split by what each layer may do:

| Layer | File | Holds |
|---|---|---|
| L1 | `src/model/restart-state.lisp` | the two values, the codec, validation, `partitioned-contexts`, `restored-pad`, `restored-minter`, tree and floating rebuild, `same-saved-state-p`, `snapshot-equal` |
| L1 | `src/model/handoff.lisp` | the one-slot handoff, and the change queue of the event stream (SPEC-001) |
| L2 | `src/wm/restore.lisp` | build, install, settle and release; `state-snapshot`; `publish-state` and the subscriber functions (their contract is SPEC-001's) |
| L4 | `src/session/restart-state.lisp` | the store, session identity, reading, reporting, writing, setting aside |
| L4 | `src/session/saver.lisp` | the saver thread |

Cited, not governed: `src/session/main.lisp` (`start-restored`, `main`) and
the WM slots `pending-restore`, `held-p`, `on-restore-failed`,
`quiet-adoption-p`, `published-state` and `state-subscribers`, and
`restore-window-id`, in `src/wm/wm.lisp` (SPEC-001). Also
`src/foreign/statx.lisp`, `src/session/runtime-files.lisp` (the path rule
shared with the control socket), and `src/wm/context.lisp`,
`src/wm/pads.lisp` and `src/wm/claims.lisp` (SPEC-003).

| What to check | Evidence |
|---|---|
| Codec round trip, validation, partition, bounds, reader safety | `t/restart-state.lisp` |
| Build, install, settle, hold, quiet adoption, failure, publish | `t/restore.lisp`, fixtures in `t/fixtures/restore.lisp` |
| Saver: coalescing, retry, final write, set-aside, reports | `t/saver.lisp` |
| Handoff | `t/handoff.lisp` |
| A real restart under river, the session check | `t/restart-headless.lisp` |

Tests supply every shipped default they read (STD-001). The integration
tests use a private runtime directory (ISS-022).

## Decisions

- Contents and values: DEC-193, DEC-201, DEC-220.
- Codec and format: DEC-194, DEC-206 (format 2), DEC-262 (format 3, role,
  partition), DEC-290 and DEC-291 (format 4, the pad), DEC-306 (format 5, the
  width of a tree child), DEC-317 (format 6, the flag of a context's floats),
  DEC-325 (format 7, the minimised mark), DEC-180's note (format 8, a float's box),
  DEC-353 (format 9, a floating container), DEC-410 (format 12, a saved rule),
  DEC-418 (format 13, context attributes), DEC-530 (format 15, the monitors),
  DEC-085 and DEC-090
  (ids in the file).
- Restore: DEC-195, DEC-199, DEC-200, DEC-257, DEC-258, DEC-261, DEC-285,
  DEC-295, DEC-296.
- Publish and saver: DEC-196, DEC-197, DEC-202, DEC-203, DEC-204.
- Store and session: DEC-198.

## Concerns

- **Restore writes SPEC-003's state directly.** The install sets
  `wm-contexts` and `wm-overlays` without `add-overlay`, writes the pad
  slots, flags and summoners without the departure rules, and drops every
  claim (`src/wm/restore.lisp`, `install-restore`). Each of those slots is
  single-writer in SPEC-003 with the restore as its one exception. The
  install is sound because it runs before any window is adopted or
  focused in a pad. A change to the pad or claim rules must check it.
- **An interrupted restore is final for the process.** A nonlocal exit
  during build or install leaves `:applying`, and nothing is published or
  saved until the next start. This is deliberate (no second attempt), and
  it keeps the file intact.
- **A missing extension falls back only for rules (IMP-106).** A rule that
  is no longer defined restores under the default rule (§ Rules above), with a report. The
  new-window policies are a closed set (`new-window-policy`), so an unknown
  policy is a malformed file today. When policies become an extension
  point, the restore needs the same fallback. A fallen-back container keeps
  its saved params; since params hold one entry per rule (DEC-206), the
  rule it takes reads its own entry, and the old rule's entry is kept.
- **The saver's join timeout.** `stop-saver` waits 2 s. A final write that
  takes longer is not awaited, and the process can exit before it ends.
  The rename keeps the old file whole either way. RSK-009 is the same shape
  for `stop`'s WM-thread join.
- **Suite time (CHR-027).** The saver tests use real delays and keep the
  unit suite near its budget.

## Open questions

- **Across river sessions (IDE-014).** A new river session starts fresh by
  design: the session identity refuses the file. Keeping contexts and
  their order across sessions, with windows rejoining by rule, is post-v1.
- **Second seats (IMP-075).** Only the primary seat's history is saved.
- **River refusing a quick restart (RSK-013).** An orrery started right
  after a killed one can be refused by river and exit.
- **Known limits.** A restart drops from a displacement the windows that closed
  and the embeds whose context went. A zoom request made between announcement and
  restore
  is overwritten by the saved one. A control command run while held is
  acknowledged, then replaced by the restore. An init file that never
  returns never releases the hold. An id of a window closed before the
  restart may be issued again (DEC-193). A window claim made during the
  hold is dropped when a restore installs; with nothing to restore it
  survives the release.
