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
   the repository's `protocols/` (change 10), then
   `$WAYLAND_PROTOCOL_DIRS` (set by the flake), then each XDG data
   directory's `wayland-protocols/` and `wayland/`. A protocol's generated
   system depends on, and its package uses, every protocol that defines an
   interface it references (`interface=`, or the prefix of a dotted `enum=`),
   found by indexing the XML under those roots. A name defined twice resolves
   to the first root, then the first file in ascending subname order
   (`stable/` before `unstable/`). Upstream depended on `wayland` only.
2. `protocol.lisp`: add `wl-display-flush` and `wl-display-roundtrip`. A flush
   onto a full socket (`EAGAIN`) is not an error: libwayland keeps the rest for
   a later flush (ISS-049).
3. `codegen.lisp`: declare enum arguments as type `t`, not `*`. SBCL 2.6
   rejects `*` as a `FUNCTION` argument type.
4. `com.andrewsoutar.cl-wayland-client.generator.asd`: map the package
   `CXML-DOM` to the system `cxml/dom`, which is where current cxml ships it.
5. `asdf-generated-system/main.lisp`: `generate-op` on a generated system
   depends on `load-op` of the systems it depends on, because the generated
   package uses theirs. Before this, an extension protocol loaded alone on
   a cold cache failed with "No package named …/WAYLAND" (ISS-002;
   `t/cold-cache.lisp`).
6. `codegen.lisp`, `core.lisp`: requests with an `array` argument compile
   and marshal (IMP-062, `river_workspace_v1.set_coordinates`). Upstream
   spliced the array buffer's binding without its own list, left its type
   unquoted, named a struct that does not exist (`wayland-array` for
   `wayland-array-arg`), set the whole argument union instead of its `array`
   slot, and called an undefined `arg`; `core` now exports `alloc`, the
   struct slot requests set.
7. `codegen.lisp`: a null `allow-null` string argument is sent as the null
   pointer (IMP-062, `create_workspace`'s `identifier`). Upstream handed `NIL`
   to CFFI's `:string` translator, which signals.
8. `generator.lisp`: a request, event, enum or interface element with no
   children generates (SL-052, `river_activation_v1`'s `destroy`). Upstream
   took the tag name of a first child that is not there.
9. `core.lisp`, `protocol.lisp`: the table of proxies is synchronized, and a
   proxy leaves it before its pointer is freed (SL-052). Connections on
   different threads share the table: upstream could lose a proxy to a
   concurrent write, or to another thread's reuse of a freed address, and the
   next event for it signalled "No wayland-proxy found for pointer".
10. `generator.lisp`: the first search root is the repository's `protocols/`,
    found two levels above this system's own directory, so a checkout and a
    release archive generate the same bindings with no environment (SL-057).
11. `core.lisp`, `codegen.lisp`: each interface's name, version and messages
    are kept as Lisp data, references to other interfaces by symbol, and one
    function fills the native struct from them. `rebuild-interfaces` makes
    every struct again without reading an old address, for a process started
    from a saved image (SL-057). The interface package moved to `core.lisp`.
    Upstream generated code that filled each struct with live pointers, once.

`t/generator.lisp` covers 10 and 11.
`t/workspaces-headless.lisp` covers 6 and 7 end to end. Generating the
`river-activation-v1` bindings exercises 8, `t/proxies.lisp` covers 9,
and `t/flush.lisp` covers 2's full socket.

## Known limits

- ASDF does not regenerate cached bindings when the generator changes: the
  XML is `generate-op`'s only input. Run `just clean-bindings` after editing
  `cl-wayland-client/`.
- Two protocols that reference each other would form an ASDF dependency
  cycle. No known protocol does.
- Every generated event function has a default no-op method on the exact
  proxy class. orrery's handlers replace those defaults instead of adding
  methods beside them. Subclassing proxies doesn't help for objects the
  compositor creates: the library instantiates the base class for those.
