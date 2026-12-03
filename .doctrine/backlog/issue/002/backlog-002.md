# ISS-002: Generated protocol systems fail on a cold cache unless their dependencies are already loaded

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (SL-001 PHASE-01, 2026-12-03)

With the generated-bindings cache cleared (`just clean-bindings`), a fresh
SBCL running `(asdf:load-system "com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1")`
fails in `perform generate-op`:

    No package named "COM.ANDREWSOUTAR.CL-WAYLAND-CLIENT.PROTOCOL/WAYLAND"

Same for `…/stable/river-xkb-bindings-v1`. The generator was not changed for
window-management (its dependency list is still `wayland` only), so this
predates SL-001.

## Cause (inference)

`generate-from-xml` calls `ensure-package` with the dependency packages in
`:use`, so they must exist at generation time. In
`vendor/asdf-generated-system/main.lisp`, `generate-op` is reached through
`prepare-op` on the system, and it has no dependency on its
`:depends-on` systems' `load-op`.

## Workaround

Load `com.andrewsoutar.cl-wayland-client` first (it loads `…/wayland`).
orrery does this through its own `:depends-on`, so `just test`, `just lint`
and `just integration` are unaffected. Recorded in `vendor/README.md` under
Known limits.

## Fix sketch

A `component-depends-on` method for `(generate-op generated-system)` that
returns `load-op` for each of the system's dependencies. This is a vendored
change (DEC-001: mark it with `orrery:` and list it in `vendor/README.md`).

## Fix (2026-12-03, branch `iss-002-cold-cache`, worktree `.worktrees/iss-002`)

Not yet merged. The fix sketch above, as written:
`component-depends-on ((generate-op) (generated-system))` returns `load-op`
of the system's sideway dependencies (`vendor/asdf-generated-system/main.lisp`,
marked `orrery:`, listed as change 5 in `vendor/README.md`; the known limit
is removed).

Test: `t/cold-cache.lisp` (integration suite). A child SBCL redirects only
`vendor/cl-wayland-client/` output to an empty directory (other fasls are
reused) and loads `…/stable/river-window-management-v1` alone. Negative
control: red with the fix removed (same "No package named …/WAYLAND"),
green with it. `just gate` 339/339 + lint 0; `just integration` 29/29.

## Merged (2026-12-03)

Merged onto the working line (`xryksoyl`), after ISS-001; only conflict was
the integration file list in `orrery.asd`. `just gate` 374/374 + lint 0,
`just integration` 106/106.
