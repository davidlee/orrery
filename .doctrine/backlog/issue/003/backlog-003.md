# ISS-003: Reloading a generated protocol system replaces orrery's event handlers

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (SL-002 research E4, 2026-12-03)

In a running image, a second `asdf:load-system` of a generated protocol
system (e.g. `…protocol/stable/river-xkb-bindings-v1`, which reloads
`…/stable/river-window-management-v1` too) recompiles and reloads its
generated file. The file defines a default method for every event generic
function on the proxy class. orrery's handlers are methods on those same
specializers (mem.fact.wayland.generated-default-methods-replaced), so the
defaults replace them. With `river-window-manager-v1-manage-start` replaced
by a no-op, orrery never sends `manage_finish`; river stalls and every
`call-in-wm` times out.

Reloading `orrery` itself recovers: it reloads the protocol, then recompiles
`src/river.lisp`, so orrery's methods win again.

## Cause (inference)

`sysdef-generated-system-search` (`vendor/asdf-generated-system/main.lisp`)
evaluates a fresh `defsystem` on each lookup, so ASDF sees a changed system
and reloads it. Evidence for this step is the reload itself, not a trace.

## Impact

REQ-001 (live modification from the REPL) breaks silently if a user loads a
protocol system directly. Workarounds: load `orrery` instead, or never load
protocol systems by hand in a live image.

## Fix directions

- Make generated-system lookup idempotent (return the registered system if
  its dependencies are unchanged).
- Or have orrery define its handlers as `:around`/qualified methods, or on
  orrery subclasses, so a reload cannot replace them (subclasses don't help
  for compositor-created objects; see vendor/README.md Known limits).

## Suspected in the wild: session lockup at startup (2026-12-06)

Observed, with orrery as the session WM (IMP-005, `.worktrees/stable` at
ba0f3e4), boot of 13:24:

- `orrery: managing wayland-1`, then ~5 s later:
  `init.lisp failed: The WM thread did not start the call within 5 seconds`,
  reported "while evaluating the form starting at line 4" — the init file's
  `(handler-bind ((sb-kernel:redefinition-warning #'muffle-warning))
  (asdf:load-system "orrery"))`.
- Session locked up. WM thread idle in `poll` (inside `wl_display_dispatch`),
  river idle in `epoll_wait`, no `skipped an event` lines. Slynk never
  started (later in the init file), so the image could not be inspected.
- Killing orrery and letting river's restart loop start it again gave a
  clean start (13:32:41): init file completed, slynk up.

Inference (not verified): the init file's `asdf:load-system "orrery"` in a
live session reloaded a protocol system (this issue), with its redefinition
warnings muffled. A `manage_start` handled by the generated no-op default
means no `manage_finish`, and river stalls for good. orrery's own toplevel
`defkeymap` forms (`src/commands/commands.lisp`) call `update-keymap` →
`call-in-wm` when `*wm*` is set, so a reload of orrery in a running session
would itself wait on the WM thread — consistent with `no-answer` being
signalled inside the load form. Why the second start did not lock up is
unexplained (whether ASDF reloads at all may vary).

Consequence for the recovery note above: "reloading `orrery` recovers" may
not hold while orrery is running, since the reload blocks on `call-in-wm`.

To confirm next time: connect SLY before anything reloads (start slynk
first in the init file), and check
`(sb-mop:generic-function-methods #'river-window-manager-v1-manage-start)`
after the init file's load form. User-side mitigation: guard the init
file's load with `(unless (find-package "ORRERY") …)`, since
`scripts/session.lisp` has already loaded orrery.
