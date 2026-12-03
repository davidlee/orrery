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

1. `generator.lisp`: find protocol XML through one list of search roots:
   `$WAYLAND_PROTOCOL_DIRS` first (set by the flake), then each XDG data
   directory's `wayland-protocols/` and `wayland/`. A protocol's generated
   system depends on, and its package uses, every protocol that defines an
   interface it references (`interface=`, or the prefix of a dotted `enum=`),
   found by indexing the XML under those roots. A name defined twice resolves
   to the first root, then the first file in ascending subname order
   (`stable/` before `unstable/`). Upstream depended on `wayland` only.
2. `protocol.lisp`: add `wl-display-flush` and `wl-display-roundtrip`.
3. `codegen.lisp`: declare enum arguments as type `t`, not `*`. SBCL 2.6
   rejects `*` as a `FUNCTION` argument type.
4. `com.andrewsoutar.cl-wayland-client.generator.asd`: map the package
   `CXML-DOM` to the system `cxml/dom`, which is where current cxml ships it.

## Known limits

- ASDF does not regenerate cached bindings when the generator changes: the
  XML is `generate-op`'s only input. Run `just clean-bindings` after editing
  `cl-wayland-client/`.
- On a cold cache, generating an extension protocol needs its dependencies'
  packages to exist already: `generate-op` does not depend on their
  `load-op`. Load `com.andrewsoutar.cl-wayland-client` first (orrery does,
  through its own dependencies), which loads `wayland`.
- Two protocols that reference each other would form an ASDF dependency
  cycle. No known protocol does.
- Every generated event function has a default no-op method on the exact
  proxy class. orrery's handlers replace those defaults instead of adding
  methods beside them. Subclassing proxies doesn't help for objects the
  compositor creates: the library instantiates the base class for those.
