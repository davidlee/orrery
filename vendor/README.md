# Vendored Lisp systems

Neither system is in Quicklisp or nixpkgs, and orrery needs changes to both
sides of the Wayland connection, so they live here and orrery owns them.
Both are MIT-licensed, by Andrew Soutar.

| Directory | Upstream | Revision |
|---|---|---|
| `cl-wayland-client/` | https://github.com/andrewsoutar/cl-wayland-client | `54c1f235e474cf9cef8f35bbd4226373cc46cb65` (2022-07-11) |
| `asdf-generated-system/` | https://github.com/andrewsoutar/asdf-generated-system | `6a2066c74eee4cce20eaeccc6a35e6c0192ba149` (2021-11-05) |

cl-wayland-client generates CLOS bindings from protocol XML at build time.
The generated Lisp goes to the ASDF output cache, not this tree.

## Local changes

Each change is marked with an `orrery:` comment in the source.

1. `generator.lisp`: look for protocol XML in `$WAYLAND_PROTOCOL_DIRS` first
   (set by the flake), before the upstream `$XDG_DATA_DIRS` search.
2. `protocol.lisp`: add `wl-display-flush` and `wl-display-roundtrip`.
3. `codegen.lisp`: declare enum arguments as type `t`, not `*`. SBCL 2.6
   rejects `*` as a `FUNCTION` argument type.
4. `com.andrewsoutar.cl-wayland-client.generator.asd`: map the package
   `CXML-DOM` to the system `cxml/dom`, which is where current cxml ships it.

## Known limits

- An extension protocol's generated system depends only on the core
  `wayland` protocol. A protocol that names another extension's interfaces
  (river-xkb-bindings names `river_seat_v1`) needs that dependency added to
  `generated-system-dependencies` in `generator.lisp`.
- Every generated event function has a default no-op method on the exact
  proxy class. orrery's handlers replace those defaults instead of adding
  methods beside them. Subclassing proxies doesn't help for objects the
  compositor creates: the library instantiates the base class for those.
