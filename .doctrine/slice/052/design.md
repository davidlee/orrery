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
  over titles, to the designator.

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
      </description>
      <arg name="token" type="string"/>
    </request>

    <event name="activation_requested">
      <description summary="a window asked to be activated">
        WINDOW sent an xdg_activation_v1.activate request with a token river
        accepted, TOKEN. Sent for every such request, whoever made the token.
        River follows it with a manage sequence. The event is sent at once,
        not inside a manage sequence.
      </description>
      <arg name="window" type="object" interface="river_window_v1"/>
      <arg name="token" type="string"/>
    </event>
  </interface>
</protocol>
```

The manager names the window by the window manager's own `river_window_v1`.
A window that has no such object yet, because its first manage sequence has
not run, gets no event: the activation is dropped, as today. ASM-007 records
why this does not lose a spawn's token in practice. Clients that honour a
token send it only after their window has mapped, and river maps a window only
after a manage sequence has created its object.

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
  nothing. Otherwise it calls
  `wlr_xdg_activation_v1_add_token(server.xdg_activation, token)` and hands
  the token to a tracker that owns its expiry (below).
- **`handleRequestActivate`** (`Server.zig`). For a `.window` surface it
  calls `ActivationManager.activationRequested(window, token_name)`. That
  looks up the window's `object` (`river/Window.zig:161`). If that is null or
  its client is not the active WM client, it does nothing. Otherwise it sends
  `activation_requested` on each of that client's manager objects and calls
  `server.wm.dirtyWindowing()` so a manage sequence follows.

**Why the event is sent at once.** The window-management protocol sends a
window's events inside a manage sequence, queued by `Window.manageStart`.
Queueing `activation_requested` the same way would need a pending-activation
field on `Window` and a send in `manageStart`. That is a change to
`Window.zig`, one of the files upstream changes most (33 commits this year,
with `Server.zig`; `Seat.zig` has 40), so most rebases would touch it.
Sending at once keeps the patch to the new module plus five lines in
`Server.zig` and three in `build.zig`. It costs one guarantee: the event can
arrive between manage sequences. orrery only records it then and acts in the
manage sequence river sends next, so the cost lands on nobody. The user
accepted this trade on the condition that it is written here and in the river
code. `activationRequested` carries the comment:

```zig
// Sent at once rather than queued into Window.manageStart, which would need a
// pending-activation field on Window and a send in manageStart. Keeping
// Window.zig untouched keeps this fork patch small to rebase (SL-052 design,
// "Why the event is sent at once"). The WM must therefore accept this event
// between manage sequences; dirtyWindowing() asks for the sequence in which
// it acts.
```

### Token expiry (DEC-458)

wlroots arms its 30 s expiry only for tokens it mints itself
(`token_init`, `types/wlr_xdg_activation_v1.c:63-90`).
`wlr_xdg_activation_v1_add_token` (`:422-435`, wlroots 0.20.2 as pinned) arms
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
site and the fork's comment naming it back. sec-04 uses it to end a token hold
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
| `(mint-activation-token wm)` | wm | NIL when the global is unbound; else a fresh nanoid sent with `add_token`, and its registration time |
| `+activation-token-lifetime+` | wm | the mirrored 30 s |

The Lisp binding is generated from the XML that the pinned river installs in
`share/river-protocols` (`flake.nix:118`), as for axis bindings: the system
`com.andrewsoutar.cl-wayland-client.protocol/stable/river-activation-v1` is
added to `orrery.asd` and used by the `orrery.wm`, `orrery.river` and
`orrery.session` packages. `build.zig`'s install list is the third of its
three edits.

### Fork mechanics and tests

- Branch `activation` stacked on `axis-bindings`; tag `activation-1`;
  `flake.nix` re-pinned to the tag, like the axis-bindings pin.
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
    with the same token is rejected as unknown.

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

