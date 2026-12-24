<!-- doctrine:section sec-01 -->
## What changes, and where the boundary sits

### What the user gets

A config function or binding can start a program and give the window it opens
attributes in the same call:

```lisp
(spawn "emacsclient -c -e '(dired \"~/dev/acme\")'"
       :attributes '(("project" . "acme")))
```

When orrery recognises the window as the spawn's, it writes the attributes
before it places the window. A window rule could read them at placement,
though this slice adds no rules. A recognised window goes to the context that
was current when the spawn ran, and takes focus only if that context is still
current. A window orrery does not recognise in time is placed as any new
window is, untagged. Later, a command or a script names the window by
attribute, not by a title guess or an id it never learned:

```
orrery focus-window 'project=acme'
```

With no keywords, `spawn` behaves exactly as today.

The hard case is the primary one. The user's `emacs-mode` bindings (`Super+e
d`, `f`, `g`) spawn `emacsclient -c`. The Emacs daemon makes the frame, so
the window's process is not the spawned process or one of its children. The
signal that does reach such a window is the **activation token** of the
xdg-activation protocol. The spawn puts a token in the child's environment as
`XDG_ACTIVATION_TOKEN`. Emacs copies the token to the frame and sends it back
when it raises the frame, after the frame has mapped. River drops window
activations today, so the user's river fork gains a small extension that
forwards them to the window manager (WM).

### What changes in the program

```mermaid
flowchart LR
  subgraph orrery
    spawn["spawn (session)"]
    claims["window claims + held windows (wm/claims)"]
    adopt["adoption and release (wm)"]
    desig["window designator KEY=VALUE (model/control, commands)"]
  end
  subgraph river fork
    ext["river_activation_v1"]
    wlr["wlroots xdg-activation"]
  end
  client["client (e.g. Emacs frame)"]
  spawn -- "add_token(token)" --> ext
  ext -- "add_token + expiry" --> wlr
  spawn -- "launch, XDG_ACTIVATION_TOKEN" --> client
  spawn -- "install claim" --> claims
  client -- "activate(token)" --> wlr
  wlr -- "request_activate" --> ext
  ext -- "activation_requested(window, token)" --> adopt
  adopt -- "match, tag, place" --> claims
  desig -- "reads attributes" --> adopt
```

The diagram shows who owns each step. orrery mints the token and gives it to
river before the launch. The client hands the token to wlroots. The fork
passes the activation, with the WM's own window object, back to orrery, which
matches it to the spawn's claim.

Six pieces change:

1. **The river fork gains `river_activation_v1`** (DEC-452, DEC-458). It
   takes tokens from the WM, expires them, and forwards every window
   activation to the WM.
2. **A window records its pid** (DEC-457). A pure descent test decides
   whether a window's process descends from a spawned process.
3. **A window claim separates recognising a window from placing it**
   (DEC-453). A claim names where its window goes and floats it only when it
   carries a box. It can carry attributes and a token, and it can hold new
   windows hidden until the token arrives.
4. **Recognition** (DEC-451). At adoption, the claim tests a window with the
   caller's `:match` predicate if one was given, and otherwise with pid
   descent. A window that fails the test is held, as an orphan, while a
   token claim it could belong to is pending: one whose token river can
   still accept and whose app-id hint, if any, the window satisfies. The hold
   ends when the token arrives or `*activation-wait*` (0.5 s) passes. On
   stock river there are no tokens, so nothing is held.
5. **`spawn` takes keywords** (DEC-455): `attributes`, `match`, `app-id`,
   `lifetime`. With any of them, it runs in one call on the WM thread: it
   registers the token and flushes before the launch, then installs the
   claim, which knows the launched pid, before any window can be adopted.
6. **A window argument accepts `KEY=VALUE`** (DEC-456). It names the one
   window whose attribute matches, or it is refused.

Pads keep their behaviour. A pad's claim keeps its box, app-id matching, no
token and no hold.

### In scope

- The river fork extension, its tests and the re-pin of `flake.nix`.
- The window's pid, descent and the `/proc` parent lookup.
- Claims with optional placement, attributes, a token and held windows.
- `spawn`'s keywords.
- The attribute designator and `windows-with-attribute`.
- Migrating `config/projects.lisp:329`, which finds a zmx window with `jq`
  over titles, to finding it by attribute with `windows-with-attribute`.

### Out of scope

- Window rules (IMP-033). Attributes are present at placement, so rules can
  read them later.
- Urgency (IMP-078). The extension unblocks it: a foreign token's activation
  is a window asking for attention.
- Pads using tokens or holds, and placement keywords on `spawn`.
- Windows that send no token and do not descend from the spawn (some
  single-instance servers). They need `:match`.
- Activation through Xwayland, and X11 urgency.
- Matching operators other than `=`. DEC-456 reserves the syntax.
- The Emacs side of the three bindings, and per-occurrence metadata (IMP-069).

### What governs this

| source | how it binds |
|---|---|
| ADR-002 | Claims, holds and attributes are WM-thread state. A hold's timer only requests a manage sequence. A spawn with keywords runs on the WM thread. |
| ADR-003 | Descent, the hold release decision and designator parsing are pure. `/proc` and river requests are thin appliers. |
| ADR-006 | A spawn inside a failing command keeps its process and loses its claim. The window then arrives untagged, which is accepted and documented. |
| DEC-287 | The claim this slice generalises. It is amended at reconcile: matching may follow adoption, and a match floats the window only when the claim has a box. Its oldest-first matching, lifetime and settle order stay. |
| DEC-172 | Claim attributes are validated when the claim is made. A held window's record can still change before release, so a refused merge at release places the window untagged, with a warning. |
| DEC-178, DEC-119 | The designator reads the last tab-separated field and is parsed server-side by the parameter type. |
| DEC-100, DEC-193 | The pid is per-window state, transient and not saved in restart state. |
| DEC-223 | `:match` and the claim callback are documented arguments, not hooks. |
| REQ-020 | External control gains targeting by attribute. |
| POL-001, POL-002 | Zero warnings. `*activation-wait*` gets a row in the perturbation run. |
| STD-001 to STD-005 | Tests supply their own config, state behaviour, share helpers in `t/fixtures/`, wait on events, and use river only for what a unit test cannot show. |

Checked and not binding: ADR-004 (the layout tree is untouched) and DEC-171
(the `windows` query already carries attributes).

<!-- doctrine:section sec-02 -->
## The river fork extension

River receives every xdg-activation request through wlroots and drops it for
windows (`river/Server.zig:521-532`, with a TODO for "a rwm extension
protocol"). Upstream will not take the user's changes, so the extension lives
on the user's fork and must stay cheap to rebase for as long as the fork
lives. The axis-bindings patch sets the pattern: a new protocol file, a new
module, a few lines in `build.zig` and `Server.zig`, and a headless test. This
section specifies the protocol, the river side, and the seam orrery reaches it
through (DEC-452, DEC-458).

### The protocol: `river_activation_v1`

```xml
<protocol name="river_activation_v1">
  <interface name="river_activation_manager_v1" version="1">
    <description summary="activation for the window manager">
      Lets the window manager register xdg-activation tokens of its own and
      learn of every activation request a window makes. Only the client that
      is the active window manager may use it; river ignores requests from
      any other client and sends it no events.
    </description>

    <request name="destroy" type="destructor"/>

    <request name="add_token">
      <description summary="register a token">
        Make TOKEN a valid xdg-activation token, as if river had issued it.
        The window manager gives it to a client it launches, for example in
        XDG_ACTIVATION_TOKEN. River expires the token after its usual token
        lifetime (30 seconds) if no activation uses it first.

        A token can be used for one activation. The request has no effect if
        TOKEN is empty or already valid. In particular, adding a token again
        does not extend its lifetime.
      </description>
      <arg name="token" type="string"/>
    </request>

    <event name="activation_requested">
      <description summary="a window asked to be activated">
        WINDOW sent an xdg_activation_v1.activate request with a token river
        accepted, TOKEN. Sent whoever made the token.

        The event is not sent if the window manager has no river_window_v1
        object for WINDOW when the request is made, as before the first manage
        sequence that includes the window. The token is used up regardless.

        The event is sent at once rather than as part of a manage sequence. It
        may arrive at any time, including while a manage or render sequence is
        in progress. River always starts a new manage sequence after the event.
      </description>
      <arg name="window" type="object" interface="river_window_v1"/>
      <arg name="token" type="string"/>
    </event>
  </interface>
