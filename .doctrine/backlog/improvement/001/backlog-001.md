# IMP-001: Generator: support protocols that reference another extension's interfaces

The vendored generator (`vendor/cl-wayland-client/generator.lisp`) makes each
extension protocol's generated system depend only on the core `wayland`
protocol (`generated-system-dependencies`). `river-xkb-bindings-v1` names
`river_seat_v1` from `river-window-management-v1`, so its bindings can't be
generated yet.

Done when a protocol's generated system can depend on, and its package use,
the other extension packages it references, and river-xkb-bindings-v1
generates and compiles cleanly. Record the patch in `vendor/README.md`.

Blocks IMP-002. Context: DEC-001.
