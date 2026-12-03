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
