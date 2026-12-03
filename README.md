# ORRERY

A tag/task-based tiling window manager in Common Lisp, for the
[river](https://codeberg.org/river/river) compositor. Like StumpWM, it runs
alongside a REPL and is changed live.

Lovingly vibe-engineered with [Doctrine](https://github.com/davidlee/doctrine). All agents were hand-reared, and the code has been at least smelled by a human.

River (0.5+) handles compositing and input. A separate window-manager client
decides policy through the `river-window-management-v1` protocol. Orrery is
that client: an SBCL process.

## Status

The spike is done (EVD-001): bindings generated from river's protocol XML, a
WM thread the REPL changes live, and one master-stack layout on one output,
with focus on the newest window. Key bindings (SL-002) are added and changed
from the REPL; three default commands are bound when orrery loads.

Work and decisions are tracked with doctrine:

```sh
doctrine backlog list     # what's left
doctrine adr list         # architectural decisions
doctrine knowledge list   # decisions, evidence, open questions
```

## Development

Tools come from `flake.nix`: SBCL with its Lisp libraries, river and foot.

```sh
just test         # unit tests, no compositor
just integration  # headless river + real foot windows
just lint         # full recompile; any warning in orrery's files fails
just nested       # a nested river on the desktop; prints its WAYLAND_DISPLAY
```

### Live session (SLY)

Run `just nested`, then in a SLY REPL started from this directory:

```lisp
(asdf:load-system "orrery")
(orrery:start :display "wayland-1")   ; the name `just nested` printed
(orrery:spawn "foot")
(orrery:spawn "foot")

;; Default keys: Super+Return spawns foot, Super+Tab focuses the previous
;; window, Super+Shift+q closes the focused window. focus-previous and
;; close-window run on the WM thread: bind them to a key, or from the REPL call
;; (orrery:call-in-wm #'orrery:close-window).
;; Bind your own at the REPL; a target is a function name or a function.
(orrery:bind "Super+b" (lambda () (orrery:spawn "foot")))
(orrery:unbind "Super+b")
(orrery:bind "Super+t" 'orrery:spawn-terminal)

;; Point *layout* at a symbol; any later DEFUN of it applies on refresh.
(defun my-layout (count area)
  (loop for (y . height) in (orrery:split-evenly (orrery:rect-y area) (orrery:rect-height area) count)
        collect (orrery:rect (orrery:rect-x area) y (orrery:rect-width area) height)))
(setf orrery:*layout* 'my-layout)
(orrery:refresh)

(orrery:call-in-wm (lambda () (orrery:wm-windows orrery:*wm*)))  ; inspect state
(orrery:stop)
```

Reload code with `(asdf:load-system "orrery")`; never reload a protocol
system, whose bindings the running WM holds proxies for. A reload
re-evaluates `defkeymap`, so `orrery:*root-keymap*` returns to the three
default keys and keys bound at the REPL are dropped.

Once, after the layer split: start a fresh Lisp image. An image that loaded
the old single `orrery` package holds symbols such as `orrery::start` that
conflict with the layer packages' symbols of the same names.

## Design

Source is split into six layers (ADR-003), one package each. A package uses
only itself and the layers below it; `just lint` fails on an upward
reference. The `orrery` package is a facade over them: the REPL API, with no
code of its own.

```
 orrery            facade: the REPL API
   │
 orrery.commands   L5  commands and the default keymap
 orrery.session    L4  WM thread, runtime API, keymap editing
 orrery.river      L3  protocol events → WM state
 orrery.wm         L2  WM state, seats, manage and render steps
 orrery.model      L1  pure data: geometry, layout, keys, keymaps
 orrery.foreign    L0  libxkbcommon
```

```
 REPL thread (SLY)                     WM thread ("orrery")
 ─────────────────                     ─────────────────────────────────
 (defun my-layout ...)                 loop: wl_display_dispatch
 (orrery:refresh) / call-in-wm           manage_start → run mailbox,
   ├─ mailbox ← closure                    reap closed, adopt new,
   └─ manage_dirty + flush ──river──►      lay out, focus → manage_finish
                                         render_start → node positions
                                           → render_finish
 key press ──river──► pressed on a binding object → manage sequence
                        → the key's command runs on the WM thread
```

- river only accepts window-management changes inside a *manage sequence*:
  between its `manage_start` event and orrery's `manage_finish` request.
  So nothing outside the WM thread touches WM state. Other threads post a
  closure to the mailbox and send `manage_dirty`. libwayland lets any thread
  send requests. river answers with `manage_start`, which wakes the WM thread.
- `call-in-wm` waits for its closure and returns the closure's values. An
  error in the closure is signalled again in the caller, so REPL mistakes
  stay in the REPL.
- Keys are parsed in the caller, so a bad key is an error at the REPL.
  Each manage step reconciles every seat's binding objects with its keymap.
  A press runs the command on the WM thread, acting on that seat.
- A failing event handler offers a `skip-event` restart, and
  `manage_finish`/`render_finish` are always sent. A bug pauses the WM in
  the debugger instead of killing it or stalling river.
- A layout is a pure function `(count area) → rects`. It is unit-tested
  without a compositor.

| File | Role |
|---|---|
| `src/packages.lisp` | one package per layer, plus the `orrery` facade |
| `src/foreign/xkb.lisp` | libxkbcommon keysym lookups |
| `src/model/geometry.lisp` | `rect`, `split-evenly` |
| `src/model/layout.lisp` | `*layout*`, `master-stack` |
| `src/model/mailbox.lisp` | the only state shared between threads |
| `src/model/keys.lisp` | `parse-key` and the key type |
| `src/model/keymap.lisp` | immutable keymaps |
| `src/model/focus-history.lisp` | per-seat most-recently-used focus lists |
| `src/model/reconcile.lisp` | `binding-plan`: what to create and destroy |
| `src/wm/wm.lisp` | WM state; the manage and render steps |
| `src/wm/seat.lisp` | seats, focus, `*root-keymap*` |
| `src/wm/bindings.lisp` | reconciles binding objects; runs presses |
| `src/river/river.lisp` | thin adapters from protocol events to `wm/` |
| `src/session/session.lisp` | connect, the WM thread, `start`/`stop`/`refresh`/`call-in-wm`/`spawn` |
| `src/session/keymaps.lisp` | `bind`, `unbind`, `defkeymap` |
| `src/commands/commands.lisp` | `spawn-terminal`, `focus-previous`, `close-window`, the default keymap |
| `vendor/` | cl-wayland-client and its build helper, patched (see `vendor/README.md`) |

## References

- `~/.config/umbriel`: current WM
- `~/flakes`: system config
- `~/.local/src/argen`: Zig river WM with task contexts; the feature target

Related projects (most cloned to `~/.local/src`):

- https://codeberg.org/river/river - the river compositor
- https://github.com/stumpwm/stumpwm - influential X11 WM written in CL
- https://github.com/stumpwm/mahogany - standalone CL WM, successor of StumpWM, pre-release
- https://github.com/szos/SDB - StumpWM debugger
- https://github.com/defaultxr/mtwm - POC connecting SBCL to river using cl-wayland-client
- https://code.goryachev.org/ropotamo/ropotamo - Janet + river WM, homage to StumpWM
