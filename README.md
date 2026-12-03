# ORRERY

A tag/task-based tiling window manager in Common Lisp, for the
[river](https://codeberg.org/river/river) compositor. Like StumpWM, it runs
alongside a REPL and is changed live.

river (0.5+) keeps compositing and input. A separate window-manager client
decides policy through the `river-window-management-v1` protocol. orrery is
that client: an SBCL process.

## Status

A spike that proves the risky parts:

- Bindings are generated from river's own protocol XML.
- The WM runs on its own thread, and the REPL changes it live.
- Real windows take the sizes the layout gives them.

What the WM does today: one output, one master-stack layout, and focus on
the newest window. No key bindings yet.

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
| `src/geometry.lisp` | `rect`, `split-evenly` |
| `src/layout.lisp` | `*layout*`, `master-stack` |
| `src/mailbox.lisp` | the only state shared between threads |
| `src/wm.lisp` | WM state; the manage and render steps |
| `src/river.lisp` | thin adapters from protocol events to `wm.lisp` |
| `src/session.lisp` | connect, the WM thread, `start`/`stop`/`refresh`/`call-in-wm`/`spawn` |
| `vendor/` | cl-wayland-client and its build helper, patched (see `vendor/README.md`) |

## Next

- Key bindings (`river-xkb-bindings-v1`). This first needs the vendored
  generator to support cross-protocol dependencies; see `vendor/README.md`.
- Tags or contexts, after argen.
- Multiple outputs.

## References

- `~/.config/umbriel`: current WM
- `~/flakes`: system config
- `~/.local/src/argen`: Zig river WM with task contexts; the feature target

Related projects (most cloned to `~/.local/src`):

- https://codeberg.org/river/river - the river compositor
- https://github.com/stumpwm/stumpwm - influential X11 WM written in CL
- https://github.com/stumpwm/mahogany - standalone CL WM, successor of StumpWM
- https://github.com/szos/SDB - StumpWM debugger
- https://github.com/defaultxr/mtwm - POC connecting SBCL to river using cl-wayland-client
- https://code.goryachev.org/ropotamo/ropotamo - Janet + river WM, homage to StumpWM
