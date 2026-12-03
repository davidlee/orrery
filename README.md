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
with focus on the newest window. No key bindings yet.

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

;; Point *layout* at a symbol; any later DEFUN of it applies on refresh.
(defun my-layout (count area)
  (loop for (y . height) in (orrery:split-evenly (orrery:rect-y area) (orrery:rect-height area) count)
        collect (orrery:rect (orrery:rect-x area) y (orrery:rect-width area) height)))
(setf orrery:*layout* 'my-layout)
(orrery:refresh)

(orrery:call-in-wm (lambda () (orrery:wm-windows orrery:*wm*)))  ; inspect state
(orrery:stop)
```

## Design

```
 REPL thread (SLY)                     WM thread ("orrery")
 ─────────────────                     ─────────────────────────────────
 (defun my-layout ...)                 loop: wl_display_dispatch
 (orrery:refresh) / call-in-wm           manage_start → run mailbox,
   ├─ mailbox ← closure                    reap closed, adopt new,
   └─ manage_dirty + flush ──river──►      lay out, focus → manage_finish
                                         render_start → node positions
                                           → render_finish
```

- river only accepts window-management changes inside a *manage sequence*:
  between its `manage_start` event and orrery's `manage_finish` request.
  So nothing outside the WM thread touches WM state. Other threads post a
  closure to the mailbox and send `manage_dirty`. libwayland lets any thread
  send requests. river answers with `manage_start`, which wakes the WM thread.
- `call-in-wm` waits for its closure and returns the closure's values. An
  error in the closure is signalled again in the caller, so REPL mistakes
  stay in the REPL.
- A failing event handler offers a `skip-event` restart, and
  `manage_finish`/`render_finish` are always sent. A bug pauses the WM in
  the debugger instead of killing it or stalling river.
- A layout is a pure function `(count area) → rects`. It is unit-tested
  without a compositor.

| File | Role |
|---|---|
| `src/packages.lisp` | one package per layer, plus the `orrery` facade |
| `src/model/geometry.lisp` | `rect`, `split-evenly` |
| `src/model/layout.lisp` | `*layout*`, `master-stack` |
| `src/model/mailbox.lisp` | the only state shared between threads |
| `src/wm/wm.lisp` | WM state; the manage and render steps |
| `src/river/river.lisp` | thin adapters from protocol events to `wm/wm.lisp` |
| `src/session/session.lisp` | connect, the WM thread, `start`/`stop`/`refresh`/`call-in-wm`/`spawn` |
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
