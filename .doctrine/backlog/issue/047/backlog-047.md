# ISS-047: Vendored binding: generated wl-callback-destroy calls an undefined function

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

The generator (vendor/cl-wayland-client/generator.lisp, `generate-from-xml`)
writes a destroy function for each interface that has no destroy request. Its
body calls `destroy-proxy`, read in the generator's own package, which does not
import it from `com.andrewsoutar.cl-wayland-client/core`. So the call signals
`undefined-function`.

Seen with `wl-callback-destroy` (CHR-028, 2026-12-16). By the code, every
interface without a destroy request is affected; not checked one by one.

`wayland-destroy` does the same job and works: `test-sync` in t/headless.lisp
uses it, with a comment that names this item.

Likely repair: import `destroy-proxy` into the generator's package, then
`just clean-bindings`.