</protocol>
```

The manager names the window by the window manager's own `river_window_v1`.
A window that has no such object yet, because its first manage sequence has
not run, gets no event: the activation is dropped, as today, and the token
is used up, so the client cannot retry with it. Clients differ in when they
activate. Emacs does so after its frame has mapped, and river maps a window only
after a manage sequence has created its object, so its activation arrives. foot
does so before its first configure (EVD-004), so its activation is dropped, and
pid descent recognises it instead. A client that activates that early and does not
descend from the spawn stays untagged; IMP-232 owns that case.

Seat and serial are left out. wlroots checks the serial only when the client
names a seat (`types/wlr_xdg_activation_v1.c:112`), and a WM-registered token
has none. IMP-078 (urgency) may want a seat or serial flag later; that is a
version 2 of this protocol.

### River side

One new module, `river/ActivationManager.zig`, modelled on
`river/AxisBindings.zig`:

- **The global.** `init` creates `river_activation_manager_v1` at version 1.
  `Server.zig` adds the field, calls `init`, and adds the global to
  `blocklist`, so sandboxed clients cannot bind it, as for axis bindings.
  `build.zig` adds the protocol in the same three places as axis bindings.
- **Bound objects.** The module keeps a list of bound manager objects. Each
  object's resource destroy callback removes it from the list. Wayland calls
  that callback for a `destroy` request and when the client disconnects, so
  the list never holds a dead object. `destroy` is honoured for every client,
  active WM or not, as `AxisBindings.zig` and the inert window-manager
  handler do.
- **Who counts as the window manager.** The *active WM client* is the client
  of `server.wm.object` (`river/WindowManager.zig:29`), or none when that is
  null, as between one WM leaving and the next binding. Only objects of the
  active WM client take part: other clients' objects stay in the list, inert,
  until they are destroyed. If the active WM client binds the manager more
  than once, each of its objects receives every event, and `add_token` works
  on any of them. orrery binds it once.
- **`add_token`.** If the object's client is not the active WM client, it does
  nothing. If the token is empty or already valid, it does nothing either, and
  a repeat does not extend the lifetime: wlroots accepts duplicates, so one
  token could otherwise activate two windows. Otherwise it calls
  `wlr_xdg_activation_v1_add_token(server.xdg_activation, token)` and hands
  the token to a tracker that owns its expiry (below). If registering the
  token or setting up its tracker fails, the token is destroyed and river
  posts a no-memory error to the WM, which disconnects it: river's usual
  handling of a failed allocation.
- **`handleRequestActivate`** (`Server.zig`). For a `.window` surface it
  calls `ActivationManager.activationRequested(window, token_name)`. That
  looks up the window's `object` (`river/Window.zig:161`). If that is null or
  its client is not the active WM client, it does nothing. Otherwise it sends
  `activation_requested` on each of that client's manager objects and, when it
  sent at least one, calls `server.wm.dirtyWindowing()` so a manage sequence
  follows. A WM that never bound the extension gets no extra sequence.

**Why the event is sent at once.** The window-management protocol sends a
window's events inside a manage sequence, queued by `Window.manageStart`.
Queueing `activation_requested` the same way would need a pending-activation
field on `Window` and a send in `manageStart`. That is a change to
`Window.zig`, one of the files upstream changes most (33 commits this year,
with `Server.zig`; `Seat.zig` has 40), so most rebases would touch it.
Sending at once keeps the patch to the new module plus nine lines added and
two removed in `Server.zig` (the handler also recovers `server` from its
listener) and three in `build.zig`. It costs one guarantee: the event can
arrive at any time, between manage sequences or during one. orrery only
records it then and acts in the manage sequence river always sends next, so
the cost lands on nobody. The user
accepted this trade on the condition that it is written here and in the river
code. `activationRequested` carries the comment below. At `activation-3` it
still says "between manage sequences"; it follows this wording at the next
re-pin:

```zig
// Sent at once rather than queued into Window.manageStart, which would need a
// pending-activation field on Window and a send in manageStart. Keeping
// Window.zig untouched keeps this fork patch small to rebase (SL-052 design,
// "Why the event is sent at once"). The WM must therefore accept this event
// at any time, during a manage sequence too; dirtyWindowing() asks for the
// sequence in which it acts.
```

### Token expiry (DEC-458)

wlroots arms its 30 s expiry only for tokens it mints itself
(`token_init`, `types/wlr_xdg_activation_v1.c:63-90`).
`wlr_xdg_activation_v1_add_token` (`:422-435`, wlroots 0.20.3 as pinned) arms
none. A token it registers is destroyed only when an activation uses it
(`:321`) or when the display shuts down (`:353`). Without the fork's own
expiry, a spawn that matched by pid, failed to launch, or whose client never
activated would leave its token in river for the session.

The tracker owns one token's lifetime. It is set up in an order where every
failure has one owner to clean up:

1. Allocate the tracker. If that fails, destroy the token directly; no
   listener exists yet.
2. Add the tracker's listener to the token's `events.destroy`. Adding a
   listener cannot fail, so from here on the listener is the one place that
   tears the tracker down.
3. Create the timer and arm it. If either fails, destroy the token. The
   listener then frees the partly set-up tracker, removing the timer if one
   was created.

```mermaid
stateDiagram-v2
  [*] --> Gone: tracker allocation fails, token destroyed directly
  [*] --> Listening: tracker allocated, destroy listener added
  Listening --> Registered: timer created and armed
  Listening --> Gone: timer creation or arming fails, token destroyed
  Registered --> Gone: timer fires, token destroyed
  Registered --> Gone: activation uses token, wlroots destroys it
  Registered --> Gone: display shuts down, wlroots destroys it
  Gone --> [*]: destroy listener removes timer (if any) and listener, frees tracker
```

Once the listener is installed, every path to `Gone` runs through the token's
`destroy` signal. So the tracker is freed exactly once whatever ends the
token, and the timer never fires on a destroyed token: the listener removes
the timer before the tracker goes. The timer uses `xdg_activation.token_timeout_msec`, the value
wlroots uses for its own tokens. The pinned zig-wlroots (0.20.3) exposes
both the field and the token's `events.destroy` and `destroy`
(`src/types/xdg_activation_v1.zig:18, 62, 75`).

orrery cannot ask river how long a token lives, so it mirrors the lifetime as
a constant, `+activation-token-lifetime+` (30 s), commented with the fork's
site, `TokenExpiry.create` in `river/ActivationManager.zig`, whose comment
names the constant back. sec-04 uses it to end a token hold
early.

### orrery's seam

orrery reaches the extension through one method and two functions, so an
upstream equivalent would replace the fork protocol by changing one method and
one binding.

| piece | layer | role |
|---|---|---|
| binding of `river_activation_manager_v1` | session (`session.lisp`, beside axis bindings) | `:if-absent nil`, with a comment: optional; without it no token is minted and nothing is held |
| `river-activation-manager-v1-activation-requested` method | river (`river.lisp`) | calls `window-activation-requested` with the window of the proxy; nothing else |
| `(window-activation-requested wm window token)` | wm | records the token for the next manage sequence (sec-04) |
| `(mint-activation-token wm)` | wm | NIL when the global is unbound; else a token from the WM's minter, sent with `add_token`, and its expiry, from a clock read before the send (sec-05) |
| `+activation-token-lifetime+` | wm | the mirrored 30 s |

The Lisp binding is generated from the XML that the pinned river installs in
`share/river-protocols` (`flake.nix:120`), as for axis bindings: the system
`com.andrewsoutar.cl-wayland-client.protocol/stable/river-activation-v1` is
added to `orrery.asd` and used by the `orrery.wm`, `orrery.river` and
`orrery.session` packages. `build.zig`'s install list is the third of its
three edits.

### Fork mechanics and tests

- Branch `activation` stacked on `axis-bindings`; tag `activation-3`;
  `flake.nix` re-pinned to the tag, like the axis-bindings pin. The pin
  therefore also carries the axis-bindings fixes at `axis-bindings-4`.
- `test/activation.py` and `test/axis_bindings.py` share the harness
  `test/headless.py`, whose header has the commands to run both.
- `test/activation.py`, headless, in the style of `test/axis_bindings.py`:
  - a token the WM added, used by a window's activation, reaches the WM as
    `activation_requested` with that window and token;
  - a token river minted for another client is forwarded too;
  - a non-WM client's `add_token` registers nothing, it receives no events,
    and its `destroy` is honoured;
  - a WM that disconnects and a new WM that binds: an activation reaches the
    new WM only, and river does not touch the old WM's destroyed object;
  - an unused WM token expires: after the lifetime, an activation with it is
    rejected as unknown;
  - a WM token used before expiry is destroyed once: river runs past the
    lifetime after the activation without a crash, and a second activation
    with the same token is rejected as unknown;
  - a token added twice activates one window only;
  - an empty token is ignored;
  - an activation that reaches no manager object starts no manage sequence;
  - an activation during a manage sequence causes another one;
  - river exits cleanly with a token still pending.

<!-- doctrine:section sec-03 -->
## The window's pid and descent

A spawn given no `:match` recognises its window at adoption by asking whether
the window's process is the spawned process or descends from it. River sends
each window's pid as `unreliable_pid` (protocol v2), once, in the manage
sequence that announces the window, before `manage_start`
(`river/Window.zig:474-477`). orrery ignores it today. This section adds the
pid to the window, one pure descent test, and one thin edge that reads
`/proc` (DEC-457).

### Current and target behaviour

| | today | after |
|---|---|---|
| `river_window_v1.unreliable_pid` | no handler | written to the window's `pid` slot |
| window struct (`src/wm/wm.lisp:10-33`) | no pid | `(pid nil)`: a positive integer, or NIL |
| restart state (DEC-193) | per-window facts | unchanged: the pid is not saved |
| a spawn's claim test | none | `:match`, else descent from the spawned pid |

### The slot

```lisp
(pid nil)                        ; river's unreliable pid for the client: a
                                 ; positive integer, or NIL when river sent
                                 ; none or one <= 0; not saved (DEC-193)
