# ISS-008: just lint fails on a cold fasl cache: vendored cl-wayland-client's deferred undefined DESTROY-PROXY counts as 4 warnings

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found at SL-008 preflight (2026-12-05).

Evidence (host): `XDG_CACHE_HOME=<empty dir> just lint` → exit 1, `lint: 4
warnings`, "DEFERRED: 10 more uses of undefined function
COM.ANDREWSOUTAR.CL-WAYLAND-CLIENT.GENERATOR::DESTROY-PROXY". The same cache,
run again → `lint: 0 warnings`, twice. In the quotient pi jail `~/.cache` does
not persist, so lint there fails intermittently (once also as "compilation
unit aborted; caught 2 fatal ERROR conditions", not reproduced on the host).

Inference: `scripts/lint.lisp` forces only orrery's systems, so vendored code
compiles only on a cold cache; its undefined-function warnings are deferred to
the end of the compilation unit, where `warning-source` has no file and
returns `:deferred`, which counts. The gate's result then depends on cache
state.

Fix direction: build vendored systems before the counted compile (e.g.
`asdf:load-system` the vendored dependencies outside the handler), so a
deferred warning can only come from orrery's code.
