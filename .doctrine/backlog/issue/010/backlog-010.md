# ISS-010: WAYLAND_DEBUG=client crashes orrery with a memory fault when binding river_window_manager_v1

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (2026-12-06)

With `export WAYLAND_DEBUG=client` added to `scripts/session` (to trace a
session lockup, ISS-003), orrery dies at startup, every time, in `connect`:

```
Memory fault at 0x41 … tid 16342
  Unhandled memory fault at #x41.
0: ("bogus stack frame")
1: ("foreign function: wl_proxy_marshal_array_flags")
2: (CL-WAYLAND-CLIENT/CORE:WL-PROXY-MARSHAL-ARRAY-CONSTRUCTOR-VERSIONED … 0 … 6)
4: ((FLET ORRERY.SESSION:BIND :IN ORRERY.SESSION::CONNECT)
    "river_window_manager_v1" RIVER-WINDOW-MANAGER-V1 :IF-ABSENT :ERROR)
5: (ORRERY.SESSION::CONNECT "wayland-1")
```

Without the variable, the same code starts normally. River's restart loop
then restarted the crashing orrery once a second, leaving the session with
no WM until the line was removed.

## Cause (inference)

libwayland's debug printer (`wl_closure_print`) reads the message signature
and the new_id's interface for `wl_registry.bind`. 0x41 is ASCII `A`:
something cl-wayland-client (vendored) passes — the interface pointer or the
signature/types arrays of the generated interface — is not what libwayland
expects, and only the debug path dereferences it.

## Impact

No protocol trace for diagnosing session hangs: the standard tool crashes
orrery. Latent: whatever is malformed may matter elsewhere too.

## Fix directions

- Reproduce under the nested harness with `WAYLAND_DEBUG=client`; compare the
  `wl_interface` structs cl-wayland-client builds (method signatures, `types`
  arrays) with what wayland-scanner emits.

## Cause narrowed (2026-12-31)

Seen again with `WAYLAND_DEBUG=1`, binding version 7. The table for `wl_registry.bind`
contradicts itself: its signature is `usun`, four arguments, but it has two type references.

    ("bind" "usun" NIL NIL)

`describe-message` in `vendor/cl-wayland-client/codegen.lisp` writes a new id with no interface
as three signature letters, `sun`, and gives it one reference. libwayland expects one for each
letter.

Inferred, not tested: the debug printer reads the fourth reference, past the end of the array,
and so prints from a stray address. Without the variable nothing reads it.

Fix direction: give such an argument three references, all NIL, and test that every message has
as many references as its signature has arguments.

## Until it is fixed

Trace from river's side: run river with `WAYLAND_DEBUG=server`, and start orrery with the
variable unset (`env -u WAYLAND_DEBUG`). Every request and event of orrery's shows, though names
are the server's.
