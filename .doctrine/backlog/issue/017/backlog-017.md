# ISS-017: Parallel perturbation run can exhaust the 32 Wayland socket names in the shared XDG_RUNTIME_DIR

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Symptom

A parallel default-perturbation run on the host (IMP-063: one child per
perturbation, all at once) can fail to start a headless river once the
Wayland socket names run out.

## Cause (inference, not reproduced in isolation)

`launch-headless-river` (`t/headless.lisp`) unsets `WAYLAND_DISPLAY` but
leaves `XDG_RUNTIME_DIR` inherited. Every child's river therefore picks its
socket with libwayland's `wl_display_add_socket_auto`, which tries
`wayland-0` … `wayland-31` in the one shared runtime directory. The user's
own session, any stray sockets, and 11 children × the rivers each suite
starts can exhaust that range. Inside a jail (own `/run/user`) it does not
show.

## Proposed fix

Give each headless river its own runtime directory:
`launch-headless-river` sets `XDG_RUNTIME_DIR` to a fresh 0700 directory
from `fresh-temporary-directory` (`t/fixtures/directories.lisp`), removed
when the river stops.

Caveat: a client resolves a bare display name against *its own*
`XDG_RUNTIME_DIR`. orrery and spawned test clients (`wtype`, etc.) must
then connect by absolute socket path (libwayland accepts an absolute
`WAYLAND_DISPLAY`), or get the same `XDG_RUNTIME_DIR`. Simplest: have
`call-with-headless-river` hand back the absolute path. Check
`t/control-headless.lisp:767`, which already sets `XDG_RUNTIME_DIR` for
its children.

Related: IMP-063 (parallel run), ISS-015 (tests leaking sockets into the
real runtime dir).

## Obsolete (2026-12-09)

The perturbation run no longer starts children in parallel (ISS-027): one
child runs the suites, so it uses socket names as `just integration` does.