```

The handler sits beside `identifier`'s (`src/river/river.lisp:126`):

```lisp
(defmethod river-window-v1-unreliable-pid ((proxy river-window-v1) pid)
  (setf (window-pid (window-of proxy)) (and (plusp pid) pid)))
```

River's protocol calls the pid unreliable: "inherently racy due to PID
reuse", not for "anything security sensitive", and possibly shared by several
windows of one process (`river-window-management-v1.xml:1038-1050`). The
argument is a signed int; orrery reads `0` or a negative value as none. The
pid is river's truth about the window, so like the title and
app-id it sits outside ADR-006's rollback. River sends it again to each newly
connected WM, so a restarted orrery learns it without restart state. For an
Xwayland window river reports the X client's pid (`river/Window.zig:1201`),
which is 0 when the client sets no `_NET_WM_PID`; that window then never
matches by descent.

### The descent test (pure)

A new file, `src/model/process.lisp`, holds three pure functions:

```lisp
(defun stat-fields (text)
  "The fields of a /proc/PID/stat TEXT after the command, as strings: the
state first, then the parent pid. The command is in parentheses and may itself
hold spaces and parentheses, so the split is after the last ')'. NIL when TEXT
has no ')'.")

(defun stat-parent-pid (text)
  "The parent pid in a /proc/PID/stat TEXT, a positive integer, or NIL when
TEXT does not parse or its parent field is missing, malformed or not
positive.")

(defun descends-from-p (pid ancestor parent-of &key (limit 64))
  "True when PID is ANCESTOR or descends from it: following PARENT-OF, a
function of a pid to its parent's pid or NIL, from PID reaches ANCESTOR within
LIMIT steps. False when PID or ANCESTOR is not a positive integer, when
PARENT-OF answers anything but a positive integer (NIL, 0, a negative number
or a non-integer), when the walk reaches a pid it has seen or reaches 1
without meeting ANCESTOR, or when it runs out of steps.")
```

The walk reads only the window's own ancestry, a few lookups. Taking the
parent lookup as an argument keeps the test pure (ADR-003) and testable
without `/proc`. Every value the walk meets, the first and each parent,
passes the same positive-integer check before it is used. Each refusal ends
the walk with false at once. So a malformed or racing `/proc` gives a miss,
never a hang or a false match.

### The edge

`proc-parent`, in `orrery.session`, beside `spawn`:

```lisp
(defun proc-parent (pid)
  "The parent pid of process PID, read from /proc/PID/stat, or NIL when the
file cannot be read or parsed."
  (ignore-errors
    (stat-parent-pid (uiop:read-file-string
                      (format nil "/proc/~D/stat" pid)))))
```

It reads the whole file and leaves the parsing to `stat-parent-pid`, so a
missing, malformed or nonpositive parent field gives NIL and descent ends.

The test helper `process-alive-p` (`t/session-script.lisp:34`) parses by hand
today. It changes to use `stat-fields`, keeping its guard: a stat that does
not parse counts as not alive.

```lisp
(let ((state (first (stat-fields text))))
  (and state (string/= "Z" state)))
```

(`(string/= "Z" nil)` would compare against `"NIL"` and report a truncated
stat as alive, which is why the guard stays.)

### What it misses, by design

Matching by pid is best effort, as the protocol cautions:

- **Reparenting.** A launcher that forks the real client and exits leaves the
  client reparented to init or a subreaper, so the walk never reaches the
  spawned pid. The window then fails the test and falls to the token hold
  (sec-04).
- **Daemon-made windows.** `emacsclient -c` asks the daemon for a frame, so
  the window's pid is the daemon's. The token is what recognises these.
- **Several windows of one process.** A claim is one-shot, so only the first
  window that passes takes the claim. Later windows of the same process are
  placed as usual, untagged.
- **pid reuse.** If the spawned process exits and its pid is reused by an
  unrelated process whose window arrives within the claim's lifetime, the
  window can be mis-tagged. This is accepted and documented in `spawn`'s
  docstring; the claim's lifetime (10 s by default) bounds the window of
  exposure.

### Tests

Unit tests over `descends-from-p` with a table lookup as PARENT-OF: the pid
itself, a chain of three, a cycle, a pid or ancestor of 0 or less or NIL,
a parent lookup answering NIL, 0, a negative number or a non-integer partway
up the chain, and the step limit. `stat-fields` over a command with spaces,
with parentheses, with a newline inside the command, and over text with no
`)`. `stat-parent-pid` over a missing, a malformed and a nonpositive parent field.
`process-alive-p` treats a stat that does not parse as not alive. The handler: a window gets
its pid, and 0 or a negative value gives NIL. No test reads `/proc` except
`process-alive-p`'s existing callers.

<!-- doctrine:section sec-04 -->
## The claim and held windows

A **window claim** (SL-030, DEC-287) is a one-shot promise about the next new
window a predicate accepts. Today a claim always floats its window at a box in
a pad: recognising the window and placing it are one step. A spawn's claim
needs them apart. It places its window normally, tags it, and may recognise
it only after adoption, by activation token, while the window waits hidden.
This section changes the claim, adds **held windows**, and states when
each claim settles (DEC-453 and its amendments, DEC-451, DEC-458).

### The claim

```lisp
(defstruct (window-claim ...)
  key            ; identifies the claim; one claim per key
  predicate      ; (window) -> true: the adoption-time test
  context        ; where the window goes: a pad, or the context current at spawn
  box            ; a rect: float the window there; NIL: place it normally
  attributes     ; a native attribute patch, written at match, or NIL
  token          ; the activation token this claim's window may send, or NIL
  token-expiry   ; internal real time after which river no longer accepts TOKEN
  hold-app-ids   ; NIL, or app ids: hold only windows of these apps
  callback       ; (window) -> anything, once, when the claim settles; or NIL
  deadline       ; internal real time after which an unmatched claim expires
  window)        ; the window it matched, once matched
```

What changes from today:

- `box` becomes optional. A claim with a box floats its window there, as a
  pad's claim does. A claim with NIL places it with `place-in-context` into
  the claim's context, focused only if that context is current.
- `attributes`, `token`, `token-expiry` and `hold-app-ids` are new. A claim
  with no token holds nothing, so a pad's claim behaves exactly as today.
- `context` stays required. Every claim has a destination, so
  `stale-claim-p` and the predicate's error report need no new case.

`add-window-claim` takes the new slots by keyword:

```lisp
(add-window-claim key predicate context
                  &key box attributes token token-expiry hold-app-ids
                       callback (lifetime 10) (wm *wm*))
```

It signals, storing nothing, when a given box fails `box-problem`, or when
`(checked-merge-attributes nil attributes)` reports a problem (DEC-172). So no
claim holds attributes that could not be written to a fresh window. The check
only validates: the claim stores the patch itself, so a deletion entry (a key
to NIL) survives and still deletes that key if a held window's record gained
it meanwhile.

The claim stores copies. `attributes` is copied with
`copy-attribute-record`, which copies every cons, key and value string and
keeps deletion entries, and `hold-app-ids` with `copy-list` of copied
strings. A caller that changes its own data after the claim is made, on any
thread, cannot change the claim. Claims are owned state under ADR-006, and
this keeps the state the unit captures independent of the caller's data.
`launch-into-pad` (`src/commands/pads.lisp:100`) passes its box by keyword;
the test call sites (`t/pads.lisp`, `t/fixtures/wm.lisp:1042`,
`t/restore.lisp:2920`, `t/tier-visibility.lisp:715`) change the same way.

### A new window's path

```mermaid
stateDiagram-v2
  [*] --> New: river announces the window
  New --> Placed: a claim's predicate accepts it (bound, attributes, claim placement)
  New --> Held: no predicate accepts it, and a holding claim is pending
  New --> Placed: no claim takes it (normal placement)
  Held --> Placed: activation with a pending claim's token (bound, attributes, claim placement)
  Held --> Placed: deadline passes, or no holding claim is left (normal placement)
  Held --> Gone: something else attaches it, or it closes
  Placed --> [*]
  Gone --> [*]: dropped from the hold list
```

The diagram shows a window's states during adoption. "Claim placement" means
the claim's context and box. "Normal placement" means the current context and
the usual focus rule, as for a window no claim names.

A **holding claim** for a window W is a claim that, at time NOW, is unmatched
and not abandoned, has a token, has a `token-expiry` after NOW, and either has
no `hold-app-ids` or names W's app id among them. River sends a window's
app id before the manage sequence that announces it (`river/Window.zig:540-546`),
so the hint is readable at adoption. The hint only narrows which windows are
held. It never changes which window the claim's predicate or token accepts.

### Held windows

A held window is adopted but not placed: it is greeted, its new mark is
cleared, and it is in no context, so it is an orphan. Orphans are hidden, and
`arrange` already proposes 0x0 to every attachable window never sent a size
(`src/wm/wm.lisp:795-797`). So a held window is configured, maps, and can send
its activation, with no new proposal code (DEC-455 amended).

The WM keeps `holds`, a list of `(window . deadline)`, beside
`window-claims`. Only `claims.lisp` writes it. (The name `held-windows` is
taken: `src/wm/tiers.lisp:64` uses it for what a cell's tiers hold.) A hold's deadline is fixed when
the hold starts:

```
deadline = min(now + *activation-wait*,
               the latest effective end among the holding claims)
effective end of a claim = min(its deadline, its token-expiry)
```

The hold lasts at most `*activation-wait*`, and no longer than some holding
claim could still take the window. River cannot accept an expired token, so
waiting past every claim's effective end buys nothing (DEC-458). One claim
ending early does not cut short a hold another claim still justifies. A claim
made after the hold started does not extend the deadline. It can still take
the window by activation before the deadline. With the default 0.5 s wait,
10 s lifetime and 30 s token lifetime, the wait decides for any window that
arrives at least 0.5 s before its holding claims end.

A window is **pending a hold** when it has an entry in the hold list, is
open, and is in no context. `pending-hold-p` is the one test for it. An entry
can briefly outlive its pending state, for example when a command attaches the
window and a fault aborts the release step before the window's `:drop`. Every
reader below that cares whether a window is still waiting uses
`pending-hold-p`. Only the release step reads the bare list.

`*activation-wait*` is exported, defaults to 0.5 s, and gets a row in the
perturbation run (POL-002, STD-001).

A held window keeps its minimise request. `minimise-requested` is not cleared
when the hold starts. A client's request to minimise while held is recorded
too: the minimise handler (`src/wm/membership.lisp:55-60`) records the flag
for a held window as it does for a new one. The release places the window with
`adoption-marks`, and the flag is cleared after that placement or when the
hold is dropped (DEC-336).

### Recording an activation

`window-activation-requested` (sec-02's seam) appends `(window . token)` to
the WM's `activations` list. River follows the event with a manage sequence.
An activation is decided in the first manage sequence that processes it,
which is the acceptance cutoff. In that sequence, the claim sweep runs first.
So a claim that expired before then is gone, and its token no longer counts.
A claim's `token-expiry` bounds only how long a hold waits. An activation
river forwarded carries a token river accepted, so the bind pass does not
test `token-expiry`: a live claim binds it even when the sequence that
processes it runs after the local expiry.
Then, for a held window, an activation wins over the hold's deadline, so a
token processed in the same sequence as the deadline still tags. A token
processed after the sequence that released the window does not.

The release step works in two passes, so that a fault cannot lose a
single-use token:

1. **Bind.** For each recorded activation, in the order received: bind the
   claim that carries its token to its window, when all of these hold. The
   window is in the hold list, open, and in no context. No claim is already
   bound to it. The claim is unmatched and not abandoned. Then drop the
   activation from the list, matched or not. So a window binds at most one
   claim, the first whose token it sent, and a window a command attached or
   river closed since its activation binds none. Binding is a slot write that
   cannot fail. An activation for a window that is not held
   (foreign tokens, a late duplicate, a token whose claim has gone) is dropped
   here. IMP-078 may later act on foreign tokens.
2. **Decide and place.** Each held window is decided and placed (below). If
   one placement signals, the bindings made in pass 1 survive. The next
   sequence retries each bound window through its bound claim.

### The release decision (pure)

```lisp
(defun hold-outcome (deadline now &key closed-p placed-p bound-claim holding-p)
  "What becomes of a held window at NOW: :DROP when it closed or something
else placed it; (:CLAIM CLAIM) when CLAIM is bound to it, by an activation in
this sequence or by one whose placement failed before; :RELEASE when DEADLINE
has passed or no holding claim is left; else :KEEP.")
```

The checks run in that order. So a window that closed or was attached by a
command is dropped first, and a bound claim comes before the deadline. The
applier, `release-held-windows`, gathers each input from WM state, calls
`hold-outcome`, and acts:

- `:drop` removes the entry and clears the minimise flag. If a claim is bound
  to the window, `:drop` removes that claim too, without its callback. The
  window left the hold some other way (a command attached it, or it closed),
  so the claim did not place it. There is one exception: a placement by the claim
  that signals after the window reached its context is dropped here in the next
  sequence, and the claim goes without its callback. No claim that can hold a
  window has a callback today. Its attributes may never have been written,
  if an earlier placement fault unwound the pass before this window's turn.
- `(:claim claim)` admits the window as an adoption match does (below), then
  removes the entry.
- `:release` places the window normally, then removes the entry.
- `:keep` does nothing.

A placement that signals leaves the entry in place, so the next sequence
retries it. That is the retry adoption gives a new window today. It keys on
the hold list, not on the new mark, because a held window's new mark is
already clear.

Both placements keep the adoption policy. Each passes `adoption-marks` and
`:follow t`. Each takes the focus only when the adoption is not quiet
(`wm-quiet-adoption-p`) and the window has no marks. A claim placement also
takes it only when its context is current. Normal placement goes into the
current context.

### Adoption and release in one place

`adopt-new-windows` (`src/wm/wm.lisp:566-605`) becomes:

```
sweep-window-claims
release-held-windows                    ; new: bind pass, then decide pass
for each new, open window:
  unless a context holds it:            ; as today: only placement is guarded
    claim := window-claim-for           ; bound claim, else oldest whose predicate accepts
    if claim:              admit-claimed-window wm claim window
    elif holding claims:   decide to hold; deadline from the rule above
    else:                  place-adopted (current context, usual focus)
  greet-window
  held := decided to hold and hold-window window deadline   ; after the greet
  unless held:             clear minimise-requested
  clear new mark
finally: settle-adopted-claims
```

The hold's entry is added only after `greet-window` succeeds. If the greet
signals, the window stays new with no entry. The next sequence decides again
from scratch, and a claim that now accepts it may take it. So a hold is never
created twice, and a new window is never in the hold list.

`hold-window` arms the wake first and adds the entry only if arming worked,
and returns true when the window is held. If the timer cannot be made or
scheduled, it reports a warning, places the window normally at once with
`adoption-marks`, and returns NIL, so the loop clears the minimise flag as for
any placed window. No entry can exist without its wake.

`admit-claimed-window` serves both an adoption match and a token release:

1. Write the claim's attributes: `checked-merge-attributes` of the window's
   record and the claim's patch. On a problem, report a warning naming the
   window and the claim, and go on untagged (RV-295 F-1). A held window's
   record may have been changed through `@ID` since the claim was made, so
   claim-time validation cannot rule this out.
2. Place: with a box, float the window at the box in the claim's context, as
   today. With NIL, `place-adopted` into the claim's context. `place-adopted` is
   the one normal placement, with the marks and focus rule above; `:release`, an
   unclaimed window and a hold that cannot arm its wake all use it.

Attributes go before placement, so anything placement runs sees the window
tagged.

### Settlement

A claim **settles** when its window is in a context and its adoption is
complete: the claim is bound, the window is in a context, the window's new
mark is clear, and the window has no entry in the hold list. A held window's
entry goes only when the release step places it with its claim, or when
`:drop` removes the claim with it. `settle-adopted-claims` (`src/wm/claims.lisp:132-156`)
changes its test from "bound and not new" to that one. Settlement still
removes all settled claims first, then calls each callback once, guarded,
after the new marks clear (DEC-287's order).

The "in a context" test is what the held path needs. A held window is not
new, so the old test would settle a claim the moment a token bound it, even
if placement then failed. The "not new" test stays for the direct path. If
`greet-window` signals after a direct placement, the window stays new, and
the claim waits for the retried adoption instead of settling early.

A bound held window that something else attached never settles its claim:
its entry is still in the list until `:drop` removes the claim. That holds
even when a fault aborts the release step before the window's turn and
settlement runs in the cleanup. A claim settles only for a placement it made,
but not for every one: see the exception under `:drop`.

**A bound window that closes.** `stale-claim-p` (`claims.lisp:66-75`) today
treats a bound claim as stale only when its window closed while still new. A
held window bound by a token is not new. If its placement failed and it then
closed, nothing would remove the claim. The test becomes "its bound window
closed", whatever the new mark. A closed window that a claim had already
placed is removed by settlement or by this sweep, whichever runs first,
without its callback, as today.

`window-claim-pending-p` (`claims.lisp:85-95`), which pads read, changes the
same way: a bound claim is pending until it would settle.

### The wake

A held window must be released at its deadline even if nothing else happens.
`hold-window` arms one SBCL timer per hold:

```lisp
;; One self-wake per hold. The second such mechanism, beside the animation
;; ticker (src/session/ticker.lisp): at a third case, unify them into one
;; wake service (SL-052 design, "The wake"; DEC-453).
(sb-ext:schedule-timer
 (sb-ext:make-timer
  (lambda ()
    (call-contained "a held window's wake" (lambda () (send-manage-request wm))))
  :thread t)
 (max 0.001 (seconds-until deadline)))
```

The request runs in `call-contained`, so a failure in the timer's thread is
reported to the one sink. The deadline is computed with `seconds-after`
(`src/model/handoff.lisp`), the one conversion from seconds to internal time,
which stays exact in a long session. The timer only asks for a manage sequence. Every decision stays on the WM
thread (ADR-002) and in `hold-outcome` (ADR-003). The ticker gets the
matching comment, naming this site. A timer is not cancelled when its hold
ends early: a manage sequence with nothing to release is harmless.

`send-manage-request` and its helper `send` move from `orrery.session` to
`orrery.wm`. The WM layer already owns the gate, the display and
`send-manage-dirty`, and it already sees `through-gate` and
`wl-display-flush`. The session and the ticker keep calling it through their
use of `orrery.wm`. The stranded-stop fixture
(`t/fixtures/config-homes/stranded-stop/orrery/init.lisp:63`) encapsulates
`orrery.wm::send-manage-request` instead.

### Boundaries

- **Several pending claims.** Every holding claim can hold a window, and a
  window is held once whatever the number of holding claims. A token names
  exactly one claim, so an activation releases a window to that claim only.
- **The claim goes first.** If a holding claim expires or its context goes
  (`stale-claim-p`), the sweep drops it. A window it was holding is released
  normally once no holding claim is left, untagged.
- **A held window is targetable.** It is an orphan, so `@ID` and the
  attribute designator can reach it, and a command can attach it. An attach
  makes the next decision `:drop`. An unbound claim stays unmatched and may
  still match another window.
- **Install.** Install runs during the startup hold, before anything is
  adopted (`src/wm/restore.lisp:253-264`), so no window can be held then.
  `drop-window-claims` empties the hold list and the activations with the
  claims, so nothing stale survives it.
- **Restart.** `state-windows` (`src/wm/restore.lisp:360-384`) saves every
  identified, open window whose new mark is clear, orphans included. Its
  snapshot feeds both the saver and the control events (DEC-304;
  `src/model/events.lisp:107, 441, 457`), so the hold must not change what it
  lists: a held window stays visible to queries and events, as any orphan is.
  Only the restart image leaves it out:
  - a window's live facts gain `pending-hold-p`, read from `pending-hold-p`
    when the snapshot is taken, so a window a command already attached is
    saved as attached;
  - one function, `saved-windows`, gives a snapshot's windows less those
    pending a hold. `encode-restart-state`
    (`src/model/restart-state.lisp:973`) and `same-saved-state-p` (`:1181`),
    which decides whether the saver writes (`src/session/saver.lisp:28`),
    both read it. So a change only to a held window's facts does not trigger
    a save, and a hold that ends does;
  - `snapshot-equal` (`:1204`), which decides publication, today relies on
    `same-saved-state-p` for every window's saved facts. Once that reads
    `saved-windows`, `snapshot-equal` must compare all of `snapshot-windows`
    itself, with `window-entry-equal-p` as well as the live facts (title,
    app id, and now `pending-hold-p`). Otherwise a change to a held window's
    attributes would be published as no change, and its `window_changed`
    event lost (DEC-304).

  After a restart, river announces the window again, restore finds no facts
  for it, and it is adopted as a new window. A window pending a hold is in no
  context and no focus history, so nothing else in the image names it.
  Deliberate orphans are not held, so they still restore as orphans.
- **Pads.** A pad's claim has a box and no token, so it never holds, and its
  adoption path is unchanged apart from the settle and stale tests.

### Tests

Unit tests through `t/fixtures/wm.lisp`'s `arriving-window` and
`adopt-windows` helpers, with a recording placement collaborator where the
order matters:

- a claim with NIL box places in its context, focused only if that context is
  current; a pad's claim still floats at its box;
- attributes are on the window when placement runs;
- `hold-outcome` over each input: closed, placed meanwhile, bound claim,
  deadline passed, no holding claim left, keep;
- the bind pass: an activation binds the first live claim whose token its
  held window sent; every activation is dropped, matched or not; a window
  attached or closed since its activation binds none; an activation recorded
  before its claim's `token-expiry` and processed after it still binds while
  the claim is live;
- a hold whose timer cannot be armed: one warning, the window placed
  normally at once, no hold entry, its minimise request honoured and the flag
  cleared;
- a held window is an orphan, hidden, proposed 0x0, and not focused;
- isolation: two pending claims; a wrong or foreign token; a held window that
  closes; a claim whose context goes while it holds; a claim that expires
  before the hold's deadline; a late or duplicate activation after release;
  an app-id hint that narrows the hold without weakening the predicate or
  the token;
- a held orphan whose attributes are filled through `@ID` before token
  release is released on time, placed untagged, with one warning;
- settlement: a token release whose placement fails does not settle; a direct
  placement whose greet fails does not settle; both settle on the retry;
- the timer's sequence releases a window whose deadline passed with no other
  event.
- two held windows with valid activations queued in one sequence, the first
  placement signalling: the second is still tagged, now or on the retry;
- staggered claims: one claim's early end does not cut short a hold another
  claim justifies; a lone claim with a short lifetime ends the hold at its
  effective end;
- a window that asked to be minimised before or during its hold is placed
  minimised and unfocused, on token release and on deadline release;
- a bound held window whose placement failed and which then closes: its
  claim is swept;
- a hold whose greet signals: no entry, and the retry holds it once; a wake
  that cannot be armed: the window is placed normally at once;
- an activation processed in the same sequence as the hold's deadline tags
  the window; one processed after release does not;
- a held window is in the live snapshot and its events, as any orphan, but
  not in the encoded restart image; a restart adopts it as new;
- a change only to a held window's attributes: `same-saved-state-p` true,
  `snapshot-equal` false, and `window_changed` delivered; a hold's end is
  seen by both;
- a held window a command attached, while a fault aborted the release step
  before its turn: it is saved as attached, and its bound claim does not
  settle and is removed by the next sequence's `:drop`;
- two activations with different valid tokens for one held window bind only
  the first claim; an activation queued for a window that a command then
  attached, or that closed, binds nothing; a bound window attached after an
  earlier placement fault removes its claim without settling it;
- a caller mutating its attribute alist or app-id list after the claim is made
  does not change the claim; a deletion entry in the patch deletes a key the
  held window gained meanwhile.

<!-- doctrine:section sec-05 -->
## `spawn`

`spawn` (`src/session/session.lisp:397-401`) runs a shell command as a client
of the managed river session and returns the launched process. It takes no
options and knows nothing of the window that follows. It is called on the WM
thread by commands (`src/commands/commands.lisp:236, 1402, 1643, 1655, 1666`;
`src/commands/pads.lisp:48`), and off it from config and the REPL. Every
caller ignores its value. This section gives it keywords that claim the
window it starts (DEC-455, with its amendment to propose 0x0).

### The interface

```lisp
(defun spawn (command &key (attributes nil attributes-p) (match nil match-p)
                           (app-id nil app-id-p) (lifetime 10 lifetime-p))
  "Run the shell COMMAND as a client of the managed river session, and return
the launched process.

With no keyword, that is all. With any keyword, SPAWN also claims the window
the command opens. ATTRIBUTES, a native attribute patch (an alist of key to a
string or list of strings), is written to the window before it is placed. The
window goes to the context current at the spawn, and takes the focus only if
that context is still current. The window is recognised by MATCH, a function
of a window, if given, and otherwise by its process descending from the
launched one. Failing that, it is recognised by the activation token SPAWN
gives the command in XDG_ACTIVATION_TOKEN, if the client sends it back.
APP-ID, a string or list of strings, narrows which new windows wait for the
token. The claim ends after LIFETIME seconds.

Best effort: a window that is not recognised in time is placed as usual,
untagged. Called inside a command that then fails, the command's rollback
drops the claim while the process runs on (ADR-006), so its window arrives
untagged. pid descent can mis-tag a window when a pid is reused within the
claim's lifetime.

With a keyword, SPAWN runs on the WM thread and signals when orrery is not
running.")
```

"Any keyword" means any keyword supplied, whatever its value: the
supplied-p variables decide, so `(spawn command :lifetime 10)` and
`(spawn command :attributes nil)` claim. No keyword supplied: the body is
today's, unchanged. Its environment, its process and its errors stay the
same.

### With a keyword: one call on the WM thread

```mermaid
sequenceDiagram
  participant C as caller
  participant W as WM thread
  participant R as river (fork)
  participant P as child process
  C->>W: call-in-wm (or directly, on the WM thread)
  W->>W: validate attributes, match, app-id, lifetime
  W->>R: add_token(token), then flush
  W->>P: launch, XDG_ACTIVATION_TOKEN=token
  W->>W: add-window-claim (predicate closes over the pid)
  W-->>C: the process
  Note over W,R: no manage sequence can run between these steps,<br/>so no window is adopted before its claim exists
```

The sequence shows why the whole call runs on the WM thread. Adoption also
runs on the WM thread, so no window can be adopted between the launch and the
claim. And the pid is known before the claim's predicate can run.

1. **Validate.** Each input is checked before anything changes, and a bad one
   signals with the input named:
   - `attributes`: `(checked-merge-attributes nil attributes)` reports no
     problem (DEC-172);
   - `match`: NIL or a function;
   - `app-id`: NIL, a string, or a proper list of strings. It is normalised
     here to NIL or a list, a string becoming a one-element list, so the
     claim and its hold test see one representation;
   - `lifetime`: a positive real whose deadline, in internal time units,
     computes to an integer. The deadline arithmetic runs here, before
     launch: SBCL's positive infinity passes `plusp` but fails `round`, and
     that must not fail after the launch;
   - `command`: a string.
2. **Token.** `(mint-activation-token wm)` reads the clock, then mints a
   token, sends `add_token` and flushes (sec-02). It returns the token and its
   expiry, the clock reading plus `+activation-token-lifetime+`. The clock is
   read before the request is sent, so the expiry is never later than
   river's, however long the send or the launch takes. That also rests on the
   token being new: river ignores a token it already holds, which would keep
   its earlier expiry. The minter below never repeats one within a WM
   session. After orrery restarts, its minter knows only the restored ids, so
   a new token can, with odds of about one in 32^7 for each token still live,
   equal one the previous session registered less than 30 s before. River
   keeps the old token and its earlier expiry, and sends no event when it
   expires. Two outcomes follow. If the old token expires first, the new
   client's activation is refused by river, orrery waits to its own
   deadline, and the window is placed untagged. If a client of the previous
   session activates a held window with the old token first, that window
   binds the new claim and is mis-tagged. The residual is accepted, not
   guarded. Without the extension
   it returns NIL, no token is set, and the claim holds nothing.

   The token comes from the WM's minter (`wm-minter`, `src/wm/wm.lisp:149`),
   which never returns an id twice (`make-minter`, `src/model/ids.lisp:21`).
   So two pending claims never share a key, and `add-window-claim` never
   silently replaces one. A raw `nanoid` gives no such promise. The claim's
   key is the token, or a minted id when there is none. A seven-character id
   is ample against guessing: a token only lets a window be recognised as a
   spawn's, and it lives 30 seconds.
3. **Launch.** `uiop:launch-program` with `spawn-environment`, plus
   `XDG_ACTIVATION_TOKEN=token` when there is a token. If the launch signals,
   `spawn` signals and installs no claim. A registered token then expires in
   river by itself (DEC-458).
4. **Claim.** `add-window-claim` with:
   - predicate: `match`, else `(lambda (window) (descends-from-p (window-pid
     window) pid #'proc-parent))`, PID being the launched process's;
   - context: `(current-context wm)`; no box;
   - `:attributes`, `:token`, `:token-expiry`, `:hold-app-ids` the
     normalised app-id list, `:lifetime`.
5. Return the process.

The pid is `uiop:process-info-pid` of the launched process: `sh`, run by
`env`. `env` executes `sh` in place, so the pid is the shell's, and the
command's processes descend from it.

### In a command (ADR-006)

A command that spawns runs inside its unit. The claim is owned state, so a
rollback drops it. The launch and `add_token` are irreversible and run at
once, as invariant 6 states for SPAWN. The process runs on, and its token
expires in river. The window arrives with no claim and is placed as usual,
untagged. That is documented in the docstring, not handled. A same-thread
`call-in-wm` joins the unit (invariant 4), so the WM-thread path above needs
no special case inside a command.

### Not built

- Returning the claim key, or taking one from the caller. All callers ignore
  the value today, and the attributes are the handle.
- Placement keywords (box, context). Pads keep `launch-into-pad`.
- A fallback when no WM runs. A spawn with keywords needs the WM's claims, so
  it signals rather than launch untracked.

### Tests

- Validation before launch: a bad attribute patch, `match`, `app-id`,
  `lifetime` (infinity included) or command signals and launches nothing (a
  recording launcher).
- An explicit default or NIL keyword (`:lifetime 10`, `:attributes nil`)
  still claims.
- The token's expiry is computed from a clock read before `add_token` is
  sent, shown with a recording river collaborator that delays the flush.
- Two claimed spawns get distinct keys, even when the id generator repeats
  (a fixed generator given to the minter).
- No keyword: the launched command and environment are as today.
- A claimed spawn without the extension: no token in the environment, and
  the claim holds nothing.
- A claimed spawn with a token: `XDG_ACTIVATION_TOKEN` in the environment;
  `add_token` sent before the launch (a recording river collaborator).
- A spawn from another thread goes through `call-in-wm`.
- A launch that signals installs no claim.
- Rollback: a command that spawns with keywords and then fails leaves the
  launch recorded and no claim.
- `mint-activation-token` is NIL when the global is unbound.

<!-- doctrine:section sec-06 -->
## A window designator by attribute

A window argument accepts only `@ID` today (`parse-window-designator`,
`src/model/control.lisp:130-134`), resolved to a live window by
`id-resolver` (`src/commands/commands.lisp:1074-1082`). Attributes can be read
only from the `windows` query. So a script that knows a window by its tag must
query, filter and pass the id back, as `config/projects.lisp:326-329` does
with `jq` over titles. This section adds an attribute form to the window
designator and a Lisp helper (DEC-456).

### The grammar

The designator reads the last tab-separated field of the argument, as every
designator does (DEC-178). Within it:

```
@ID                     an id, as today
KEY OP VALUE            an attribute designator
  KEY    the longest leading run of attribute-key characters (A-Za-z0-9._-/)
  OP     an operator from a fixed table; only "=" today
  VALUE  the rest, non-empty
```

The parser takes the longest run of key characters, then looks the next
characters up in the operator table, then takes the rest as the value. The
key must pass `attribute-key-p` and the value `attribute-string-p`
(DEC-172). Text that is neither form does not parse. The request then fails
argument validation with the `bad-arguments` error, as a malformed `@ID` does
today. A designator that parses but names no window, or several, is refused
later, on the WM thread. The two are different errors on the wire.

Because only the last tab-separated field is read, a value containing a tab
cannot be designated over the socket: `k=a<TAB>project=other` designates
`project=other`, as a picker line must. That limit was accepted with DEC-456.
`windows-with-attribute` takes the value as a Lisp string, so it matches any
value, tabs included. An unknown operator is refused, not read as part of the
value, so adding `^=`, `$=`, `*=` or `~=` later never changes what an
existing designator means. `=` is not a key character, so `project=acme`
parses as key `project`, operator `=`, value `acme`, and `a=b=c` as key `a`,
value `b=c`.

```lisp
(defparameter *attribute-operators* '(("=" . string=))
  "The operators an attribute designator may use, longest first when more are
added, and the test each names.")

(defun parse-attribute-designator (text)
  "TEXT as (:attribute KEY OP VALUE) when it is KEY OP VALUE (design § A window
designator by attribute), else NIL.")

(defun parse-window-designator (value)
  "VALUE as a window designator, (:id ID) or (:attribute KEY OP VALUE), or NIL.
A picker line designates by its last tab-separated field.")
```

`parse-attribute-designator` and `attribute-matches-p` live in
`src/model/attributes.lisp`, after the validators they call. `orrery.asd`
loads that file after `control.lisp`. `attribute-key-p` and the parser's
longest run share one character predicate, `attribute-key-char-p`, so the two
cannot drift apart. `parse-window-designator` stays in `control.lisp` and
names the later function with a `(declaim (ftype function ...))`, as
`src/wm/wm.lisp:373` does, so the build stays free of warnings (POL-001).
`@ID` is tried first. `@` is not a key character, so the two forms cannot
overlap.

The operator table is a constant of the build. Nothing sets it at run time,
so the socket threads that parse and the WM thread that matches read the same
table (ADR-002).

### Matching

```lisp
(defun attribute-matches-p (record key value &key (test #'string=))
  "True when RECORD, a window's attribute record, has KEY and its value
passes (funcall TEST VALUE stored) for the stored string, or for one of the
stored strings when it is an array.")
```

The operator table maps each operator to the name of its test: `=` to
`string=`. The parsed designator carries the operator string, and the resolver
looks up its test in the table and passes it as TEST. The helper below passes its own TEST to the same function, so the
string and array cases behave the same everywhere. The argument order is
fixed: the value asked for first, the stored string second.

One pure function decides every match, so a new operator adds one table
entry naming its test, and no clause here. Matching is case-sensitive, as attribute values
are.

### Resolving

The window parameter type's resolver gains the attribute form:

```lisp
(define-parameter-type window
  :parse #'parse-window-designator
  :resolve (window-resolver))
```

`window-resolver` keeps `id-resolver`'s behaviour for `(:id ID)`. For
`(:attribute key op value)` it collects the windows an `@ID` could name
(`attachable-p`: adopted, open, orphans included, held windows included) whose
records match, in WM order (`wm-windows`). Then:

| matches | result |
|---|---|
| one | that window |
| several | refused: `orrery: N windows have KEY=VALUE.` |
| none | refused: `orrery: no window has KEY=VALUE.`, as an unknown `@ID` is |

There is no fallback to the focused window. A singular designator must name
one window for every command that takes it (`attach-window`, `detach-window`,
`move-window`, `focus-window`, `set-window-attributes`;
`commands.lisp:1176, 1193, 1264, 1315, 1669`). A script then cannot act on a
target that depends on focus.

The CLI stays generic (DEC-119): it passes the text through, and the server's
parameter type parses it.

### The Lisp helper

```lisp
(defun windows-with-attribute (key value &key (test #'string=) (wm *wm*))
  "The windows of WM, in WM order, among those an @ID can name, for which
ATTRIBUTE-MATCHES-P accepts KEY, VALUE and TEST. Signals off the WM thread
\(CHECK-WM-THREAD). To act on one from Lisp, pass the window object, not a
designator, to the command.")
```

Config cycles through several explicitly, for example with `cycle-after`. The
designator refuses ambiguity, and the helper leaves the policy to the
caller.

### The config migration

`go-to-zmx-session` (`config/projects.lisp:322-331`) today finds a zmx
session's window by `jq` over titles. After this slice it tags the window
when it attaches the session and finds it by tag:

```lisp
(spawn (zmx-attach name) :attributes `(("zmx" . ,name)))
...
(let ((window (first (windows-with-attribute "zmx" name))))
  (if window (focus-window window) (spawn (zmx-attach name) ...)))
```

`config` is the user's live config (a symlink), so the migration lands after
the build is promoted. Sessions attached before then are untagged until they
are attached again. The three `emacs-mode` bindings are written the same way,
in the user's config, after promote.

### Tests

- Parsing: `@ID`; `k=v`; `a=b=c` (value `b=c`); a picker line with tabs; an
  empty key or value; a key character outside the set; an unknown operator
  (`k^=v` refused today); text that is neither form.
- `attribute-matches-p`: a string value; an array containing the value; a
  missing key; case; a custom TEST receives the asked value first.
- Wire errors: text that is neither form is `bad-arguments`; a well-formed
  designator with no match or several is a refusal.
- `windows-with-attribute`: matches a value containing a tab; signals off the
  WM thread.
- Resolution: one match; several, with the count; none; an orphan; a held
  window; a closed window not matched.
- `windows-with-attribute`: WM order, the array case.
- A command given `KEY=VALUE` over the control socket acts on the one window.

<!-- doctrine:section sec-07 -->
## Verification and impact

### Which state a command's rollback covers (ADR-006)

ADR-006 invariant 3 requires every slot of a type that takes part in a
command unit to be classified: owned (restored on rollback) or excluded with
a reason, with a check that fails on an unclassified slot. SL-051 builds that
machinery and check, and it has not landed. Whichever of SL-051 and SL-052
lands second adds these rows to the classification:

| slot | class | reason |
|---|---|---|
| WM `window-claims` (the list) | owned | the claims are owned state (invariant 2) |
| `window-claim-window` | owned | the one mutable claim slot, as DEC-445 has it |
| the other `window-claim` slots, old and new (`key`, `predicate`, `context`, `box`, `attributes`, `token`, `token-expiry`, `hold-app-ids`, `callback`, `deadline`) | excluded: immutable | read-only, set once at construction; the claim stores copies, never the caller's data (sec-04). SL-051's generated restore sets only mutable slots |
| WM `holds` | owned | orrery's decision about a window. Entries are replaced, never changed in place, since the image restores by pointer |
| WM `activations` | excluded: consumed input | river's events, appended as they arrive and consumed once by the release step |
| window `pid` | excluded: river's truth | written only from `unreliable_pid` |
| WM activation-manager proxy | excluded: machinery | a protocol object bound once at connect |
| the hold timers | excluded: machinery | each only requests a manage sequence, and a late one is harmless |
| `add_token` and the launch | not state: irreversible effects | sent at once (invariant 6); the token expires in river by itself |

A rollback therefore removes a spawn's claim and any hold it started in the
unit, and keeps the process, the token in river and the recorded activations.
Adoption and release run in the manage sequence, outside any command unit. The
rollback test ("a command that spawns with keywords and then fails",
sec-05) and the classification check can only run on a checkout that has
both SL-051's machinery and this slice. The plan orders that test after
both have landed, whichever lands first.

### Tests by layer

Each section lists its tests. They fall into four layers, following STD-005:
a river test only where a unit test cannot show the behaviour.

```mermaid
flowchart TB
  unit["unit (pure and WM fixtures): descent, stat parse, claims, hold-outcome,
  release passes, settlement, restart projection, spawn validation, designator"]
  wm["WM fixtures with recording collaborators (t/fixtures/wm.lisp):
  adoption order, attributes before placement, focus, minimise, timers"]
  river["orrery river tests (headless, pinned patched river)"]
  fork["fork test/activation.py (river's own harness)"]
  vh["acceptance by the user (VH)"]
  unit --> wm --> river --> vh
  fork --> river
```

The diagram shows what each layer rests on. The fork's own test must pass
before orrery's river tests can rely on the extension.

**Unit and WM-fixture tests** are those listed in sec-03 to sec-06. They use
the existing helpers (`arriving-window`, `pad-arrival-claim`,
`recording-spawn`, `adopt-windows`; `t/fixtures/wm.lisp`,
`t/fixtures/requests.lisp`), extended where one idea needs one new helper
(STD-003): a recording river collaborator for `add_token` and proposals, a
recorded activation, a parent-lookup table, a fixed id generator. Times are
stated through the `now` the adoption functions already take, not slept for
(STD-004).

**River tests**, in a new `t/spawn-headless.lisp` beside the existing
`*-headless.lisp` files, registered in the `orrery/integration` system
(`orrery.asd:236`), against the pinned patched river. Each states its own
`*activation-wait*` rather than reading the default (STD-001, POL-002).

1. *The token mechanism.* Spawn a client with `:attributes` and a `:match`
   that always fails, so only the token can recognise it. Observe the window
   held: adopted, in no context, hidden. Switch context meanwhile. Then let
   the client activate, gated on an explicit signal sent after it has
   mapped. Expect exactly one tag and one placement, in the spawn's context,
   with no focus taken (the context is no longer current), and no protocol
   error. This proves the mechanism given post-map activation. It does not
   prove that real clients activate after mapping (ASM-007, below).
2. *The pid path, and a bounded hold.* Spawn an ordinary client (foot) with
   `:attributes` and no `:match`. It descends from the spawned shell, so it
   is tagged and placed at adoption, before any hold could end. That is the
   end-to-end witness of `uiop:process-info-pid`, river's `unreliable_pid`,
   `/proc` and the default predicate together. Then, with a token claim still
   pending, start an unrelated client that never activates, so it is held.
   From the moment it is held, nothing else runs: no command, no other
   timer, no animation, and only passive observation of the `windows` event
   stream. Expect it placed untagged once its hold's deadline passes. A
   negative control with the hold timer disabled must fail, which shows the
   release came from the hold's own wake and not from some other manage
   sequence.

Which client drives test 1 (one whose activation can be gated) is settled at
plan time: a small test client if foot cannot be gated.

**Fork test.** `test/activation.py` (sec-02): forwarding of a WM token and a
foreign token, the non-WM client, WM disconnect and rebind, expiry of an
unused token, single destroy of a used token, a token added twice activating
one window only, an empty token ignored, no manage sequence for an
activation that reaches no manager object, a further sequence for an
activation during one, and a clean exit with a token pending.

**Perturbation (POL-002).** `*activation-wait*` gets a row in
`scripts/perturb-defaults.lisp`, and no test reads its default (STD-001).

**Acceptance by the user (VH).** After promote: the three `emacs-mode`
bindings (`Super+e d/f/g`) in the user's config spawn tagged Emacs frames that
are then found by tag, and `go-to-zmx-session` finds its window by attribute
(`windows-with-attribute`) instead of `jq`.

### Assumption to validate

ASM-007 (clients that honour a token send it only after mapping) was invalidated
on 2026-12-24: foot activates before its first configure (EVD-004). Emacs does
behave as assumed, which is what the primary use case needs. River test 1 cannot
show that: it gates the activation itself. The witness is the acceptance by the
user (PHASE-10/VH-1): an Emacs frame from `emacsclient -c`, spawned with attributes and no `:match`, tagged
through the token path. Its pid is the daemon's, which the spawn did not
start, and there is no `:match`, so only the token can have tagged it. The
frame's being tagged is the witness. foot's timing was probed at plan time.
The residual (IMP-232): a client that activates between its initial
commit and its first configure finds its token unforwarded, and its window,
unless pid descent recognises it, falls to the deadline, untagged.

### Code impact

| path | change |
|---|---|
| `src/model/process.lisp` (new) | `stat-fields`, `stat-parent-pid`, `descends-from-p` |
| `src/model/attributes.lisp` | `attribute-key-char-p`; `parse-attribute-designator`; `attribute-matches-p` |
| `src/model/control.lisp` | `parse-window-designator` accepts the attribute form |
| `src/model/handoff.lisp` | `seconds-after`, the exact conversion from seconds to internal time |
| `src/model/restart-state.lisp` | live window facts gain `pending-hold-p`; `saved-windows`; `encode-restart-state`, `same-saved-state-p` and `snapshot-equal` |
| `src/wm/claims.lisp` | claim slots; `add-window-claim` keywords and copies; `admit-claimed-window`'s attribute write and NIL box; `mint-activation-token`, `window-activation-requested`; holds, `pending-hold-p`, release passes, `hold-outcome`, settlement and stale tests; the hold timer |
| `src/wm/wm.lisp` | window `pid`; WM `holds`, `activations` and the activation proxy (class `:e1`, as the other protocol objects); `adopt-new-windows`; `place-adopted`; `send` and `send-manage-request` moved here; `+activation-token-lifetime+`, `*activation-wait*`, `attachable-windows`, `windows-with-attribute` |
| `src/wm/context.lisp`, `src/commands/queries.lisp` | read `attachable-windows`, in place of their own copies of the filter |
| `src/wm/membership.lisp` | the minimise request is kept for a held window |
| `src/wm/restore.lisp` | `state-windows` records `pending-hold-p` |
| `src/river/river.lisp` | `unreliable_pid` handler; `activation_requested` method |
| `src/session/session.lisp` | `spawn` keywords; `proc-parent`; binding the activation manager; `send` and `send-manage-request` removed |
| `src/session/ticker.lisp` | the cross-reference comment |
| `src/session/saver.lisp` | a docstring |
| `src/commands/commands.lisp` | `window-resolver` |
| `src/commands/pads.lisp` | `launch-into-pad` passes its box by keyword |
| `src/packages.lisp`, `orrery.asd` | the new protocol system and `process` file; `spawn-headless` in `orrery/integration`; exports |
| `flake.nix` | river pinned to the fork's `activation-3` tag (done, a3db884e) |
| `scripts/perturb-defaults.lisp` | the `*activation-wait*` row |
| `vendor/README.md`, `vendor/cl-wayland-client/core.lisp`, `generator.lisp`, `protocol.lisp` | two binding defects the new protocol exposed (`vendor/README.md` changes 8 and 9; DEC-001) |
| `README.md`, `docs/control-socket.md`, `docs/layout.md` | `spawn`'s keywords and the `KEY=VALUE` designator |
| `t/` | the tests above; `t/session-script.lisp`'s `process-alive-p`; the stranded-stop fixture's encapsulated name |

Outside this repository: the river fork (`river/ActivationManager.zig`, the
protocol XML, `build.zig`, `Server.zig`, `test/activation.py`,
`test/headless.py`), and the user's config after promote. The pin also
carries the fork's axis-bindings fixes (`axis-bindings-4`), on which
`activation` is stacked.

### Governance to reconcile

At reconcile. The specs and requirements change through a revision; the decisions
and IMP-084 take dated notes, and SPEC-005's list is edited directly. The audit
(RV-301 F-1) added the specs, which this list first left out:

- SPEC-003 and REQ-052: claims without a box, tokens, waiting windows and the wake.
- SPEC-001: the release step, the second self-wake, the optional activation
  global, `spawn`'s keywords, the `KEY=VALUE` designator.
- SPEC-004: what the file and an install do with a waiting window.
- SPEC-005: `windows-with-attribute` and `*activation-wait*` in the facade list.
- PRD-002: "designator".
- DEC-287: matching may follow adoption; a match floats only with a box; a
  claim may carry attributes and a token, and settles on placement.
- DEC-178: the window attribute designator.
- REQ-020: acceptance gains targeting a window by attribute.
- DEC-100: the per-window state list gains the pid.
- IMP-084: "nothing inside orrery reads attributes" is no longer true.
- DEC-336: a held window keeps a minimise request until it is placed.

### Open at plan time

- Which client drives river test 1 (foot or a test client).
- Whether SL-051 has landed, which decides who adds the classification rows.
- orrery's suite has not yet run against the `activation-3` pin, which also
  brings the `axis-bindings-4` fixes.

